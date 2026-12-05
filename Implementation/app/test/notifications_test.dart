/// Notifications on the client (M8-C).
///
/// The three failures these guard against:
///
///   1. **A launch wipes a preference.** Reporting a timezone must never clear a
///      quiet window somebody set — which is why every field is optional on the
///      way out and a null means "leave it alone".
///   2. **A zone is guessed.** The platform answering "I do not know" is a real
///      outcome, and the server treats it as "deliver immediately" rather than
///      holding a notification against a guess. Sending a guess here would
///      defeat that.
///   3. **A failed read reads as "no preferences".** Showing a cleared window
///      after a network failure invites somebody to set it again and tells them
///      it was lost.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twinnin/app/notifications_controller.dart';
import 'package:twinnin/domain/notifications.dart';
import 'package:twinnin/domain/result.dart';
import 'package:twinnin/features/account/notification_settings_screen.dart';
import 'package:twinnin/l10n/app_localizations.dart';
import 'package:twinnin/observability/analytics.dart';

/// Records every call, so a test can assert what was NOT sent as easily as what
/// was — which is the point for the "leave it alone" cases.
class _FakeNotifications implements NotificationsClient {
  _FakeNotifications({NotificationPreferences? initial})
    : _prefs =
          initial ??
          const NotificationPreferences(pushEnabled: true, timezone: null);

  NotificationPreferences _prefs;
  DomainFailure? failure;

  final List<Map<String, Object?>> updates = [];
  final List<Map<String, Object?>> registrations = [];
  final List<String?> revocations = [];

  @override
  Future<Result<NotificationPreferences>> preferences() async {
    final f = failure;
    if (f != null) return Result.failure(f);
    return Result.ok(_prefs);
  }

  @override
  Future<Result<NotificationPreferences>> updatePreferences({
    String? timezone,
    String? quietStart,
    String? quietEnd,
    bool? pushEnabled,
    bool clearQuietHours = false,
  }) async {
    updates.add({
      'timezone': timezone,
      'quiet_start': quietStart,
      'quiet_end': quietEnd,
      'push_enabled': pushEnabled,
      'clear': clearQuietHours,
    });
    final f = failure;
    if (f != null) return Result.failure(f);

    // Mirrors the server: a null LEAVES THE STORED VALUE ALONE.
    _prefs = NotificationPreferences(
      pushEnabled: pushEnabled ?? _prefs.pushEnabled,
      timezone: timezone ?? _prefs.timezone,
      quietHours: clearQuietHours
          ? null
          : (quietStart != null && quietEnd != null)
          ? QuietHours(start: quietStart, end: quietEnd)
          : _prefs.quietHours,
    );
    return Result.ok(_prefs);
  }

  @override
  Future<Result<void>> registerDevice({
    required String token,
    required String platform,
  }) async {
    registrations.add({'token': token, 'platform': platform});
    return const Result.ok(null);
  }

  @override
  Future<Result<int>> revokeDevice({String? token}) async {
    revocations.add(token);
    return const Result.ok(1);
  }
}

/// A timezone channel with a scripted answer, including "no answer at all".
class _FakeZone implements DeviceTimezone {
  _FakeZone(this.value);
  final String? value;
  @override
  Future<String?> current() async => value;
}

NotificationsController _controller(
  _FakeNotifications client, {
  String? zone = 'America/Toronto',
}) => NotificationsController(
  client: client,
  analytics: const ConsoleAnalytics(),
  timezone: _FakeZone(zone),
);

Widget _wrap(Widget child) => MaterialApp(
  localizationsDelegates: L10n.localizationsDelegates,
  supportedLocales: L10n.supportedLocales,
  locale: const Locale('en', 'CA'),
  home: child,
);

