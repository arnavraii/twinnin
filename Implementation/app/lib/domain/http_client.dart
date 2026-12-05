/// The DEV wiring — the real path, replacing the fixtures.
///
/// The shape of every method here is the same, and it is the point: **validate
/// nothing, decide nothing, forward, parse.** There is no method below that
/// computes eligibility, a pair ceiling, a match, a distance or a jurisdiction.
/// Where the fixture client had to imitate the server's ordered logic so the
/// outcomes were reachable in review, this one simply asks (rule 6, FDD E1).
///
/// Two constraints worth stating because they are invisible in the code:
///
/// * **No table is named anywhere in this file.** Every call is to a function
///   endpoint. The client holds the publishable key, so even a deliberate
///   attempt to write `app.matches` from here would be refused by RLS — but
///   RLS is defence in depth and never the sole control (rule 42), and the
///   absence of a write path is the actual control.
/// * **Account verification goes through the platform's auth service**, not
///   through a function we wrote. The one-time code is verified by the issuer;
///   the client never sees whether a contact exists, and nothing here could tell
///   it. The five-concept status is then read back from the server, because
///   concept 2 being satisfied does not establish concept 1 (rule 64).
library;

import 'secret_spark.dart';
import 'account.dart';
import '../config/environment.dart';
import 'api_transport.dart';
import 'call_media.dart';
import 'calls.dart';
import 'livekit_media.dart';
import 'chat.dart';
import 'client.dart';
import 'connections.dart';
import 'discovery.dart';
import 'dates.dart';
import 'date_safety.dart';
import 'safety_resources.dart';
import 'support.dart';
import 'restriction.dart';
import 'dates_http.dart';
import 'fcm_push.dart';
import 'notifications.dart';
import 'push.dart';
import 'oauth_channel.dart';
import 'eligibility.dart';
import 'result.dart';
import 'session_store.dart';

/// Concepts 1 and 2, over the wire.
/// Builds the session from what the auth service actually returned.
///
/// The refresh grant and the expiry are taken from the SAME response that
/// issued the access token, never inferred: a session the client has guessed
/// the lifetime of is one that signs somebody out in the middle of a game.
AuthSession _sessionFrom(
  Map<String, dynamic> body,
  String accessToken,
  String userId,
) {
  final refresh = body['refresh_token'];
  final expiresAt = body['expires_at'];
  final expiresIn = body['expires_in'];
  return AuthSession(
    accessToken: accessToken,
    userId: userId,
    refreshToken: refresh is String && refresh.isNotEmpty ? refresh : null,
    expiresAt: switch ((expiresAt, expiresIn)) {
      (final int at, _) => DateTime.fromMillisecondsSinceEpoch(
        at * 1000,
        isUtc: true,
      ),
      (_, final int seconds) => DateTime.now().toUtc().add(
        Duration(seconds: seconds),
      ),
      _ => null,
    },
  );
}

class HttpDomainClient implements DomainClient {
  HttpDomainClient(this._api, {OAuthChannel oauth = const OAuthChannel()})
    : _oauth = oauth;

  final ApiTransport _api;
  final OAuthChannel _oauth;

  /// The private scheme the platform side is registered to receive, and the
  /// value allow-listed on the auth service. All three have to agree.
  static const _redirectTo = 'ca.twinnin.twinnin://auth-callback';

  /// The jurisdiction this build declares at account creation.
  ///
  /// **This stands in for an onboarding step that does not exist yet.** D-UX-02
  /// puts jurisdiction resolution before account creation, and the server side
  /// of that is built and enforced (CR-035): the code is resolved against the
  /// registry, checked for open registration, signed, and verified again at
  /// provisioning. What is missing is the *screen* — the device reports a
  /// country, never a province or state, and `app.users.jurisdiction_code` is
  /// subdivision-level. Asking the user is onboarding design, which CR-035
  /// explicitly does not authorize.
  ///
  /// So it is a declaration, overridable per build, and it is **never trusted**:
  /// the server refuses an unknown code and a closed jurisdiction regardless of
  /// what arrives here.
  static const _declaredJurisdiction = String.fromEnvironment(
    'TWINNIN_DECLARED_JURISDICTION',
    defaultValue: 'CA-ON',
  );

