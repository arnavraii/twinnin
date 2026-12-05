/// The HTTP transport — the only place in the client that makes a request.
///
/// Everything above this file speaks in [Result] and domain types; everything
/// below it is status codes and JSON. Keeping that seam narrow is what makes the
/// rules below checkable in one place rather than in every endpoint:
///
/// * **Nothing is written directly to a protected table** (rule 42). There is no
///   method here that takes a table name. Every call goes to a named function
///   endpoint whose server side is the authoritative writer; the client holds the
///   publishable key, which by itself can reach nothing authoritative.
/// * **Region pinning is caller-asserted** (CR-026). Every request carries
///   `x-region`, and the server guard fails closed when it is absent or wrong.
/// * **A correlation id is generated per request** and returned on failure, so a
///   support question can be traced without the response carrying any detail
///   about why it failed.
/// * **Rule 50.** No token, contact, code, answer, preference value or server
///   prose is ever logged. [ApiTransport] logs a method, a path, a status and a
///   correlation id — nothing else — and the test
///   `test/http_transport_test.dart` asserts the shape rather than trusting it.
/// * **Disclosure parity** (TDD E2). Failures are mapped to a [FailureKind] and
///   an opaque code. Server prose is discarded at this boundary, not rendered
///   somewhere further up and hoped to be unreachable.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart' show ValueNotifier;
import 'package:http/http.dart' as http;

import '../config/environment.dart';
import '../observability/analytics.dart';
import 'result.dart';
import 'session_store.dart';

/// The caller's session. Held in memory only.
///
/// **It is now persisted, and that is a deliberate reversal of the M6 note this
/// comment used to carry.** M6 had no durable-session requirement, so a refresh
/// token at rest was a credential nothing needed. The post-M7 prerequisite
/// workstream has the opposite requirement: a journey must survive token expiry
/// without losing onboarding progress, discovery context or an active game.
/// TDD 4 already allows for it — "local cache stores non-sensitive
/// presentation state and resumable session metadata; server remains
/// canonical" — and the token goes to the platform's own secure store, never
/// to a plain file.
class AuthSession {
  const AuthSession({
    required this.accessToken,
    required this.userId,
    this.refreshToken,
    this.expiresAt,
  });

  final String accessToken;
  final String userId;

  /// The grant that obtains a new access token. Null for a session that cannot
  /// be refreshed — the DEV review build's compiled-in token is one, and it is
  /// NOT made longer-lived to compensate (the product owner ruled that out);
  /// it simply has no refresh path, like any token issued outside a sign-in.
  final String? refreshToken;

  /// When the access token stops being accepted. Null means unknown, which is
  /// treated as "do not pre-emptively refresh" — a guess would either refresh
  /// constantly or never.
  final DateTime? expiresAt;

  bool get canRefresh => (refreshToken ?? '').isNotEmpty;

  AuthSession copyWith({
    String? accessToken,
    String? refreshToken,
    DateTime? expiresAt,
  }) => AuthSession(
    accessToken: accessToken ?? this.accessToken,
    userId: userId,
    refreshToken: refreshToken ?? this.refreshToken,
    expiresAt: expiresAt ?? this.expiresAt,
  );

  StoredSession? toStored() => canRefresh && expiresAt != null
      ? StoredSession(
          accessToken: accessToken,
          refreshToken: refreshToken!,
          userId: userId,
          expiresAt: expiresAt!,
        )
      : null;

  static AuthSession fromStored(StoredSession stored) => AuthSession(
    accessToken: stored.accessToken,
    userId: stored.userId,
    refreshToken: stored.refreshToken,
    expiresAt: stored.expiresAt,
  );
}

