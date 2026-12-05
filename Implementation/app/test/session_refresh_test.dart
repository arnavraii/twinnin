/// A journey must survive token expiry.
///
/// The requirement, set after a DEV review token expired twice mid-capture and
/// dropped the client to sign-in: expiry must not cost onboarding progress,
/// discovery context, an active game, or later a chat or a call. Extending the
/// token's life was ruled out as the answer — the fix is a real refresh path on
/// the existing authentication architecture.
///
/// What is asserted here is the part that can be: the transport's behaviour
/// around expiry, refresh, retry, persistence and failure. What is NOT asserted
/// here is that a real device survives a real hour; that is the hosted check.
///
/// **No token value is ever printed by these tests.** A token in a test's
/// output is a token in a CI log (rule 50).
library;

import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:twinnin/config/environment.dart';
import 'package:twinnin/domain/api_transport.dart';
import 'package:twinnin/domain/result.dart';
import 'package:twinnin/domain/session_store.dart';

/// Answers whatever the test tells it to, and records what it was asked.
class _Fake extends http.BaseClient {
  _Fake(this.handler);

  final Future<http.Response> Function(http.BaseRequest request, String body)
  handler;
  final List<String> paths = [];
  int refreshes = 0;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final body = request is http.Request ? request.body : '';
    paths.add(
      request.url.path +
          (request.url.query.isEmpty ? '' : '?${request.url.query}'),
    );
    if (request.url.path.endsWith('/token')) refreshes++;
    final response = await handler(request, body);
    return http.StreamedResponse(
      Stream.value(response.bodyBytes),
      response.statusCode,
      headers: response.headers,
    );
  }
}

AppConfig _config() => AppConfig(
  environment: AppEnvironment.dev,
  apiBaseUrl: 'https://example.invalid',
  publishableKey: 'test-key',
);

AuthSession _session({
  required DateTime expiresAt,
  String? refresh = 'grant',
}) => AuthSession(
  accessToken: 'access',
  userId: 'user-1',
  refreshToken: refresh,
  expiresAt: expiresAt,
);

http.Response _ok(Map<String, Object?> body) =>
    http.Response(jsonEncode(body), 200);