  /// Where the person said they are, from the jurisdiction screen.
  ///
  /// **The screen now exists**, so this is the real answer and the build-time
  /// default above is only the fallback for a review build that skips
  /// onboarding. CR-035 recorded that default as standing in for a screen that
  /// had not been designed; it no longer is.
  ///
  /// It is still **never trusted**: the server resolves the code, refuses an
  /// unknown or closed one, and signs the result. A client cannot assert its
  /// own jurisdiction any more than it could before.
  String? _chosenJurisdiction;

  @override
  void declareJurisdiction(String code) => _chosenJurisdiction = code;

  String get _jurisdiction => _chosenJurisdiction ?? _declaredJurisdiction;

  ApiTransport get transport => _api;

  @override
  Future<Result<EligibilityStatus>> eligibilityStatus() async {
    final result = await _api.callFunction('age-eligibility-status');
    return switch (result) {
      Ok<Map<String, dynamic>>(:final value) => Result.ok(
        EligibilityStatus.fromJson(value),
      ),
      Failure<Map<String, dynamic>>(:final failure) => Result.failure(failure),
    };
  }

  @override
  Future<Result<EligibilityStatus>> submitAgeEligibility({
    required DateTime declaredDateOfBirth,
    required PlatformAgeSignal signal,
  }) async {
    final result = await _api.callFunction(
      'age-eligibility-submit',
      body: {
        'declared_dob': _isoDate(declaredDateOfBirth),
        // The signal is reported as observed. There is no `trusted` field to
        // send: trust is derived server-side and never accepted from a client
        // (rule 66), so the client could not assert it even dishonestly.
        'platform_signal': {
          'source': signal.source.wire,
          'availability': signal.availability.wire,
          if (signal.band != null) 'band': signal.band,
        },
      },
    );

    return switch (result) {
      // The submit endpoint returns the resulting state rather than the full
      // five concepts, so the status is read back. Deriving the other four from
      // this response would be the client deciding (rule 64).
      Ok<Map<String, dynamic>>() => eligibilityStatus(),
      Failure<Map<String, dynamic>>(:final failure) => Result.failure(failure),
    };
  }

  @override
  Future<Result<void>> requestAccountVerificationCode({
    required String contact,
  }) async {
    final isEmail = contact.contains('@');
    final result = await _api.callAuth(
      'otp',
      body: {
        if (isEmail) 'email': contact else 'phone': contact,
        // DEV holds synthetic accounts only (rule 59); the account is created on
        // first verification rather than by a separate signup call.
        'create_user': true,
      },
    );

    return switch (result) {
      Ok<Map<String, dynamic>>() => const Result.ok(null),
      // Shape-constant on purpose. A request for a contact that already exists
      // and one for a contact that does not must be indistinguishable from
      // here, or the endpoint becomes a way to test whether someone has an
      // account on a dating app.
      Failure<Map<String, dynamic>>(:final failure) => Result.failure(failure),
    };
  }

  @override
  Future<Result<EligibilityStatus>> confirmAccountVerificationCode({
    required String contact,
    required String code,
  }) async {
    final isEmail = contact.contains('@');
    final result = await _api.callAuth(
      'verify',
      body: {
        'type': isEmail ? 'email' : 'sms',
        if (isEmail) 'email': contact else 'phone': contact,
        'token': code,
      },
    );

    switch (result) {
      case Failure<Map<String, dynamic>>(:final failure):
        return Result.failure(failure);
      case Ok<Map<String, dynamic>>(:final value):
        final token = value['access_token'];
        final user = value['user'];
        final userId = user is Map<String, dynamic> ? user['id'] : null;
        if (token is! String || userId is! String) {
          return const Result.failure(
            DomainFailure(
              kind: FailureKind.unavailable,
              code: 'malformed_session',
            ),
          );
        }
        _api.adopt(_sessionFrom(value, token, userId));

        // CR-035. A verified contact establishes an AUTH identity; the domain
        // identity is a separate thing and nothing used to create it, so every
        // account made this way could reach no endpoint at all. Provisioning
        // happens here, before anything asks the domain a question.
        final provisioned = await _provision();
        if (provisioned != null) return provisioned;

        // Concept 2 is now satisfied. Concept 1 is **not** implied by it
        // (rule 64), so it is read, not assumed.
        return eligibilityStatus();
    }
  }