/// CR-053 (approved 2026-11-19). The endpoints a `503 region_not_pinned` may be
/// retried on — and ONLY these.
///
/// The platform occasionally runs a function outside `ca-central-1` despite
/// `x-region`; the server's guard refuses before doing anything, so residency
/// holds and only availability is lost. The guard is never softened. The client
/// retries, but only a call that is safe to send twice **by the server's own
/// contract**, so a retry can never become a second action:
///
/// * **Read-only** endpoints — they change nothing.
/// * **Idempotent by design**: `games-round` returns the open round to every
///   caller (rule 78); `games-answer` treats an identical retry as the same
///   answer; `games-ready` sets the caller's own readiness, which is a state, not
///   a count; `chat-send` is keyed on a client token reused for every retry.
///
/// Everything else — starting or accepting a call, a vote, a like, a report, a
/// block, an invitation, Keep Talking, a profile or media write, and anything
/// that reaches Google — is NOT here and fails closed on the first refusal.
/// Adding a name here is a claim about the server; `test/region_retry_test.dart`
/// pins the list so it cannot grow silently.
const Set<String> regionRetrySafeEndpoints = {
  // read-only
  'age-eligibility-status', 'calls-incoming', 'calls-status', 'chat-header',
  'chat-messages', 'chemistry-summary', 'connections-list', 'dates-view',
  'discovery-feed', 'entitlements-view', 'flags-view', 'games-reveal',
  'games-state', 'interests-list', 'matches-list', 'media-list',
  'profile-readiness', 'restriction-status', 'safety-resources',
  // idempotent by the server's contract
  'games-round', 'games-answer', 'games-ready', 'chat-send',
};

/// Retries after the first refusal. Bounded: a platform placing every request
/// out of region is an outage to report, not something to retry through.
const int regionRetryLimit = 2;

class ApiTransport {
  ApiTransport({
    required AppConfig config,
    http.Client? httpClient,
    SessionStore? store,
    DateTime Function()? now,
    Future<void> Function(Duration)? pause,
  }) : _config = config,
       _http = httpClient ?? http.Client(),
       _store = store ?? MemorySessionStore(),
       _now = now ?? DateTime.now,
       _pause = pause ?? Future<void>.delayed {
    // Checked here as well as at construction of AppConfig, because this is the
    // object that would actually carry a production key onto the wire.
    _config.assertNotProduction();
  }

  final AppConfig _config;
  final http.Client _http;
  final SessionStore _store;
  final DateTime Function() _now;
  final Future<void> Function(Duration) _pause;
  final Random _random = Random();

  /// M11-A follow-up. Bumped whenever the SERVER refuses a call as `account_restricted`, so the
  /// shell can show SF-09. A signal only: the refusal itself is the server's (rule 6).
  final ValueNotifier<int> restrictedRefusals = ValueNotifier<int>(0);

  /// CR-055. Bumped whenever the SERVER refuses the person's own request as
  /// `jurisdiction_unavailable`, so the shell can show SY-12 — never SF-09: a jurisdiction that is
  /// not currently available is not a decision about the person.
  final ValueNotifier<int> jurisdictionUnavailableRefusals = ValueNotifier<int>(
    0,
  );

  AuthSession? _session;
  AuthSession? get session => _session;
  bool get isAuthenticated => _session != null;

  /// The refresh in flight, if any. ONE AT A TIME, shared by every caller.
  /// Without this, a screen that fires three requests at once on resume sends
  /// three refreshes, and the auth service may rotate the grant out from under
  /// two of them — which looks exactly like being signed out.
  Future<bool>? _refreshing;

  void adopt(AuthSession session) {
    _session = session;
    final stored = session.toStored();
    if (stored != null) unawaited(_store.write(stored));
  }

  void clear() {
    _session = null;
    unawaited(_store.clear());
  }

  /// Brings back the session this device last had, if there is one.
  ///
  /// Called at launch, before anything is shown that depends on being signed
  /// in. A stored session whose access token has already expired is REFRESHED
  /// rather than discarded — expiry while the app was closed is the ordinary
  /// case, not a sign-out.
  Future<bool> restore() async {
    final stored = await _store.read();
    if (stored == null) return false;
    _session = AuthSession.fromStored(stored);
    if (stored.needsRefresh(_now())) return refresh();
    return true;
  }

  /// Exchanges the refresh grant for a new access token.
  ///
  /// False means the session is gone for good and the caller signs in again.
  /// True means it is still usable — INCLUDING when the attempt failed for a
  /// reason that is not the session's fault, because a dropped network is not
  /// a logout.
  Future<bool> refresh() {
    final inFlight = _refreshing;
    if (inFlight != null) return inFlight;
    final attempt = _refresh();
    _refreshing = attempt;
    return attempt.whenComplete(() => _refreshing = null);
  }

