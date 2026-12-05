/// Analytics and operational logging interfaces.
///
/// **The logging rule applies to the client too** (rule 50). Operational logs
/// must never contain private messages, game answers, prompt responses,
/// dating-preference payloads, location values, biometric or ID information,
/// access tokens, private date addresses, report narratives or credential-bearing
/// media URLs. Opaque ids and correlation ids only.
///
/// That rule is load-bearing rather than hygiene: **platform logs are stored
/// outside Canada**, so a logged answer is also an international transfer of
/// intimate personal data.
///
/// The server enforces it with a deny-by-default filter in
/// `functions/_shared/log.ts`. This is the client's half: the same posture,
/// asserted at the boundary, throwing in debug and dropping in release — the same
/// behaviour the server chose, for the same reason.
library;

import 'package:flutter/foundation.dart';

/// Field names that may never appear in a client log or analytics property.
/// Deny-by-default on names, mirroring `DENIED_KEY_PATTERNS` server-side.
const _deniedKeys = <String>{
  'message',
  'messages',
  'body',
  'text',
  'content',
  'answer',
  'answers',
  'response',
  'responses',
  'prompt',
  'preference',
  'preferences',
  'interests',
  'lat',
  'lng',
  'latitude',
  'longitude',
  'coordinate',
  'coordinates',
  'address',
  'dob',
  'date_of_birth',
  'birthdate',
  'age',
  'email',
  'phone',
  'name',
  'first_name',
  'last_name',
  'token',
  'access_token',
  'refresh_token',
  'apikey',
  'api_key',
  'password',
  'photo',
  'photo_url',
  'media_url',
  'signed_url',
  'biometric',
  'document',
  'liveness',
  'selfie',
  'report',
  'narrative',
  'reason_text',
  'band',
  'age_band',
  'age_signal',
  'signal',
};

/// One analytics event. Properties are opaque by construction.
@immutable
class AnalyticsEvent {
  AnalyticsEvent(this.name, {Map<String, Object?> properties = const {}})
    : properties = Map.unmodifiable(properties) {
    _assertNoPersonalData(name, this.properties);
  }

  final String name;
  final Map<String, Object?> properties;
}

void _assertNoPersonalData(String name, Map<String, Object?> properties) {
  for (final key in properties.keys) {
    final normalised = key.toLowerCase();
    final denied =
        _deniedKeys.contains(normalised) ||
        _deniedKeys.any((d) => normalised.endsWith('_$d'));
    if (!denied) continue;

    final complaint =
        'Analytics event "$name" carries the denied field "$key". '
        'Operational telemetry takes opaque ids and correlation ids only '
        '(CLAUDE.md rule 50). Platform logs are stored outside Canada, so this '
        'would also be an international transfer of personal data.';

    // Throw in debug so it is found while someone is looking; drop and annotate
    // in release so a logging mistake never takes a user's session with it.
    if (kDebugMode) throw StateError(complaint);
    properties[key] = '[dropped]';
  }
}

abstract interface class Analytics {
  /// M0 6.1 requires analytics segmented by jurisdiction and locale, which is
  /// M6 work on the tracker. The interface carries them so the segmentation is
  /// designed in rather than retrofitted; neither is personal data.
  void record(AnalyticsEvent event, {String? jurisdiction, String? locale});
}

/// The checkpoint implementation: validates, prints in debug, sends nothing.
///
/// No analytics provider is selected, and selecting one before the milestone
/// that requires it would add a subprocessor — which is a C17 register entry
/// **before** it is a dependency (rule 13), not after.
class ConsoleAnalytics implements Analytics {
  const ConsoleAnalytics();

  @override
  void record(AnalyticsEvent event, {String? jurisdiction, String? locale}) {
    if (!kDebugMode) return;
    debugPrint(
      'analytics ${event.name} '
      '${{...event.properties, 'jurisdiction': jurisdiction, 'locale': locale}}',
    );
  }
}

/// Operational logging, as distinct from analytics.
///
/// The two are different obligations and are kept apart deliberately. Analytics
/// is product measurement, segmented by jurisdiction and locale (M0 6.1).
/// Operational logging is for tracing a request when someone asks what happened,
/// and it is the half that reaches a platform log store **outside Canada** —
/// which is why it goes through the same deny-by-default field check.
///
/// Rule 44 is the other half of the distinction, and it is the load-bearing one:
/// **operational logs are never the audit ledger.** Nothing here is evidence of
/// anything. An audited event is a durable database row written in the same
/// transaction as the change it records, server-side, and no amount of client
/// logging substitutes for one.
class OperationalLog {
  const OperationalLog();

  void info(String event, [Map<String, Object?> fields = const {}]) =>
      _emit('info', event, fields);

  void warn(String event, [Map<String, Object?> fields = const {}]) =>
      _emit('warn', event, fields);

  void _emit(String level, String event, Map<String, Object?> fields) {
    // Copied before checking, because the check rewrites denied values in
    // release and a caller's const map would otherwise be unmodifiable.
    final checked = Map<String, Object?>.of(fields);
    _assertNoPersonalData(event, checked);
    if (!kDebugMode) return;
    debugPrint('$level $event $checked');
  }
}

const log = OperationalLog();