  @override
  Future<bool> providerSignInAvailable() => _oauth.isSupported;

  @override
  Future<Result<EligibilityStatus>> signInWithGoogle() => _signInWith('google');

  @override
  Future<Result<EligibilityStatus>> signInWithApple() => _signInWith('apple');

  /// One provider hand-off for every provider: the browser flow, the callback, the token read back and the status
  /// re-read from the server. The provider name is a fixed literal at each call site, never input.
  Future<Result<EligibilityStatus>> _signInWith(String provider) async {
    final String? callback;
    try {
      callback = await _oauth.authorize(
        _api.providerAuthorizeUri(provider, redirectTo: _redirectTo).toString(),
      );
    } on OAuthUnsupported {
      return const Result.failure(
        DomainFailure(
          kind: FailureKind.unavailable,
          code: 'provider_unsupported',
        ),
      );
    }

    // The user closed the browser. Not an error, and not reported as one.
    if (callback == null) {
      return const Result.failure(
        DomainFailure(kind: FailureKind.rejected, code: 'provider_cancelled'),
      );
    }

    final grant = _grantFrom(callback);
    final token = grant?['access_token'] as String?;
    if (token == null) {
      // A refusal at Google, a denied scope and a cancelled consent all land
      // here as one code. The callback's own error text is **not** read: it is
      // unlocalised server prose (rule 9) and specific enough to tell the
      // client things disclosure parity says it may not learn.
      return const Result.failure(
        DomainFailure(kind: FailureKind.rejected, code: 'provider_denied'),
      );
    }

    final user = await _api.authUser(token);
    switch (user) {
      case Failure<Map<String, dynamic>>(:final failure):
        return Result.failure(failure);
      case Ok<Map<String, dynamic>>(:final value):
        final userId = value['id'];
        if (userId is! String || userId.isEmpty) {
          return const Result.failure(
            DomainFailure(
              kind: FailureKind.unavailable,
              code: 'malformed_session',
            ),
          );
        }
        // THE GRANT COMES FROM THE CALLBACK, not from /auth/v1/user. That endpoint answers WHO the token belongs to
        // (the user object) and carries no refresh token and no expiry. Building the session from it made every
        // provider session unrefreshable: an hour after sign-in each call was a 401 that was never renewed and never
        // signed out (owner's emulator, 2026-12-05), and the session was not kept across a restart.
        _api.adopt(_sessionFrom(grant!, token, userId));

        // CR-035, exactly as for the code path. The defect was never specific
        // to a sign-in method, so neither is the repair.
        final provisioned = await _provision();
        if (provisioned != null) return provisioned;

        // Concept 2 is satisfied. Concept 1 is read, never inferred from the
        // fact that Google vouched for an email address (rule 64).
        return eligibilityStatus();
    }
  }