  Future<bool> _refresh() async {
    final session = _session;
    if (session == null || !session.canRefresh) return false;

    final http.Response response;
    try {
      response = await _http
          .post(
            Uri.parse(
              '${_config.apiBaseUrl}/auth/v1/token?grant_type=refresh_token',
            ),
            headers: {..._config.headers, 'content-type': 'application/json'},
            body: jsonEncode({'refresh_token': session.refreshToken}),
          )
          .timeout(_timeout);
    } catch (_) {
      // UNREACHABLE IS NOT UNAUTHORIZED. The session is kept so the next
      // attempt, on a working network, resumes rather than restarts.
      log.warn('auth.refresh_unreachable');
      return true;
    }

    log.info('auth.refresh', {'status': response.statusCode});

    if (response.statusCode == 400 || response.statusCode == 401) {
      // The grant itself is refused — expired, revoked, or already rotated.
      // This one IS a sign-out, and the stored copy goes with it.
      clear();
      return false;
    }
    if (response.statusCode < 200 || response.statusCode >= 300) return true;

    final decoded = jsonDecode(response.body);
    if (decoded is! Map<String, dynamic>) return true;
    final access = decoded['access_token'];
    final rotated = decoded['refresh_token'];
    if (access is! String || access.isEmpty) return true;

    adopt(
      session.copyWith(
        accessToken: access,
        // The service may ROTATE the grant. Keeping the old one would work
        // once and then fail, which is the worst of both.
        refreshToken: rotated is String && rotated.isNotEmpty
            ? rotated
            : session.refreshToken,
        expiresAt: _expiryFrom(decoded),
      ),
    );
    return true;
  }

  /// Refreshes only if the token is close to expiry. Called when the app
  /// returns to the foreground, where the interesting case is a device that
  /// was asleep for longer than a token lives.
  Future<bool> refreshIfNeeded() async {
    final current = _session;
    if (current == null || !current.canRefresh || current.expiresAt == null) {
      return current != null;
    }
    if (!_now().isBefore(
      current.expiresAt!.subtract(const Duration(minutes: 2)),
    )) {
      return refresh();
    }
    return true;
  }

  DateTime _expiryFrom(Map<String, dynamic> body) {
    final at = body['expires_at'];
    if (at is int) {
      return DateTime.fromMillisecondsSinceEpoch(at * 1000, isUtc: true);
    }
    final seconds = body['expires_in'];
    if (seconds is int) return _now().toUtc().add(Duration(seconds: seconds));
    // Unknown. One hour is the service's own default, and it is only ever used
    // to decide WHEN to refresh early — never whether a token is still valid,
    // which is the server's call.
    return _now().toUtc().add(const Duration(hours: 1));
  }

  static const _timeout = Duration(seconds: 15);

  /// A correlation id, as a **UUID**.
  ///
  /// It was sixteen hex characters, which is a perfectly good id and is not a UUID —
  /// and several domain functions pass this value straight into a `uuid` parameter,
  /// `audit_write`'s `p_correlation_id` among them. The result was a 500 on the first
  /// real device sign-in while every curl-driven hosted check passed, because curl sent
  /// no header at all. The server now normalises a malformed id rather than failing, and
  /// this emits a well-formed one so the two sides still correlate on the SAME value.
  ///
  /// Version 4, variant 1. Not cryptographically sourced and does not need to be: it
  /// identifies a request in a log, and carries nothing about the user (rule 50).
  String _correlationId() {
    const hex = '0123456789abcdef';
    final chars = List<String>.generate(36, (i) {
      if (i == 8 || i == 13 || i == 18 || i == 23) return '-';
      if (i == 14) return '4';
      if (i == 19) return hex[8 + _random.nextInt(4)];
      return hex[_random.nextInt(16)];
    });
    return chars.join();
  }

  /// Calls a function endpoint. [path] is a function name, never a table.
  ///
  /// [authenticated] defaults to true and is opted out of explicitly, never by
  /// omission: an endpoint that forgets is authenticated, not open. Exactly one
  /// caller passes false — `jurisdiction-resolve`, which by design runs before
  /// an account exists (CR-035).
  Future<Result<Map<String, dynamic>>> callFunction(
    String name, {
    Map<String, dynamic>? body,
    bool authenticated = true,
  }) => _send(
    'POST',
    '/functions/v1/$name',
    body: body,
    authenticated: authenticated,
    label: name,
  );