void main() {
  late DateTime now;
  DateTime clock() => now;

  setUp(() => now = DateTime.utc(2026, 11, 12, 12));

  test(
    'a token close to expiry is refreshed BEFORE the request is sent',
    () async {
      final fake = _Fake((request, body) async {
        if (request.url.path.endsWith('/token')) {
          return _ok({
            'access_token': 'fresh',
            'refresh_token': 'grant2',
            'expires_in': 3600,
          });
        }
        return _ok({'ok': true});
      });
      final transport = ApiTransport(
        config: _config(),
        httpClient: fake,
        now: clock,
      );
      transport.adopt(
        _session(expiresAt: now.add(const Duration(seconds: 30))),
      );

      await transport.callFunction('matches-list');

      expect(fake.refreshes, 1);
      // Refreshed first, then the call — not the other way round.
      expect(fake.paths.first, contains('/token'));
      expect(transport.session!.accessToken, 'fresh');
      // The ROTATED grant is kept. Holding the old one would work once.
      expect(transport.session!.refreshToken, 'grant2');
    },
  );

  test('a token with time left is not refreshed', () async {
    final fake = _Fake((request, body) async => _ok({'ok': true}));
    final transport = ApiTransport(
      config: _config(),
      httpClient: fake,
      now: clock,
    );
    transport.adopt(_session(expiresAt: now.add(const Duration(hours: 1))));

    await transport.callFunction('matches-list');

    expect(fake.refreshes, 0);
  });

  test(
    'a 401 is retried ONCE behind a refresh — the server clock wins',
    () async {
      var calls = 0;
      final fake = _Fake((request, body) async {
        if (request.url.path.endsWith('/token')) {
          return _ok({'access_token': 'fresh', 'expires_in': 3600});
        }
        calls++;
        // Expired as far as the SERVER is concerned, however the client's clock
        // read.
        return calls == 1 ? http.Response('{}', 401) : _ok({'ok': true});
      });
      final transport = ApiTransport(
        config: _config(),
        httpClient: fake,
        now: clock,
      );
      transport.adopt(_session(expiresAt: now.add(const Duration(hours: 1))));

      final result = await transport.callFunction('matches-list');

      expect(result, isA<Ok<Map<String, dynamic>>>());
      expect(fake.refreshes, 1);
      expect(calls, 2);
    },
  );

  test('a second 401 after a fresh token is an answer, not a loop', () async {
    final fake = _Fake((request, body) async {
      if (request.url.path.endsWith('/token')) {
        return _ok({'access_token': 'fresh', 'expires_in': 3600});
      }
      return http.Response('{}', 401);
    });
    final transport = ApiTransport(
      config: _config(),
      httpClient: fake,
      now: clock,
    );
    transport.adopt(_session(expiresAt: now.add(const Duration(hours: 1))));

    final result = await transport.callFunction('matches-list');

    expect(result, isA<Failure<Map<String, dynamic>>>());
    expect(fake.refreshes, 1, reason: 'one refresh, not a retry storm');
  });

  test('concurrent calls share ONE refresh', () async {
    final fake = _Fake((request, body) async {
      if (request.url.path.endsWith('/token')) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
        return _ok({
          'access_token': 'fresh',
          'refresh_token': 'grant2',
          'expires_in': 3600,
        });
      }
      return _ok({'ok': true});
    });
    final transport = ApiTransport(
      config: _config(),
      httpClient: fake,
      now: clock,
    );
    transport.adopt(_session(expiresAt: now.add(const Duration(seconds: 10))));

    await Future.wait([
      transport.callFunction('matches-list'),
      transport.callFunction('games-state'),
      transport.callFunction('age-eligibility-status'),
    ]);

    // Three refreshes would race to rotate the same grant, and two of them
    // would lose — which looks exactly like being signed out.
    expect(fake.refreshes, 1);
  });

  test('a REFUSED grant signs out, and clears what was stored', () async {
    final store = MemorySessionStore();
    final fake = _Fake((request, body) async {
      if (request.url.path.endsWith('/token')) return http.Response('{}', 400);
      return _ok({'ok': true});
    });
    final transport = ApiTransport(
      config: _config(),
      httpClient: fake,
      store: store,
      now: clock,
    );
    transport.adopt(_session(expiresAt: now.add(const Duration(seconds: 10))));
    expect(await store.read(), isNotNull);

    final result = await transport.callFunction('matches-list');

    expect(result, isA<Failure<Map<String, dynamic>>>());
    expect(transport.isAuthenticated, isFalse);
    expect(await store.read(), isNull, reason: 'a dead grant is not kept');
  });

  test('an UNREACHABLE refresh is not a logout', () async {
    final store = MemorySessionStore();
    final fake = _Fake((request, body) async {
      if (request.url.path.endsWith('/token')) throw const SocketishError();
      return _ok({'ok': true});
    });
    final transport = ApiTransport(
      config: _config(),
      httpClient: fake,
      store: store,
      now: clock,
    );
    transport.adopt(_session(expiresAt: now.add(const Duration(seconds: 10))));

    await transport.callFunction('matches-list');

    // The session SURVIVES. A dropped network must not cost someone their
    // place; the next attempt on a working connection resumes.
    expect(transport.isAuthenticated, isTrue);
    expect(await store.read(), isNotNull);
  });

  group('process resume', () {
    test('a stored session comes back without signing in', () async {
      final store = MemorySessionStore();
      await store.write(
        StoredSession(
          accessToken: 'access',
          refreshToken: 'grant',
          userId: 'user-1',
          expiresAt: now.add(const Duration(hours: 1)),
        ),
      );
      final fake = _Fake((request, body) async => _ok({'ok': true}));
      final transport = ApiTransport(
        config: _config(),
        httpClient: fake,
        store: store,
        now: clock,
      );

      expect(await transport.restore(), isTrue);
      expect(transport.session!.userId, 'user-1');
      expect(fake.refreshes, 0, reason: 'it had time left');
    });

    test(
      'a session that expired while the app was CLOSED is refreshed, not dropped',
      () async {
        final store = MemorySessionStore();
        await store.write(
          StoredSession(
            accessToken: 'stale',
            refreshToken: 'grant',
            userId: 'user-1',
            expiresAt: now.subtract(const Duration(hours: 5)),
          ),
        );
        final fake = _Fake((request, body) async {
          if (request.url.path.endsWith('/token')) {
            return _ok({'access_token': 'fresh', 'expires_in': 3600});
          }
          return _ok({'ok': true});
        });
        final transport = ApiTransport(
          config: _config(),
          httpClient: fake,
          store: store,
          now: clock,
        );

        expect(await transport.restore(), isTrue);
        expect(fake.refreshes, 1);
        expect(transport.session!.accessToken, 'fresh');
      },
    );

    test(
      'nothing stored means nothing restored, and no call is made',
      () async {
        final fake = _Fake((request, body) async => _ok({'ok': true}));
        final transport = ApiTransport(
          config: _config(),
          httpClient: fake,
          store: MemorySessionStore(),
          now: clock,
        );

        expect(await transport.restore(), isFalse);
        expect(fake.paths, isEmpty);
      },
    );

    test('a session with no refresh grant is never written down', () async {
      // The DEV review build's compiled-in token is one of these. It is not
      // given a longer life to compensate, and it is not persisted either.
      final store = MemorySessionStore();
      final transport = ApiTransport(
        config: _config(),
        httpClient: _Fake((request, body) async => _ok({'ok': true})),
        store: store,
        now: clock,
      );
      transport.adopt(
        const AuthSession(accessToken: 'review', userId: 'user-1'),
      );
      expect(await store.read(), isNull);
    });
  });

  group('foreground resume', () {
    test('coming back after a long sleep refreshes', () async {
      final fake = _Fake((request, body) async {
        if (request.url.path.endsWith('/token')) {
          return _ok({'access_token': 'fresh', 'expires_in': 3600});
        }
        return _ok({'ok': true});
      });
      final transport = ApiTransport(
        config: _config(),
        httpClient: fake,
        now: clock,
      );
      transport.adopt(_session(expiresAt: now.add(const Duration(hours: 1))));

      // The device slept for two hours.
      now = now.add(const Duration(hours: 2));
      expect(await transport.refreshIfNeeded(), isTrue);
      expect(fake.refreshes, 1);
    });

    test('coming back after a short sleep does not', () async {
      final fake = _Fake((request, body) async => _ok({'ok': true}));
      final transport = ApiTransport(
        config: _config(),
        httpClient: fake,
        now: clock,
      );
      transport.adopt(_session(expiresAt: now.add(const Duration(hours: 1))));

      now = now.add(const Duration(minutes: 5));
      expect(await transport.refreshIfNeeded(), isTrue);
      expect(fake.refreshes, 0);
    });
  });

  group('the store', () {
    test('a malformed stored value is no session, not a crash', () async {
      final store = _RawStore('not json at all');
      expect(await store.read(), isNull);
    });

    test('a store that throws is no session, not a crash', () async {
      final store = _ThrowingStore();
      expect(await store.read(), isNull);
      // And writing to it must not take the caller down either.
      await store.write(
        StoredSession(
          accessToken: 'a',
          refreshToken: 'b',
          userId: 'c',
          expiresAt: DateTime.utc(2030),
        ),
      );
    });

    test('a round trip preserves exactly what the auth service said', () async {
      final store = _RawStore(null);
      final expires = DateTime.utc(2026, 11, 12, 13, 30);
      await store.write(
        StoredSession(
          accessToken: 'a',
          refreshToken: 'b',
          userId: 'c',
          expiresAt: expires,
        ),
      );
      final back = await store.read();
      expect(back!.userId, 'c');
      expect(back.expiresAt, expires);
    });
  });
}

class SocketishError implements Exception {
  const SocketishError();
}

class _RawStore extends CodecSessionStore {
  _RawStore(this._raw);
  String? _raw;

  @override
  Future<void> clearRaw() async => _raw = null;

  @override
  Future<String?> readRaw() async => _raw;

  @override
  Future<void> writeRaw(String value) async => _raw = value;
}

class _ThrowingStore extends CodecSessionStore {
  @override
  Future<void> clearRaw() async => throw const SocketishError();

  @override
  Future<String?> readRaw() async => throw const SocketishError();

  @override
  Future<void> writeRaw(String value) async => throw const SocketishError();
}