  /// Creates the domain identity for the session just adopted (CR-035).
  ///
  /// Returns `null` on success, so the caller carries on to read the status
  /// from the server. Returns a failure where provisioning could not happen,
  /// because continuing would mean asking the domain a question it is about to
  /// refuse — and reporting that refusal as if the sign-in itself had failed.
  ///
  /// It is **idempotent on the server**, so a returning user calls it too and
  /// gets their existing account back. Calling it only for "new" users would
  /// mean the client deciding who is new, which it cannot know (rule 6).
  Future<Result<EligibilityStatus>?> _provision() async {
    final resolved = await _api.callFunction(
      'jurisdiction-resolve',
      body: {'jurisdiction_code': _jurisdiction},
      authenticated: false,
    );

    switch (resolved) {
      case Failure<Map<String, dynamic>>(:final failure):
        return Result.failure(failure);
      case Ok<Map<String, dynamic>>(:final value):
        // Registration closed here, or a jurisdiction we do not serve. One
        // refusal for both, because the endpoint deliberately cannot tell them
        // apart either.
        if (value['registration_available'] != true) {
          return const Result.failure(
            DomainFailure(
              kind: FailureKind.rejected,
              code: 'registration_unavailable',
            ),
          );
        }

        final provision = await _api.callFunction(
          'account-provision',
          body: {
            'resolution': value['resolution'],
            // The DEVICE's shipping locale, not a constant: the server's copy decides prompt parity
            // (rule 10) and notification copy, and a French device recorded as en-CA got English.
            'locale': deviceLocaleTag(),
          },
        );
        switch (provision) {
          case Ok<Map<String, dynamic>>():
            return null;
          case Failure<Map<String, dynamic>>(:final failure):
            return Result.failure(failure);
        }
    }
  }

  /// The token arrives in the URI **fragment**, not the query.
  ///
  /// That is why this is parsed by hand: a redirect puts a credential after the
  /// `#` precisely so it is never transmitted to a server, and
  /// `Uri.queryParameters` would look in the wrong half and find nothing.
  ///
  /// The same fragment carries the refresh grant and the expiry (`refresh_token`, `expires_at`, `expires_in`), all as
  /// strings; the numbers are parsed here so [_sessionFrom] reads them exactly as it reads a JSON token response.
  /// Null when there is no access token — nothing else in the fragment is trusted without one.
  static Map<String, dynamic>? _grantFrom(String callback) {
    final fragment = Uri.parse(callback).fragment;
    if (fragment.isEmpty) return null;
    final f = Uri.splitQueryString(fragment);
    final token = f['access_token'];
    if (token == null || token.isEmpty) return null;
    final expiresAt = int.tryParse(f['expires_at'] ?? '');
    final expiresIn = int.tryParse(f['expires_in'] ?? '');
    return {
      'access_token': token,
      if ((f['refresh_token'] ?? '').isNotEmpty)
        'refresh_token': f['refresh_token'],
      'expires_at': ?expiresAt,
      'expires_in': ?expiresIn,
    };
  }

  static String _isoDate(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';
}

/// Discovery and matching, over the wire.
class HttpDiscoveryClient implements DiscoveryClient {
  HttpDiscoveryClient(this._api);

  final ApiTransport _api;

  @override
  Future<Result<List<Candidate>>> feed({int limit = 20}) async {
    final result = await _api.callFunction(
      'discovery-feed',
      body: {'limit': limit},
    );

    return switch (result) {
      Ok<Map<String, dynamic>>(:final value) => Result.ok(
        _list(value['candidates']).map(Candidate.fromJson).toList(),
      ),
      Failure<Map<String, dynamic>>(:final failure) => Result.failure(failure),
    };
  }

  @override
  Future<Result<DecisionOutcome>> decide({
    required String subjectId,
    required DiscoveryDecision decision,
  }) async {
    final result = await _api.callFunction(
      'discovery-decide',
      body: {'subject_id': subjectId, 'decision': decision.wire},
    );

    return switch (result) {
      // `matched: false` arrives here for a decline, for an ineligible subject,
      // for a subject in a closed jurisdiction and for a subject that does not
      // exist. The parser has no field that could tell them apart, which is how
      // disclosure parity survives the last step into the UI (TDD E2).
      Ok<Map<String, dynamic>>(:final value) => Result.ok(
        DecisionOutcome.fromJson(value),
      ),
      Failure<Map<String, dynamic>>(:final failure) => Result.failure(failure),
    };
  }

  @override
  Future<Result<List<MatchSummary>>> matches() async {
    final result = await _api.callFunction('matches-list');

    return switch (result) {
      Ok<Map<String, dynamic>>(:final value) => Result.ok(
        _list(value['matches']).map(MatchSummary.fromJson).toList(),
      ),
      Failure<Map<String, dynamic>>(:final failure) => Result.failure(failure),
    };
  }