  /// Calls a GoTrue endpoint. Separate from [callFunction] because these are the
  /// only calls that legitimately carry a contact or a one-time code, and that
  /// distinction is worth being able to see.
  Future<Result<Map<String, dynamic>>> callAuth(
    String path, {
    Map<String, dynamic>? body,
    bool authenticated = false,
  }) => _send(
    'POST',
    '/auth/v1/$path',
    body: body,
    authenticated: authenticated,
    label: 'auth.$path',
  );

  /// The provider authorize URL.
  ///
  /// Built here because this is the file that knows the base URL, and because
  /// `redirect_to` has to match the scheme the platform side is registered to
  /// receive. They are two halves of one contract and drift silently apart if
  /// they are written in two places.
  Uri providerAuthorizeUri(String provider, {required String redirectTo}) =>
      Uri.parse('${_config.apiBaseUrl}/auth/v1/authorize').replace(
        queryParameters: {'provider': provider, 'redirect_to': redirectTo},
      );

  /// Reads the signed-in user back from the auth service.
  ///
  /// The provider flow needs this because a redirect delivers a bare token with
  /// no user object attached. The id is read from the **server** rather than
  /// decoded out of the token locally: a client that parses its own JWT to
  /// learn who it is has decided something it was given (rule 6).
  Future<Result<Map<String, dynamic>>> authUser(String accessToken) => _send(
    'GET',
    '/auth/v1/user',
    authenticated: false,
    bearer: accessToken,
    label: 'auth.user',
  );

