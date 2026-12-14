/// Notification settings (M8-C).
///
/// Two controls and one statement of fact:
///
/// * **Push on or off.** A decision, not a preference to weigh: with it off the
///   server enqueues nothing, which is checked at schedule time and again at
///   delivery.
/// * **Quiet hours**, as a local wall-clock window. Wall clock rather than an
///   offset, so it follows the person through a DST change and through travel
///   without being rewritten — 22:00 means 22:00 in March and in July.
/// * **The timezone the server holds**, stated plainly. It is reported by the
///   device, and someone who has travelled should be able to see which zone
///   their quiet hours are being read in rather than guess.
///
/// Class C Workshop, like the rest of the account surfaces. An editorial list of
/// ruled rows — there is no general-purpose card in this product (rule 22).
library;

import 'package:flutter/widgets.dart';

import '../../app/notifications_controller.dart';
import '../../design/components/back.dart';
import '../../design/components/chemistry_background.dart';
import '../../design/components/pill.dart';
import '../../design/components/screen.dart';
import '../../design/components/text.dart';
import '../../design/surface.dart';
import '../../design/theme.dart';
import '../../design/tokens/space.dart';
import '../../domain/notifications.dart';
import '../../domain/result.dart';
import '../../l10n/app_localizations.dart';
import '../shared/choice_row.dart';

/// The offered windows.
///
/// A short list of real ones rather than a time picker. A picker is two more
/// surfaces and a locale-formatting problem for a setting almost nobody wants
/// to express to the minute — and every option here is a window somebody would
/// actually choose, including one that crosses midnight because that is the
/// normal case.
const _windows = <(String, String)>[
  ('22:00', '07:00'),
  ('23:00', '08:00'),
  ('21:00', '09:00'),
  ('00:00', '06:00'),
];

class NotificationSettingsScreen extends StatelessWidget {
  const NotificationSettingsScreen({
    required this.controller,
    required this.onBack,
    super.key,
  });

  final NotificationsController controller;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);

    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) => TwinninScreen(
        background: const TwinninChemistryBackground(
          variant: ChemistryVariant.neutral,
        ),
        surfaceClass: SurfaceClass.workshop,
        chrome: BackChrome(onBack: onBack),
        child: ContentColumn(
          child: switch (controller.preferences) {
            AsyncLoading<NotificationPreferences>() => const SizedBox.shrink(),
            // A FAILED READ IS NOT "no preferences". Showing a cleared window
            // after a network failure would invite someone to set it again and
            // tell them it had been lost.
            AsyncError<NotificationPreferences>() => _Failed(
              onRetry: controller.load,
            ),
            AsyncData<NotificationPreferences>(:final value) => _Settings(
              prefs: value,
              controller: controller,
              l10n: l10n,
            ),
          },
        ),
      ),
    );
  }
}

class _Settings extends StatelessWidget {
  const _Settings({
    required this.prefs,
    required this.controller,
    required this.l10n,
  });

  final NotificationPreferences prefs;
  final NotificationsController controller;
  final L10n l10n;

  @override
  Widget build(BuildContext context) {
    final quiet = prefs.quietHours;

    return ListView(
      children: [
        const SizedBox(height: Space.s6),
        TwinninText.displayL(l10n.notificationsTitle),
        const SizedBox(height: Space.s2),
        TwinninText.body(l10n.notificationsIntro, ink: InkLevel.mid),
        const SizedBox(height: Space.s8),

        ChoiceRow(
          title: l10n.notificationsPushTitle,
          detail: prefs.pushEnabled
              ? l10n.notificationsPushOn
              : l10n.notificationsPushOff,
          selected: prefs.pushEnabled,
          onTap: controller.busy
              ? null
              : () => controller.setPushEnabled(!prefs.pushEnabled),
        ),

        const SizedBox(height: Space.s8),
        TwinninText.title(l10n.notificationsQuietTitle),
        const SizedBox(height: Space.s2),
        TwinninText.body(
          // Says which zone the window is read in. Someone who has travelled
          // should not have to guess, and the honest answer when the device has
          // not reported one is that it has not.
          prefs.timezone == null
              ? l10n.notificationsZoneUnknown
              : l10n.notificationsZone(prefs.timezone!),
          ink: InkLevel.mid,
        ),
        const SizedBox(height: Space.s4),

        for (final (start, end) in _windows)
          ChoiceRow(
            title: l10n.notificationsQuietWindow(start, end),
            // Whether the window CROSSES MIDNIGHT — not whether it is
            // daylight. "22:00 to 07:00" needs to read as a night rather than
            // as a typo. The second label read "During the day", which was
            // plainly false for 00:00 to 06:00 and was caught in the golden.
            detail: start.compareTo(end) > 0
                ? l10n.notificationsQuietOvernight
                : l10n.notificationsQuietSameDay,
            selected: quiet?.start == start && quiet?.end == end,
            onTap: controller.busy
                ? null
                : () => controller.setQuietHours(start: start, end: end),
          ),

        ChoiceRow(
          title: l10n.notificationsQuietNone,
          detail: l10n.notificationsQuietNoneDetail,
          selected: quiet == null,
          onTap: controller.busy ? null : controller.clearQuietHours,
        ),

        const SizedBox(height: Space.s10),
      ],
    );
  }
}

class _Failed extends StatelessWidget {
  const _Failed({required this.onRetry});

  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        TwinninText.title(l10n.notificationsErrorHeadline),
        const SizedBox(height: Space.s2),
        TwinninText.body(l10n.notificationsErrorBody, ink: InkLevel.mid),
        const SizedBox(height: Space.s6),
        Align(
          alignment: Alignment.centerLeft,
          child: Pill(label: l10n.chatErrorRetry, onPressed: () => onRetry()),
        ),
      ],
    );
  }
}