  @override
  Future<Result<DiscoveryPreferences>> updatePreferences(
    DiscoveryPreferences preferences,
  ) async {
    final result = await _api.callFunction(
      'preferences-update',
      body: {
        'age_min': preferences.ageMin,
        'age_max': preferences.ageMax,
        'max_distance_km': preferences.maxDistanceKm,
        'hide_distance': preferences.hideDistance,
      },
    );

    return switch (result) {
      // The endpoint returns which fields it accepted, not the resulting
      // preferences. The submitted value is echoed back only because the server
      // accepted it — an age floor below 18 arrives as a `rejected` failure
      // carrying `age_min_below_floor`, never as a silently clamped success.
      Ok<Map<String, dynamic>>() => Result.ok(preferences),
      Failure<Map<String, dynamic>>(:final failure) => Result.failure(failure),
    };
  }

  static List<Map<String, dynamic>> _list(Object? raw) =>
      raw is List ? raw.whereType<Map<String, dynamic>>().toList() : const [];
}

/// Connections and the two safety controls, over the wire (M8-A).
///
/// The same shape as everything else in this file: forward, parse, decide
/// nothing. In particular, **nothing here checks an entitlement** before
/// blocking or reporting, and there is no parameter that could carry one — a
/// safety control behind a purchase is not a safety control.
class HttpConnectionsClient implements ConnectionsClient {
  HttpConnectionsClient(this._api);

  final ApiTransport _api;

  @override
  Future<Result<List<ConnectionSummary>>> connections() async {
    final result = await _api.callFunction('connections-list');

    return switch (result) {
      Ok<Map<String, dynamic>>(:final value) => Result.ok(
        HttpDiscoveryClient._list(value['connections'])
            .map(
              (j) => ConnectionSummary.fromJson(
                j,
                // R-1: the server's word; absent reads as false.
                callsAvailable: value['calls_available'] == true,
              ),
            )
            .toList(),
      ),
      Failure<Map<String, dynamic>>(:final failure) => Result.failure(failure),
    };
  }

  @override
  Future<Result<BlockOutcome>> block({required String userId}) async {
    final result = await _api.callFunction(
      'safety-block',
      body: {'user_id': userId},
    );

    return switch (result) {
      Ok<Map<String, dynamic>>(:final value) => Result.ok(
        BlockOutcome.fromJson(value),
      ),
      Failure<Map<String, dynamic>>(:final failure) => Result.failure(failure),
    };
  }

  @override
  Future<Result<void>> unmatch({required String userId}) async =>
      switch (await _api.callFunction(
        'connections-unmatch',
        body: {'user_id': userId},
      )) {
        Ok<Map<String, dynamic>>() => const Result.ok(null),
        Failure<Map<String, dynamic>>(:final failure) => Result.failure(
          failure,
        ),
      };

  @override
  Future<Result<void>> report({
    required String userId,
    required ReportReason reason,
    String? narrative,
    String? conversationId,
    String? sessionId,
    bool alsoBlock = false,
  }) async {
    // An empty narrative is sent as ABSENT rather than as an empty string: a
    // blank line in a safety queue reads as a report somebody abandoned.
    final written = narrative?.trim() ?? '';

    final result = await _api.callFunction(
      'safety-report',
      body: <String, Object?>{
        'user_id': userId,
        // The stable key, never the rendered label.
        'reason': reason.key,
        if (written.isNotEmpty) 'narrative': written,
        'conversation_id': ?conversationId,
        'session_id': ?sessionId,
        'also_block': alsoBlock,
      },
    );

    return switch (result) {
      Ok<Map<String, dynamic>>() => const Result.ok(null),
      Failure<Map<String, dynamic>>(:final failure) => Result.failure(failure),
    };
  }
}

/// Persistent chat, over the wire (M8-B).
///
/// Forward, parse, decide nothing — and in particular **do not decide whether a
/// message may be sent.** That is `can_send` on the header, which is the
/// server's answer, and the refusal key is passed through unwidened: the server
/// has already collapsed everything that would disclose the counterparty's
/// state into one word (rule 6, TDD E2).
///
/// **The client token is a parameter, never minted here.** Generating one inside
/// this method would make every retry a new message, which is the exact failure
/// the token exists to prevent.
class HttpChatClient implements ChatClient {
  HttpChatClient(this._api);

