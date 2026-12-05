/// Google sign-in — the parts that can be wrong silently.
///
/// The browser hand-off itself is proved on a device. What is proved here is
/// everything a device run would happily show as "it worked" while quietly
/// breaking a rule: which half of the URL the credential is read from, what a
/// Google account is taken to establish, and what reaches a log.
library;

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:twinnin/config/environment.dart';
import 'package:twinnin/domain/api_transport.dart';
import 'package:twinnin/domain/http_client.dart';
import 'package:twinnin/domain/oauth_channel.dart';
import 'package:twinnin/domain/result.dart';

/// Returns a fixed callback without touching the platform.
class _StubChannel implements OAuthChannel {
  _StubChannel(this.callback, {this.supported = true});

  final String? callback;
  final bool supported;
  String? askedFor;

  @override
  Future<bool> get isSupported async => supported;

  @override
  Future<String?> authorize(String url) async {
    askedFor = url;
    if (!supported) throw const OAuthUnsupported();
    return callback;
  }
}

const _config = AppConfig(
  environment: AppEnvironment.dev,
  apiBaseUrl: 'https://project.supabase.co',
  publishableKey: 'anon-key',
);

/// A client whose auth-user, provisioning and status responses are wired.
HttpDomainClient _client(
  String? callback, {
  bool supported = true,
  Map<String, dynamic> status = const {
    'age_eligibility': {'state': 'unknown'},
  },
  bool registrationAvailable = true,
  int provisionStatus = 200,
  void Function(http.Request)? onRequest,
  _StubChannel? channel,
}) => HttpDomainClient(
  ApiTransport(
    config: _config,
    httpClient: MockClient((request) async {
      onRequest?.call(request);
      switch (request.url.path) {
        case '/auth/v1/user':
          return http.Response(jsonEncode({'id': 'user-1'}), 200);
        case '/auth/v1/verify':
          return http.Response(
            jsonEncode({
              'access_token': 'TOK',
              'user': {'id': 'user-1'},
            }),
            200,
          );
        case '/functions/v1/jurisdiction-resolve':
          return http.Response(
            jsonEncode({
              'jurisdiction_code': 'CA-ON',
              'registration_available': registrationAvailable,
              if (registrationAvailable) 'resolution': 'signed.result',
            }),
            200,
          );
        case '/functions/v1/account-provision':
          return http.Response(
            provisionStatus == 200
                ? jsonEncode({'user_id': 'user-1', 'created': true})
                : jsonEncode({'error': 'jurisdiction_not_available'}),
            provisionStatus,
          );
        default:
          return http.Response(jsonEncode(status), 200);
      }
    }),
  ),
  oauth: channel ?? _StubChannel(callback, supported: supported),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the authorize URL names the provider and our own redirect', () async {
    final stub = _StubChannel(null);
    await _client(null, channel: stub).signInWithGoogle();

    final uri = Uri.parse(stub.askedFor!);
    expect(uri.path, '/auth/v1/authorize');
    expect(uri.queryParameters['provider'], 'google');
    // This value has to match the scheme the Android manifest registers and the
    // value allow-listed on the auth service. Those three agreeing is the whole
    // contract, and two of them are not in this repository's Dart.
    expect(
      uri.queryParameters['redirect_to'],
      'ca.twinnin.twinnin://auth-callback',
    );
  });

  test('the token is read from the fragment, never the query', () async {
    // A credential in the query would already have been sent to a server on its
    // way here. The flow puts it after the `#` precisely so it was not.
    var bearer = '';
    final client = _client(
      'ca.twinnin.twinnin://auth-callback#access_token=TOK&token_type=bearer',
      onRequest: (request) {
        if (request.url.path == '/auth/v1/user') {
          bearer = request.headers['authorization'] ?? '';
        }
      },
    );

    expect(await client.signInWithGoogle(), isA<Ok<dynamic>>());
    expect(bearer, 'Bearer TOK');
  });

  test('a query-only callback is refused rather than half-trusted', () async {
    final result = await _client(
      'ca.twinnin.twinnin://auth-callback?access_token=TOK',
    ).signInWithGoogle();

    expect(result, isA<Failure<dynamic>>());
    expect((result as Failure).failure.code, 'provider_denied');
  });

  test('a closed browser is cancelled, not an error', () async {
    final result = await _client(null).signInWithGoogle();
    expect((result as Failure).failure.code, 'provider_cancelled');
  });

  test('an unsupported platform is reported, never hung on', () async {
    final client = _client(null, supported: false);
    expect(await client.providerSignInAvailable(), isFalse);

    final result = await client.signInWithGoogle();
    expect((result as Failure).failure.code, 'provider_unsupported');
  });

  test('a signed-in Google user is not thereby age eligible', () async {
    // Rule 64. Google asserting that an email address is real is not Google
    // asserting that its owner is 18, and five concepts stay five. The server
    // says `unknown`; the client reports `unknown` and stays non-interactive.
    final result =
        await _client(
              'ca.twinnin.twinnin://auth-callback#access_token=TOK',
              status: const {
                'age_eligibility': {'state': 'unknown'},
                'account_verification': {'verified': true},
              },
            ).signInWithGoogle()
            as Ok;

    expect(result.value.accountVerified, isTrue);
    expect(result.value.canInteract, isFalse);
  });

  test('no access token or callback URL ever reaches a log', () async {
    // Rule 50: platform logs are stored outside Canada, so a logged callback
    // URL is an exported credential, not untidiness.
    final lines = <String>[];
    final previous = debugPrint;
    debugPrint = (message, {wrapWidth}) => lines.add(message ?? '');
    addTearDown(() => debugPrint = previous);

    await _client(
      'ca.twinnin.twinnin://auth-callback#access_token=SECRET-TOKEN',
    ).signInWithGoogle();

    final dump = lines.join('\n');
    expect(dump.contains('SECRET-TOKEN'), isFalse);
    expect(dump.contains('auth-callback'), isFalse);
    expect(dump.contains('access_token'), isFalse);
  });

  group('CR-035 — the domain identity a sign-in used to skip', () {
    // The defect: a verified session with no `app.users` row reached no domain
    // endpoint at all. These assert the repair runs on the sign-in path, not
    // merely that the endpoint exists.

    test('signing in provisions before it reads any domain state', () async {
      final calls = <String>[];
      final client = _client(
        'ca.twinnin.twinnin://auth-callback#access_token=TOK',
        onRequest: (r) => calls.add(r.url.path),
      );

      expect(await client.signInWithGoogle(), isA<Ok<dynamic>>());

      // Order is the whole point: resolve, provision, and only then ask the
      // domain a question it can now answer.
      expect(
        calls,
        containsAllInOrder([
          '/auth/v1/user',
          '/functions/v1/jurisdiction-resolve',
          '/functions/v1/account-provision',
          '/functions/v1/age-eligibility-status',
        ]),
      );
    });

    test('the resolution is passed through, never a bare code', () async {
      // CR-035: an arbitrary jurisdiction code from a client is not evidence.
      // The client forwards what the server signed and nothing else.
      Map<String, dynamic>? sent;
      final client = _client(
        'ca.twinnin.twinnin://auth-callback#access_token=TOK',
        onRequest: (r) {
          if (r.url.path == '/functions/v1/account-provision') {
            sent = jsonDecode(r.body) as Map<String, dynamic>;
          }
        },
      );

      await client.signInWithGoogle();

      expect(sent?['resolution'], 'signed.result');
      // And no user id: identity comes from the verified JWT server-side, so
      // there is nowhere for a caller to name someone else (rule 56).
      expect(sent?.containsKey('user_id'), isFalse);
      expect(sent?.containsKey('jurisdiction_code'), isFalse);
    });

    test('a closed jurisdiction stops the sign-in', () async {
      final client = _client(
        'ca.twinnin.twinnin://auth-callback#access_token=TOK',
        registrationAvailable: false,
      );

      final result = await client.signInWithGoogle();
      expect((result as Failure).failure.code, 'registration_unavailable');
    });

    test('a failed provision is not reported as a failed sign-in', () async {
      // The session is real and the code was right. Continuing to
      // age-eligibility-status would produce a 401 the user would read as
      // "your code was wrong", which is the exact confusion the defect caused.
      final calls = <String>[];
      final client = _client(
        'ca.twinnin.twinnin://auth-callback#access_token=TOK',
        provisionStatus: 400,
        onRequest: (r) => calls.add(r.url.path),
      );

      final result = await client.signInWithGoogle();
      expect(result, isA<Failure<dynamic>>());
      expect(calls, isNot(contains('/functions/v1/age-eligibility-status')));
    });

    test(
      'the code path provisions too — the defect was never Google-specific',
      () async {
        final calls = <String>[];
        final client = _client(null, onRequest: (r) => calls.add(r.url.path));

        await client.confirmAccountVerificationCode(
          contact: 'someone@twinnin.invalid',
          code: '12345678',
        );

        expect(calls, contains('/functions/v1/account-provision'));
      },
    );
  });

  test('the correlation id is a UUID, because SQL treats it as one', () async {
    // The defect this covers broke account provisioning on the first real device
    // sign-in and was invisible to every hosted check, because curl sent no
    // x-correlation-id at all and the server generated its own. Several domain
    // functions pass this value into a `uuid` parameter — audit_write's
    // p_correlation_id among them — so sixteen hex characters became SQLSTATE 22P02
    // and a 500 AFTER the handler had done its work.
    final seen = <String>[];
    final client = _client(
      'ca.twinnin.twinnin://auth-callback#access_token=TOK',
      onRequest: (r) {
        final id = r.headers['x-correlation-id'];
        if (id != null) seen.add(id);
      },
    );

    await client.signInWithGoogle();

    expect(seen, isNotEmpty);
    final uuid = RegExp(
      r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
    );
    for (final id in seen) {
      expect(uuid.hasMatch(id), isTrue, reason: '"$id" is not a v4 UUID');
    }
    // And distinct per request, or correlation stops meaning anything.
    expect(seen.toSet().length, seen.length);
  });

  test('the platform channel is the only route to the browser', () async {
    // A regression here means someone added a package to open a URL, which is
    // the dependency this was deliberately built natively to avoid.
    const channel = MethodChannel('ca.twinnin/oauth');
    final calls = <String>[];
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call.method);
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

    await const OAuthChannel().authorize('https://example.invalid/authorize');
    expect(calls, contains('start'));

    // The support probe must not consume a pending callback: a cold-started
    // app would otherwise discard the sign-in it was woken up by.
    await const OAuthChannel().isSupported;
    expect(calls, contains('ping'));
    expect(calls, isNot(contains('takePending')));
  });

  // Regression (owner's emulator, 2026-12-05): a Google session was built from /auth/v1/user, which carries no refresh
  // token and no expiry — so an hour after sign-in every call was a 401 that was never renewed (calls-incoming, every
  // poll). The grant is in the callback fragment and must be kept.
  group('the session a Google sign-in leaves behind', () {
    const callback =
        'ca.twinnin.twinnin://auth-callback#access_token=TOK&expires_in=3600&expires_at=1999999999'
        '&refresh_token=GRANT&token_type=bearer&provider_token=GOOGLE';

    ApiTransport transport(List<String> paths, {DateTime Function()? now}) =>
        ApiTransport(
          config: _config,
          now: now,
          httpClient: MockClient((request) async {
            paths.add(request.url.path);
            switch (request.url.path) {
              case '/auth/v1/user':
                return http.Response(jsonEncode({'id': 'user-1'}), 200);
              case '/auth/v1/token':
                return http.Response(
                  jsonEncode({
                    'access_token': 'TOK2',
                    'refresh_token': 'GRANT2',
                    'expires_in': 3600,
                  }),
                  200,
                );
              case '/functions/v1/jurisdiction-resolve':
                return http.Response(
                  jsonEncode({
                    'registration_available': true,
                    'resolution': 'signed.result',
                  }),
                  200,
                );
              default:
                return http.Response(
                  jsonEncode({
                    'age_eligibility': {'state': 'unknown'},
                    'call': null,
                  }),
                  200,
                );
            }
          }),
        );

    test('keeps the refresh grant and the expiry from the callback', () async {
      final t = transport([]);
      final client = HttpDomainClient(t, oauth: _StubChannel(callback));
      expect(await client.signInWithGoogle(), isA<Ok<dynamic>>());
      final session = t.session!;
      expect(session.accessToken, 'TOK');
      expect(session.canRefresh, isTrue, reason: 'the grant must survive');
      expect(session.refreshToken, 'GRANT');
      expect(
        session.expiresAt,
        DateTime.fromMillisecondsSinceEpoch(1999999999 * 1000, isUtc: true),
      );
      expect(
        session.toStored(),
        isNotNull,
        reason: 'a refreshable session is kept across a restart',
      );
    });

    test(
      'an hour later, the next call RENEWS instead of looping on 401',
      () async {
        var clock = DateTime.utc(
          2033,
          5,
          18,
        ); // before expires_at (2033-05-18T03:33:19Z)
        final paths = <String>[];
        final t = transport(paths, now: () => clock);
        final client = HttpDomainClient(t, oauth: _StubChannel(callback));
        await client.signInWithGoogle();
        clock = clock.add(const Duration(hours: 4)); // past expiry
        paths.clear();
        final r = await t.callFunction('calls-incoming', body: const {});
        expect(r, isA<Ok<dynamic>>());
        expect(paths, ['/auth/v1/token', '/functions/v1/calls-incoming']);
        expect(t.session!.accessToken, 'TOK2');
      },
    );

    test(
      'NEGATIVE: a callback without a grant leaves an unrefreshable session, as before',
      () async {
        final t = transport([]);
        final client = HttpDomainClient(
          t,
          oauth: _StubChannel(
            'ca.twinnin.twinnin://auth-callback#access_token=TOK',
          ),
        );
        await client.signInWithGoogle();
        expect(t.session!.canRefresh, isFalse);
      },
    );
  });
}
