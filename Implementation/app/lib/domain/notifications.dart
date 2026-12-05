/// Notifications (M8-C).
///
/// Three things this file is careful about:
///
/// * **The timezone is reported, not computed.** `DateTime.timeZoneName` gives
///   an abbreviation — "EST" — which is ambiguous across zones and useless to a
///   scheduler. The IANA name comes from the platform, and the server stores it
///   (TDD B8). Nothing here derives a zone from the user's jurisdiction: `CA-ON`
///   spans one, `CA` spans six.
/// * **A device token is credential-shaped.** It addresses one person's device.
///   It is sent to the one endpoint that consumes it and is never logged, never
///   cached in a field this app reads back, and never put in an error.
/// * **Nothing here decides whether a notification is permitted.** Suppression
///   is the server's, re-checked at delivery (rule 6). The client registers a
///   device and states a preference; it never predicts what will arrive.
library;

import 'package:flutter/services.dart';

import 'result.dart';

/// Where the device says it is, as an IANA zone name.
///
/// Android answers through a method channel. **iOS gets the same channel when
/// the build moves to macOS**; desktop and web are review conveniences (rule 72)
/// and are told so rather than silently reporting a wrong zone.
class DeviceTimezone {
  const DeviceTimezone({MethodChannel channel = _channel}) : _c = channel;

  static const _channel = MethodChannel('ca.twinnin/timezone');
  final MethodChannel _c;

  /// The IANA zone, or null where the platform has no answer.
  ///
  /// Null is a real outcome, not a failure to paper over: the server treats an
  /// unknown zone as "deliver immediately" rather than holding a notification
  /// against a guess, and a guess here would defeat that.
  Future<String?> current() async {
    try {
      final name = await _c.invokeMethod<String>('current');
      final value = (name ?? '').trim();
      return value.isEmpty ? null : value;
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }
}

/// A quiet window, in the user's own local wall-clock time.
///
/// Wall clock rather than an offset, so it follows the person through a DST
/// change and through travel without being rewritten: 22:00 means 22:00 in
/// March and in July.
class QuietHours {
  const QuietHours({required this.start, required this.end});

  /// `HH:MM`, 24-hour.
  final String start;
  final String end;

  /// True where the window crosses midnight — 22:00 to 07:00. Rendered
  /// differently, because "22:00 to 07:00" needs to read as overnight rather
  /// than as a mistake.
  bool get overnight => start.compareTo(end) > 0;
}

class NotificationPreferences {
  const NotificationPreferences({
    required this.pushEnabled,
    this.timezone,
    this.quietHours,
  });

  final bool pushEnabled;
  final String? timezone;
  final QuietHours? quietHours;

  factory NotificationPreferences.fromJson(Map<String, dynamic> json) {
    final start = json['quiet_start'] as String?;
    final end = json['quiet_end'] as String?;
    return NotificationPreferences(
      pushEnabled: json['push_enabled'] != false,
      timezone: json['timezone'] as String?,
      quietHours: (start != null && end != null)
          // Trimmed to HH:MM: the server stores a `time` and renders it with
          // seconds, which is not something to put in front of anybody.
          ? QuietHours(start: _hhmm(start), end: _hhmm(end))
          : null,
    );
  }

  static String _hhmm(String raw) =>
      raw.length >= 5 ? raw.substring(0, 5) : raw;
}

/// The notification half of the domain boundary.
abstract interface class NotificationsClient {
  /// Registers this device for push. The token comes from the push provider and
  /// is passed straight through — this client never mints or stores one.
  Future<Result<void>> registerDevice({
    required String token,
    required String platform,
  });

  /// Revokes this device, or every device when [token] is null — the sign-out
  /// case, which matters on a shared or handed-on phone.
  Future<Result<int>> revokeDevice({String? token});

  Future<Result<NotificationPreferences>> preferences();

  /// Any null LEAVES THE STORED VALUE ALONE. Reporting a timezone on launch must
  /// not wipe a quiet window somebody set; [clearQuietHours] removes it.
  Future<Result<NotificationPreferences>> updatePreferences({
    String? timezone,
    String? quietStart,
    String? quietEnd,
    bool? pushEnabled,
    bool clearQuietHours,
  });
}