  final ApiTransport _api;

  @override
  Future<Result<ConversationHeader>> header({
    required String conversationId,
  }) async {
    final result = await _api.callFunction(
      'chat-header',
      body: {'conversation_id': conversationId},
    );

    return switch (result) {
      Ok<Map<String, dynamic>>(:final value) => Result.ok(
        ConversationHeader.fromJson(value),
      ),
      Failure<Map<String, dynamic>>(:final failure) => Result.failure(failure),
    };
  }

  @override
  Future<Result<MessagePage>> messages({
    required String conversationId,
    int? beforeSeq,
    int? afterSeq,
    int? limit,
  }) async {
    // Both cursors at once is refused by the server rather than guessed at, and
    // it is an assertion here because it is a programming error, not a state a
    // user can reach.
    assert(
      beforeSeq == null || afterSeq == null,
      'one cursor at a time: before_seq pages backward, after_seq resumes',
    );

    final result = await _api.callFunction(
      'chat-messages',
      body: <String, Object?>{
        'conversation_id': conversationId,
        'before_seq': ?beforeSeq,
        'after_seq': ?afterSeq,
        'limit': ?limit,
      },
    );

    return switch (result) {
      Ok<Map<String, dynamic>>(:final value) => Result.ok(
        MessagePage.fromJson(
          value,
          HttpDiscoveryClient._list(value['messages']),
        ),
      ),
      Failure<Map<String, dynamic>>(:final failure) => Result.failure(failure),
    };
  }

  @override
  Future<Result<SendOutcome>> send({
    required String conversationId,
    required String body,
    required String clientToken,
  }) async {
    final result = await _api.callFunction(
      'chat-send',
      body: {
        'conversation_id': conversationId,
        // Sent as written. Not trimmed here: the server trims, and trimming in
        // two places means two definitions of an empty message.
        'body': body,
        'client_token': clientToken,
      },
    );

    return switch (result) {
      Ok<Map<String, dynamic>>(:final value) => Result.ok(
        SendOutcome.fromJson(value),
      ),
      Failure<Map<String, dynamic>>(:final failure) => Result.failure(failure),
    };
  }

  @override
  Future<Result<List<ArchivedConversation>>> archive() async {
    final result = await _api.callFunction('conversations-archive');
    return switch (result) {
      Ok<Map<String, dynamic>>(:final value) => Result.ok(
        HttpDiscoveryClient._list(
          value['conversations'],
        ).map(ArchivedConversation.fromJson).toList(),
      ),
      Failure<Map<String, dynamic>>(:final failure) => Result.failure(failure),
    };
  }
}

/// Notifications, over the wire (M8-C).
///
/// Forward, parse, decide nothing. **No device token is logged here or
/// anywhere downstream**: a push token addresses one person's device, and rule
/// 50 denies the `token` family by name precisely so that this cannot become a
/// debugging convenience.
class HttpNotificationsClient implements NotificationsClient {
  HttpNotificationsClient(this._api);

  final ApiTransport _api;

  @override
  Future<Result<void>> registerDevice({
    required String token,
    required String platform,
  }) async {
    final result = await _api.callFunction(
      'notifications-register',
      body: {'token': token, 'platform': platform},
    );
    return switch (result) {
      Ok<Map<String, dynamic>>() => const Result.ok(null),
      Failure<Map<String, dynamic>>(:final failure) => Result.failure(failure),
    };
  }