  Future<Result<Map<String, dynamic>>> _send(
    String method,
    String path, {
    Map<String, dynamic>? body,
    required bool authenticated,
    String? bearer,
    required String label,
    bool retried = false,
    int regionRetries = 0,
  }) async {
    if (authenticated && _session == null) {
      // Short-circuited rather than sent: an unauthenticated call would be
      // refused by the server anyway, and sending it would put the attempt in a
      // log for no benefit.
      return const Result.failure(
        DomainFailure(kind: FailureKind.unauthenticated, code: 'no_session'),
      );
    }

    // AHEAD OF TIME, not after the failure. A token that expires mid-request
    // has already cost the user the request; refreshing a couple of minutes
    // early costs one call and removes the whole class of failure.
    if (authenticated && bearer == null) {
      final current = _session;
      if (current != null &&
          current.canRefresh &&
          current.expiresAt != null &&
          !_now().isBefore(
            current.expiresAt!.subtract(const Duration(minutes: 2)),
          )) {
        if (!await refresh()) {
          return _fail(FailureKind.unauthenticated, 'session_expired');
        }
      }
    }

    final correlationId = _correlationId();
    final uri = Uri.parse('${_config.apiBaseUrl}$path');
    final headers = <String, String>{
      ..._config.headers,
      'x-correlation-id': correlationId,
      if (authenticated) 'authorization': 'Bearer ${_session!.accessToken}',
      // A token not yet adopted as the session — the provider flow verifying
      // what the redirect handed it before it trusts it.
      if (bearer != null) 'authorization': 'Bearer $bearer',
    };

    try {
      final response =
          await (method == 'GET'
                  ? _http.get(uri, headers: headers)
                  : _http.post(
                      uri,
                      headers: headers,
                      body: jsonEncode(body ?? const {}),
                    ))
              .timeout(_timeout);

      // Status, not content. The response body may hold a display name, a band
      // key or an error code, and none of those belongs in an operational log
      // that is stored outside Canada (rule 50).
      log.info('api.completed', {
        'endpoint': label,
        'status': response.statusCode,
        'correlation_id': correlationId,
      });

      // THE SERVER'S CLOCK IS THE ONE THAT COUNTS. However carefully the
      // expiry was tracked, only the server decides a token is finished — so a
      // 401 on an authenticated call is retried ONCE behind a refresh. Once,
      // because a second 401 after a fresh token is a real authorization
      // answer and retrying it would be a loop.
      if (response.statusCode == 401 &&
          authenticated &&
          bearer == null &&
          !retried &&
          (_session?.canRefresh ?? false)) {
        if (await refresh()) {
          return _send(
            method,
            path,
            body: body,
            authenticated: authenticated,
            bearer: bearer,
            label: label,
            retried: true,
          );
        }
        return _fail(
          FailureKind.unauthenticated,
          'session_expired',
          correlationId: correlationId,
        );
      }

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final decoded = response.body.isEmpty
            ? const <String, dynamic>{}
            : jsonDecode(response.body);
        if (decoded is! Map<String, dynamic>) {
          return _fail(FailureKind.unavailable, 'malformed_response');
        }
        return Result.ok(decoded);
      }

      final code = _codeFor(response);
      // CR-053. Only the exact refusal, only a function endpoint on the
      // approved list, only a bounded number of times. Anything else — another
      // 503, another code, another endpoint — is answered as it came.
      if (response.statusCode == 503 &&
          code == 'region_not_pinned' &&
          path == '/functions/v1/$label' &&
          regionRetrySafeEndpoints.contains(label) &&
          regionRetries < regionRetryLimit) {
        log.warn('api.region_retry', {
          'endpoint': label,
          'correlation_id': correlationId,
        });
        await _pause(Duration(milliseconds: 300 * (regionRetries + 1)));
        return _send(
          method,
          path,
          body: body,
          authenticated: authenticated,
          bearer: bearer,
          label: label,
          retried: retried,
          regionRetries: regionRetries + 1,
        );
      }

      return _fail(
        _kindFor(response.statusCode),
        code,
        correlationId: correlationId,
      );
    } on TimeoutException {
      return _fail(
        FailureKind.offline,
        'timeout',
        correlationId: correlationId,
      );
    } catch (_) {
      // The exception is not logged and not inspected. A socket error's message
      // can carry the host and the path, and rule 50's CI check forbids logging
      // a raw error for exactly that reason.
      return _fail(
        FailureKind.offline,
        'unreachable',
        correlationId: correlationId,
      );
    }
  }

  /// Sends bytes to a URL this server signed.
  ///
  /// **Not an API call.** It carries no session, because the signature in the
  /// URL is the whole authorization and attaching a bearer token would send a
  /// credential to a storage endpoint that has no business with it. The URL is
  /// never logged — it is a bearer credential for writing a person's photo
  /// (rule 50) — so only the status is.
  Future<bool> putBytes(
    String signedUrl,
    List<int> bytes, {
    required String contentType,
  }) async {
    try {
      final response = await _http
          .put(
            Uri.parse(signedUrl),
            headers: {'content-type': contentType},
            body: bytes,
          )
          .timeout(const Duration(seconds: 60));
      log.info('media.upload', {'status': response.statusCode});
      return response.statusCode >= 200 && response.statusCode < 300;
    } catch (_) {
      log.warn('media.upload_unreachable');
      return false;
    }
  }

  Result<Map<String, dynamic>> _fail(
    FailureKind kind,
    String code, {
    String? correlationId,
  }) {
    if (correlationId != null) {
      log.warn('api.failed', {
        'error_code': code,
        'correlation_id': correlationId,
      });
    }
    if (code == 'account_restricted') restrictedRefusals.value++;
    if (code == 'jurisdiction_unavailable') {
      jurisdictionUnavailableRefusals.value++;
    }
    return Result.failure(DomainFailure(kind: kind, code: code));
  }

  static FailureKind _kindFor(int status) => switch (status) {
    401 => FailureKind.unauthenticated,
    // 403 is a refusal the server chose to make. It is `rejected`, not an error:
    // an ineligible account being refused is the system working.
    403 || 400 || 404 || 409 || 422 => FailureKind.rejected,
    _ => FailureKind.unavailable,
  };

  /// The server's own opaque code where it sent one, and a generic code where it
  /// did not. Server **prose** is never carried through — `error_description`
  /// and `msg` are read only to be discarded, because they are unlocalised
  /// (rule 9) and can be specific enough to defeat disclosure parity.
  static String _codeFor(http.Response response) {
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) {
        final code = decoded['error'] ?? decoded['error_code'];
        if (code is String && code.isNotEmpty && code.length <= 64) {
          return code;
        }
      }
    } catch (_) {
      // A non-JSON error body tells us nothing we may use.
    }
    return 'http_${response.statusCode}';
  }

  void close() => _http.close();
}
