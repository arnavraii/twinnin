/// Functional completion (2026-11-25): the You tab's account surfaces.
///
/// | Surface | Endpoint |
/// |---|---|
/// | AC-07 Language, AC-10 Region status, AC-05 Comfort, AC-02 prefill | `account-settings` |
/// | SF-05 Blocked accounts and unblock | `safety-blocks` |
/// | CN-13 Unmatch | `connections-unmatch` |
/// | Sign out | GoTrue `logout`, then the stored session is cleared |
///
/// **Everything here is the person's OWN data.** The server answers from the caller's identity;
/// nothing in this file names another user except the blocked person the caller chose to block,
/// and the person being unmatched.
library;

import 'dart:ui' show Locale, PlatformDispatcher;

import 'api_transport.dart';
import 'result.dart';

/// The three shipping locales (rule 9), as the server names them.
const shippingLocales = <String>['en-CA', 'en-US', 'fr-CA'];

Locale localeFromTag(String tag) {
  final parts = tag.split('-');
  return Locale(parts.first, parts.length > 1 ? parts[1] : null);
}

String tagOf(Locale l) => '${l.languageCode}-${l.countryCode}';

/// The shipping locale the DEVICE asks for: an exact match first, then the language, then en-CA.
/// French from anywhere is fr-CA: it is the only French that ships.
String deviceLocaleTag([List<Locale>? preferred]) {
  final prefs = preferred ?? PlatformDispatcher.instance.locales;
  for (final l in prefs) {
    final tag = '${l.languageCode}-${l.countryCode ?? ''}';
    if (shippingLocales.contains(tag)) return tag;
  }
  for (final l in prefs) {
    if (l.languageCode == 'fr') return 'fr-CA';
    if (l.languageCode == 'en') return 'en-CA';
  }
  return 'en-CA';
}

/// The comfort ceiling, as the server names it. Spicy is not offered (FDD 5.9): it is outside the
/// mobile MVP and the database refuses it.
enum ComfortLevel {
  icebreaker,
  romantic,
  flirty,
  chemistry;

  static ComfortLevel fromKey(String? k) =>
      values.firstWhere((v) => v.name == k, orElse: () => icebreaker);
}

class OwnProfile {
  const OwnProfile({required this.displayName, this.bio, this.genderIdentity});

  final String displayName;
  final String? bio;
  final String? genderIdentity;
}

class AccountSettings {
  const AccountSettings({
    required this.locale,
    required this.comfort,
    required this.jurisdictionCode,
    required this.jurisdictionNameEn,
    required this.jurisdictionNameFr,
    required this.releaseState,
    this.profile,
  });

  factory AccountSettings.fromJson(Map<String, dynamic> j) {
    final jur =
        (j['jurisdiction'] as Map?)?.cast<String, dynamic>() ?? const {};
    final p = (j['profile'] as Map?)?.cast<String, dynamic>();
    return AccountSettings(
      locale: j['locale'] as String? ?? 'en-CA',
      comfort: ComfortLevel.fromKey(j['comfort'] as String?),
      jurisdictionCode: jur['code'] as String? ?? '',
      jurisdictionNameEn: jur['name_en'] as String? ?? '',
      jurisdictionNameFr: jur['name_fr'] as String? ?? '',
      releaseState: jur['release_state'] as String?,
      profile: p == null || p['display_name'] == null
          ? null
          : OwnProfile(
              displayName: p['display_name'] as String,
              bio: p['bio'] as String?,
              genderIdentity: p['gender_identity'] as String?,
            ),
    );
  }

  /// `en-CA`, `en-US` or `fr-CA`.
  final String locale;
  final ComfortLevel comfort;
  final String jurisdictionCode;
  final String jurisdictionNameEn;
  final String jurisdictionNameFr;

  /// The server's release-state key. Shown as a sentence, never as the raw key.
  final String? releaseState;
  final OwnProfile? profile;

  String jurisdictionName(String languageCode) =>
      languageCode == 'fr' ? jurisdictionNameFr : jurisdictionNameEn;
}

class BlockedAccount {
  const BlockedAccount({
    required this.userId,
    required this.displayName,
    required this.blockedAt,
  });

  final String userId;

  /// Null where the person no longer has a profile; the row is still listed so it can be lifted.
  final String? displayName;
  final DateTime blockedAt;
}

abstract class AccountClient {
  Future<Result<AccountSettings>> settings();
  Future<Result<AccountSettings>> setLocale(String locale);
  Future<Result<AccountSettings>> setComfort(ComfortLevel level);
  Future<Result<List<BlockedAccount>>> blocks();
  Future<Result<void>> unblock(String userId);
  Future<Result<void>> unmatch(String userId);

  /// Ends this device's session. The server revocation is best effort; the local session is
  /// cleared whatever it answers, so a failed network call can never leave the device signed in.
  Future<void> signOut();
}

class HttpAccountClient implements AccountClient {
  HttpAccountClient(this._api);

  final ApiTransport _api;

  Future<Result<AccountSettings>> _settings(Map<String, dynamic> body) async =>
      switch (await _api.callFunction('account-settings', body: body)) {
        Ok<Map<String, dynamic>>(:final value) => Result.ok(
          AccountSettings.fromJson(value),
        ),
        Failure<Map<String, dynamic>>(:final failure) => Result.failure(
          failure,
        ),
      };

  @override
  Future<Result<AccountSettings>> settings() => _settings(const {});

  @override
  Future<Result<AccountSettings>> setLocale(String locale) =>
      _settings({'locale': locale});

  @override
  Future<Result<AccountSettings>> setComfort(ComfortLevel level) =>
      _settings({'comfort': level.name});

  @override
  Future<Result<List<BlockedAccount>>> blocks() async => switch (await _api
      .callFunction('safety-blocks', body: const {'action': 'list'})) {
    Ok<Map<String, dynamic>>(:final value) => Result.ok([
      for (final r
          in (value['blocks'] as List? ?? const [])
              .cast<Map<String, dynamic>>())
        BlockedAccount(
          userId: r['user_id'] as String,
          displayName: r['display_name'] as String?,
          blockedAt: DateTime.parse(r['blocked_at'] as String).toLocal(),
        ),
    ]),
    Failure<Map<String, dynamic>>(:final failure) => Result.failure(failure),
  };

  @override
  Future<Result<void>> unblock(String userId) async => switch (await _api
      .callFunction(
        'safety-blocks',
        body: {'action': 'unblock', 'user_id': userId},
      )) {
    Ok<Map<String, dynamic>>() => const Result.ok(null),
    Failure<Map<String, dynamic>>(:final failure) => Result.failure(failure),
  };

  @override
  Future<Result<void>> unmatch(String userId) async => switch (await _api
      .callFunction('connections-unmatch', body: {'user_id': userId})) {
    Ok<Map<String, dynamic>>() => const Result.ok(null),
    Failure<Map<String, dynamic>>(:final failure) => Result.failure(failure),
  };

  @override
  Future<void> signOut() async {
    if (_api.isAuthenticated) {
      // Revokes the refresh grant server-side. Best effort: the answer is not waited on for
      // correctness, only for ordering, and a failure is not surfaced.
      await _api.callAuth('logout', authenticated: true);
    }
    _api.clear();
  }
}