  @override
  Future<Result<int>> revokeDevice({String? token}) async {
    final result = await _api.callFunction(
      'notifications-register',
      // A null token revokes EVERY device this account has, which is what a
      // sign-out means on a phone somebody may not be holding any more.
      body: <String, Object?>{'revoke': true, 'token': ?token},
    );
    return switch (result) {
      Ok<Map<String, dynamic>>(:final value) => Result.ok(
        (value['revoked'] as num?)?.toInt() ?? 0,
      ),
      Failure<Map<String, dynamic>>(:final failure) => Result.failure(failure),
    };
  }

  @override
  Future<Result<NotificationPreferences>> preferences() async {
    final result = await _api.callFunction('notifications-preferences');
    return _parse(result);
  }

  @override
  Future<Result<NotificationPreferences>> updatePreferences({
    String? timezone,
    String? quietStart,
    String? quietEnd,
    bool? pushEnabled,
    bool clearQuietHours = false,
  }) async {
    final result = await _api.callFunction(
      'notifications-preferences',
      body: <String, Object?>{
        // Omitted rather than sent as null, so the server's "leave it alone"
        // and the client's "do not change this" are the same thing.
        'timezone': ?timezone,
        'quiet_start': ?quietStart,
        'quiet_end': ?quietEnd,
        'push_enabled': ?pushEnabled,
        if (clearQuietHours) 'clear_quiet_hours': true,
      },
    );
    return _parse(result);
  }

  static Result<NotificationPreferences> _parse(
    Result<Map<String, dynamic>> result,
  ) => switch (result) {
    Ok<Map<String, dynamic>>(:final value) => Result.ok(
      NotificationPreferences.fromJson(value),
    ),
    Failure<Map<String, dynamic>>(:final failure) => Result.failure(failure),
  };
}

/// The transport and both clients for a configuration, built once.
///
/// One transport, because the session established by account verification has to
/// be the session discovery uses. Two transports would be two sessions, and the
/// second would be silently unauthenticated.
/// The calling endpoints (M8-D).
///
/// Six calls, one per server-side transition, and deliberately no "join": the
/// join is what the media layer does with the grant one of these returns.
/// Separating them is what keeps the provider out of the decision — this client
/// never speaks to the provider, and the media layer never speaks to the domain.
class HttpCallsClient implements CallsClient {
  HttpCallsClient(this._api);

  final ApiTransport _api;

  @override
  Future<Result<CallHandle>> start({
    required String connectionId,
    required CallMedium medium,
  }) async {
    final result = await _api.callFunction(
      'calls-start',
      body: {'connection_id': connectionId, 'medium': medium.wire},
    );
    return switch (result) {
      Ok<Map<String, dynamic>>(:final value) => Result.ok(
        CallHandle.fromJson(value),
      ),
      Failure<Map<String, dynamic>>(:final failure) => Result.failure(failure),
    };
  }

  @override
  Future<Result<IncomingCall?>> incoming() async {
    final result = await _api.callFunction('calls-incoming', body: const {});
    return switch (result) {
      // AN EXPLICIT NULL, not a 404. "Nobody is calling" is the normal answer
      // several times a minute, and a client that treated it as an error would
      // log one every three seconds.
      Ok<Map<String, dynamic>>(:final value) => Result.ok(
        value['call'] == null
            ? null
            : IncomingCall.fromJson(value['call'] as Map<String, dynamic>),
      ),
      Failure<Map<String, dynamic>>(:final failure) => Result.failure(failure),
    };
  }

  @override
  Future<Result<CallHandle>> accept({required String callId}) async {
    final result = await _api.callFunction(
      'calls-accept',
      body: {'call_id': callId},
    );
    return switch (result) {
      Ok<Map<String, dynamic>>(:final value) => Result.ok(
        CallHandle.fromJson(value),
      ),
      Failure<Map<String, dynamic>>(:final failure) => Result.failure(failure),
    };
  }

  @override
  Future<Result<CallStatus>> end({
    required String callId,
    bool decline = false,
  }) async {
    final result = await _api.callFunction(
      'calls-end',
      // Intent, not the recorded reason: the server derives the outcome from
      // the state and the actor.
      body: {'call_id': callId, 'decline': decline},
    );
    return switch (result) {
      Ok<Map<String, dynamic>>(:final value) => Result.ok(
        CallStatus.fromJson(value),
      ),
      Failure<Map<String, dynamic>>(:final failure) => Result.failure(failure),
    };
  }

