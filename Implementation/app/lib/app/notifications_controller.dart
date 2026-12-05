/// Notification state (M8-C).
///
/// It does two jobs that look similar and are not:
///
/// * **Reporting the device's timezone**, which happens on launch and on return
///   to the foreground, because that is when travel and a DST change become
///   true. It is a fact about the device, sent whether or not anybody has opened
///   a settings screen.
/// * **Carrying the person's quiet window**, which is a preference they set.
///
/// They are separate because a report must never overwrite a preference: a
/// launch that sent `timezone` and a null window would wipe a quiet window
/// somebody chose, which is why every field is optional on the way out and a
/// null means "leave it alone".
///
/// **Nothing here decides whether a notification is permitted.** Suppression is
/// the server's, re-checked at delivery time (rule 6).
library;

import 'package:flutter/foundation.dart';

import '../domain/notifications.dart';
import '../domain/result.dart';
import '../observability/analytics.dart';

class NotificationsController extends ChangeNotifier {
  NotificationsController({
    required NotificationsClient client,
    required Analytics analytics,
    DeviceTimezone timezone = const DeviceTimezone(),
    this.onPushPreference,
    this.onPushRestore,
  }) : _client = client,
       _analytics = analytics,
       _timezone = timezone;

  /// Called after the SERVER has accepted a change to the push preference.
  ///
  /// AFTER, NOT BEFORE: the platform permission dialog appears because the
  /// person turned push on and the server agreed, so it arrives attached to a
  /// decision they just made rather than to a splash screen. And if the server
  /// refuses the preference, no dialog appears at all — asking for permission
  /// to do something that was just refused is how an app teaches people to say
  /// no.
  final Future<void> Function(bool enabled)? onPushPreference;

  /// M11-F. Launch-time re-registration for an account with push on. MUST NOT prompt — the
  /// person has not acted; [onPushPreference] is for the toggle they do act on.
  final Future<void> Function()? onPushRestore;

  final NotificationsClient _client;
  final Analytics _analytics;
  final DeviceTimezone _timezone;

  Async<NotificationPreferences> _prefs = const Async.loading();
  bool _busy = false;

  Async<NotificationPreferences> get preferences => _prefs;
  bool get busy => _busy;

  Future<void> load() async {
    _prefs = const Async.loading();
    notifyListeners();
    final result = await _client.preferences();
    _apply(result);
    // A TOKEN ROTATES, AND A REGISTRATION GOES STALE. Re-registering on load
    // for an account that already has push on is what keeps a device reachable
    // after a reinstall or a platform-side token change — otherwise push works
    // for a week and then quietly stops, which is the hardest kind of defect to
    // notice.
    // M11-F: re-register WITHOUT asking. This used to call onPushPreference(true), which requested
    // the platform permission on every launch — a system dialog in the middle of onboarding.
    if (result is Ok<NotificationPreferences> && result.value.pushEnabled) {
      await onPushRestore?.call();
    }
  }

  /// Reports the device's zone if it differs from what the server holds.
  ///
  /// Called on launch and on foreground. **Only on a difference**, so a person
  /// who never travels costs one read rather than a write per launch — and so a
  /// log of writes is not a log of somebody's movements.
  ///
  /// A null from the platform is a real outcome and is NOT reported: the server
  /// treats an unknown zone as "deliver immediately" rather than holding a
  /// notification against a guess, and sending a guess would defeat that.
  Future<void> reportTimezone() async {
    final zone = await _timezone.current();
    if (zone == null) return;

    final known = switch (_prefs) {
      AsyncData<NotificationPreferences>(:final value) => value.timezone,
      _ => null,
    };
    if (known == zone) return;

    // Only the timezone. Every other field is omitted, so this cannot touch the
    // quiet window.
    _apply(await _client.updatePreferences(timezone: zone));
  }

  Future<Result<void>> setQuietHours({
    required String start,
    required String end,
  }) async {
    _busy = true;
    notifyListeners();
    final result = await _client.updatePreferences(
      quietStart: start,
      quietEnd: end,
    );
    _busy = false;
    _apply(result);
    if (result.isOk) {
      // THAT a window was set, never what it is. A sleep schedule is as personal
      // as any other routine (rule 50).
      _analytics.record(AnalyticsEvent('notifications.quiet_hours_set'));
    }
    return result.map((_) {});
  }

  Future<Result<void>> clearQuietHours() async {
    _busy = true;
    notifyListeners();
    final result = await _client.updatePreferences(clearQuietHours: true);
    _busy = false;
    _apply(result);
    return result.map((_) {});
  }

  Future<Result<void>> setPushEnabled(bool enabled) async {
    _busy = true;
    notifyListeners();
    final result = await _client.updatePreferences(pushEnabled: enabled);
    _busy = false;
    _apply(result);
    if (result is Ok<NotificationPreferences>) {
      await onPushPreference?.call(enabled);
    }
    return result.map((_) {});
  }

  /// Registers this device's push token.
  ///
  /// The token comes from the push provider, which is **not configured** — C17
  /// register entry X5 is open and a Firebase project is the product owner's to
  /// provision. Until then nothing calls this, and that is visible rather than
  /// pretended: no fake token is minted and no device is registered.
  Future<Result<void>> registerDevice({
    required String token,
    required String platform,
  }) => _client.registerDevice(token: token, platform: platform);

  /// Sign-out. Revokes EVERY device this account has.
  ///
  /// Every one, not just this handset: a person signing out of a phone they are
  /// handing on should not keep receiving notifications on it, and the client
  /// cannot know which tokens the account still carries.
  Future<Result<int>> revokeAllDevices() => _client.revokeDevice();

  void _apply(Result<NotificationPreferences> result) {
    _prefs = switch (result) {
      Ok<NotificationPreferences>(:final value) => Async.data(value),
      // A failed read is NOT "no preferences". Showing a cleared quiet window
      // after a network failure would invite someone to set it again and tell
      // them it had been lost.
      Failure<NotificationPreferences>(:final failure) => Async.error(failure),
    };
    notifyListeners();
  }
}