void main() {
  // M11-F device QA: every launch used to request the platform permission (load -> the toggle's
  // callback), raising Android's dialog in the middle of onboarding. Launch now restores only.
  test(
    'loading preferences restores push WITHOUT the prompting toggle path',
    () async {
      var restored = 0;
      var toggled = 0;
      final c = NotificationsController(
        client: _FakeNotifications(),
        analytics: const ConsoleAnalytics(),
        timezone: _FakeZone('America/Toronto'),
        onPushPreference: (_) async => toggled++,
        onPushRestore: () async => restored++,
      );

      await c.load();

      expect(
        restored,
        1,
        reason: 'positive control: push is on, so the device is re-registered',
      );
      expect(
        toggled,
        0,
        reason: 'the prompting path belongs to the toggle the person uses',
      );
    },
  );

  group('reporting a timezone', () {
    test('sends only the timezone, never a window', () async {
      final client = _FakeNotifications(
        initial: const NotificationPreferences(
          pushEnabled: true,
          timezone: 'America/Vancouver',
          quietHours: QuietHours(start: '22:00', end: '07:00'),
        ),
      );
      final c = _controller(client);
      await c.load();
      await c.reportTimezone();

      expect(client.updates, hasLength(1));
      expect(client.updates.single['timezone'], 'America/Toronto');
      // THE WHOLE POINT. A launch that also sent a null window would wipe a
      // quiet window the person set.
      expect(client.updates.single['quiet_start'], isNull);
      expect(client.updates.single['quiet_end'], isNull);
      expect(client.updates.single['clear'], isFalse);

      final prefs = (c.preferences as AsyncData<NotificationPreferences>).value;
      expect(prefs.quietHours?.start, '22:00');
    });

    test('says nothing when the zone has not changed', () async {
      final client = _FakeNotifications(
        initial: const NotificationPreferences(
          pushEnabled: true,
          timezone: 'America/Toronto',
        ),
      );
      final c = _controller(client);
      await c.load();
      await c.reportTimezone();

      // A write per launch would also be a log of somebody's movements.
      expect(client.updates, isEmpty);
    });

    test('reports a change after travel', () async {
      final client = _FakeNotifications(
        initial: const NotificationPreferences(
          pushEnabled: true,
          timezone: 'America/Toronto',
        ),
      );
      final c = _controller(client, zone: 'America/Vancouver');
      await c.load();
      await c.reportTimezone();

      expect(client.updates.single['timezone'], 'America/Vancouver');
    });

    test('A NULL FROM THE PLATFORM IS NOT GUESSED AT', () async {
      // The server treats an unknown zone as "deliver immediately" rather than
      // holding a notification against a guess. Sending a guess here — the
      // device's abbreviation, the jurisdiction's zone — would defeat that, and
      // `CA` spans six zones.
      final client = _FakeNotifications();
      final c = _controller(client, zone: null);
      await c.load();
      await c.reportTimezone();

      expect(client.updates, isEmpty);
    });
  });

  group('quiet hours', () {
    test('a window is set as a pair', () async {
      final client = _FakeNotifications();
      final c = _controller(client);
      await c.load();
      await c.setQuietHours(start: '22:00', end: '07:00');

      final sent = client.updates.single;
      expect(sent['quiet_start'], '22:00');
      expect(sent['quiet_end'], '07:00');
      // And nothing else moved.
      expect(sent['timezone'], isNull);
      expect(sent['push_enabled'], isNull);
    });

    test('clearing is explicit, not a null', () async {
      final client = _FakeNotifications(
        initial: const NotificationPreferences(
          pushEnabled: true,
          quietHours: QuietHours(start: '22:00', end: '07:00'),
        ),
      );
      final c = _controller(client);
      await c.load();
      await c.clearQuietHours();

      expect(client.updates.single['clear'], isTrue);
      final prefs = (c.preferences as AsyncData<NotificationPreferences>).value;
      expect(prefs.quietHours, isNull);
    });

    test('an overnight window knows it is overnight', () {
      expect(const QuietHours(start: '22:00', end: '07:00').overnight, isTrue);
      expect(const QuietHours(start: '13:00', end: '14:00').overnight, isFalse);
    });

    test('a failed read is NOT "no preferences"', () async {
      final client = _FakeNotifications()
        ..failure = const DomainFailure(
          kind: FailureKind.offline,
          code: 'offline',
        );
      final c = _controller(client);
      await c.load();

      expect(c.preferences, isA<AsyncError<NotificationPreferences>>());
    });
  });

  group('devices', () {
    test('sign-out revokes EVERY device, not just this one', () async {
      // Every one, because somebody signing out of a phone they are handing on
      // should not keep receiving notifications on it — and the client cannot
      // know which tokens the account still carries.
      final client = _FakeNotifications();
      final c = _controller(client);
      await c.revokeAllDevices();

      expect(client.revocations, [null]);
    });

    test('the token is passed through, never minted here', () async {
      final client = _FakeNotifications();
      final c = _controller(client);
      await c.registerDevice(token: 'provider-token', platform: 'android');

      expect(client.registrations.single['token'], 'provider-token');
      expect(client.registrations.single['platform'], 'android');
    });
  });

  group('the settings surface', () {
    testWidgets('states the complete set of notifications', (tester) async {
      final client = _FakeNotifications();
      final c = _controller(client);
      await c.load();
      await tester.pumpWidget(
        _wrap(NotificationSettingsScreen(controller: c, onBack: () {})),
      );
      await tester.pumpAndSettle();

      // True as implemented: two classes, and no engagement or streak class
      // exists in the enum (rule 25).
      expect(
        find.textContaining('new messages and new connections'),
        findsOneWidget,
      );
      expect(find.textContaining('Nothing else'), findsOneWidget);
    });

    testWidgets('an overnight window is labelled as one', (tester) async {
      final client = _FakeNotifications();
      final c = _controller(client);
      await c.load();
      await tester.pumpWidget(
        _wrap(NotificationSettingsScreen(controller: c, onBack: () {})),
      );
      await tester.pumpAndSettle();

      expect(find.text('22:00 to 07:00'), findsOneWidget);
      // So it reads as a night rather than as a mistake.
      expect(find.text('Overnight'), findsWidgets);
    });

    testWidgets('it says which zone the window is read in', (tester) async {
      final client = _FakeNotifications(
        initial: const NotificationPreferences(
          pushEnabled: true,
          timezone: 'America/Halifax',
        ),
      );
      final c = _controller(client);
      await c.load();
      await tester.pumpWidget(
        _wrap(NotificationSettingsScreen(controller: c, onBack: () {})),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('America/Halifax'), findsOneWidget);
    });

    testWidgets('with no zone it says so, truthfully', (tester) async {
      final client = _FakeNotifications();
      final c = _controller(client);
      await c.load();
      await tester.pumpWidget(
        _wrap(NotificationSettingsScreen(controller: c, onBack: () {})),
      );
      await tester.pumpAndSettle();

      // The server delivers immediately with no stored zone, and the copy says
      // that rather than implying the window applies.
      expect(find.textContaining('arrive straight away'), findsOneWidget);
    });

    testWidgets('a failed load is its own surface, with a retry', (
      tester,
    ) async {
      final client = _FakeNotifications()
        ..failure = const DomainFailure(
          kind: FailureKind.offline,
          code: 'offline',
        );
      final c = _controller(client);
      await c.load();
      await tester.pumpWidget(
        _wrap(NotificationSettingsScreen(controller: c, onBack: () {})),
      );
      await tester.pumpAndSettle();

      expect(find.text('We could not load your settings'), findsOneWidget);
      // And it does not show a cleared window, which would read as lost.
      expect(find.text('No quiet hours'), findsNothing);
    });
  });
}