  @override
  Future<Result<CallStatus>> status({required String callId}) async {
    final result = await _api.callFunction(
      'calls-status',
      body: {'call_id': callId},
    );
    return switch (result) {
      Ok<Map<String, dynamic>>(:final value) => Result.ok(
        CallStatus.fromJson(value),
      ),
      Failure<Map<String, dynamic>>(:final failure) => Result.failure(failure),
    };
  }

  @override
  Future<Result<JoinGrant>> token({required String callId}) async {
    final result = await _api.callFunction(
      'calls-token',
      body: {'call_id': callId},
    );
    return switch (result) {
      Ok<Map<String, dynamic>>(:final value) => Result.ok(
        JoinGrant.fromJson(
          (value['join'] as Map<String, dynamic>?) ?? const <String, dynamic>{},
        ),
      ),
      Failure<Map<String, dynamic>>(:final failure) => Result.failure(failure),
    };
  }
}

class ApiClients {
  ApiClients._(
    this.transport,
    this.domain,
    this.discovery,
    this.connections,
    this.chat,
    this.notifications,
    this.calls,
    this.callMediaFactory,
    this.pushTokensFactory,
    this.dates,
    this.dateSafety,
    this.safetyResources,
    this.support,
    this.restriction,
    this.account,
  );

  factory ApiClients.forConfig(AppConfig config) {
    // THE SESSION OUTLIVES THE PROCESS. One transport, one store: a second
    // store would be a second opinion about who is signed in.
    final transport = ApiTransport(config: config, store: SecureSessionStore());
    return ApiClients._(
      transport,
      HttpDomainClient(transport),
      HttpDiscoveryClient(transport),
      HttpConnectionsClient(transport),
      HttpChatClient(transport),
      HttpNotificationsClient(transport),
      HttpCallsClient(transport),
      // THE PROVIDER IS CONSTRUCTED HERE AND NOWHERE ELSE, through a factory,
      // so the one file that imports the SDK is reached from exactly one line
      // and a test can substitute a fake without touching the app wiring.
      LiveKitCallMedia.new,
      // M8-C. The same arrangement for the same reason: one line reaches the
      // one file that imports Firebase, and a test substitutes a fake without
      // touching app wiring.
      FirebasePushTokens.create,
      HttpDatesClient(transport),
      HttpDateSafetyClient(transport),
      HttpSafetyResourcesClient(transport),
      HttpSupportClient(transport),
      HttpRestrictionClient(transport),
      HttpAccountClient(transport),
    );
  }

  final ApiTransport transport;
  final DomainClient domain;
  final DiscoveryClient discovery;
  final ConnectionsClient connections;
  final ChatClient chat;
  final NotificationsClient notifications;
  final CallsClient calls;

  /// Builds a media session per call. A factory rather than an instance: a
  /// media session owns a room, a microphone and a camera, and reusing one
  /// across calls is how a previous call's track ends up in the next one.
  final CallMediaFactory callMediaFactory;

  /// Builds the push transport on first use. Async because initializing the
  /// SDK is, and lazy because a build that never enables push should never
  /// initialize it.
  final PushTokensFactory pushTokensFactory;

  /// M9-A. Date planning.
  final DatesClient dates;

  /// M9-C: the check-in and post-date feedback, on the same transport.
  final DateSafetyClient dateSafety;

  /// M9-D: per-jurisdiction safety resources (M0 C10).
  final SafetyResourcesClient safetyResources;

  /// M10-D: Help & support (AC-13).
  final SupportClient support;

  /// M11-A: the person's own restriction notice and appeal (CR-047, SF-09).
  final RestrictionClient restriction;

  /// Functional completion (2026-11-25): the You tab's account surfaces and sign-out.
  final AccountClient account;

  /// Secret Spark (0127): the one optional private photo, on the same transport.
  SecretSparkClient get secretSpark => SecretSparkClient(transport);
}
