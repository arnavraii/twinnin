/// DATING PREFERENCES (Profile Experience redesign, 2026-12-10) — who the person wants to meet, in one plain grouped
/// list opened from the Profile Dashboard's filter icon and card.
///
/// Every row is an EXISTING preference with its STORED value, and tapping it opens the EXISTING editor with its own
/// save semantics, unchanged:
///   * "Interested in" — the Profile Details sheet (saves on close; matching-only, never shown);
///   * age range, maximum distance and hiding the distance — the existing Preferences screen (explicit Save);
///   * comfort level — the existing Comfort screen (a ceiling, never a starting level — rule 15).
///
/// Nothing is invented: no flexible/strict switch, no subscriber-only filter, no ethnicity, religion or other sensitive
/// attribute as a filter — Twinnin has none of them. A value the server did not give is never guessed: the row says it
/// could not be read.
library;

import 'package:flutter/material.dart' show Icons;
import 'package:flutter/widgets.dart';

import '../../design/components/back.dart';
import '../../design/components/brand_gold.dart';
import '../../design/components/screen.dart';
import '../../design/components/text.dart';
import '../../design/surface.dart';
import '../../design/theme.dart';
import '../../design/tokens/colours.dart';
import '../../design/tokens/space.dart';
import '../../design/tokens/typography.dart';
import '../../domain/account.dart' show ComfortLevel;
import '../../domain/discovery.dart';
import '../../l10n/app_localizations.dart';
import '../shared/settings_group.dart';
import 'about_you.dart' show optionLabel;
import 'account_screens.dart' show comfortLevelName;

class DatingPreferencesScreen extends StatelessWidget {
  const DatingPreferencesScreen({
    required this.onBack,
    this.interestedIn,
    this.preferences,
    this.comfort,
    this.onInterestedIn,
    this.onAgeDistance,
    this.onComfort,
    super.key,
  });

  final VoidCallback onBack;

  /// The stored "Interested in" (empty = everyone). Null where it could not be read.
  final List<String>? interestedIn;

  /// The stored age range, distance and hide-distance. Null where they could not be read.
  final DiscoveryPreferences? preferences;

  /// The stored comfort level. Null where it could not be read.
  final ComfortLevel? comfort;

  final VoidCallback? onInterestedIn;
  final VoidCallback? onAgeDistance;
  final VoidCallback? onComfort;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final unread = l10n.datingPrefsUnread;
    final p = preferences;
    final interested = switch (interestedIn) {
      null => unread,
      [] => optionLabel(l10n, 'interested_in', 'everyone'),
      final list => [
        for (final c in list) optionLabel(l10n, 'interested_in', c),
      ].join(', '),
    };

    final who = <GroupItem>[
      if (onInterestedIn != null)
        GroupItem(
          Icons.favorite_border,
          l10n.detailInterestedIn,
          interested,
          onInterestedIn,
        ),
      if (onAgeDistance != null)
        GroupItem(
          Icons.calendar_today_outlined,
          l10n.datingPrefsAgeRange,
          p == null ? unread : l10n.datingPrefsAgeValue(p.ageMin, p.ageMax),
          onAgeDistance,
        ),
    ];
    final where = <GroupItem>[
      if (onAgeDistance != null) ...[
        GroupItem(
          Icons.swap_horiz,
          l10n.datingPrefsDistance,
          p == null ? unread : l10n.prefsDistanceValue(p.maxDistanceKm),
          onAgeDistance,
        ),
        GroupItem(
          Icons.visibility_outlined,
          l10n.prefsHideDistance,
          p == null
              ? unread
              : p.hideDistance
              ? l10n.datingPrefsDistanceHidden
              : l10n.datingPrefsDistanceShown,
          onAgeDistance,
        ),
      ],
    ];
    final games = <GroupItem>[
      if (onComfort != null)
        GroupItem(
          Icons.local_fire_department_outlined,
          l10n.editStoryRowComfort,
          comfort == null ? unread : comfortLevelName(l10n, comfort!),
          onComfort,
        ),
    ];

    return TwinninScreen(
      surfaceClass: SurfaceClass.workshop,
      chrome: BackChrome(onBack: onBack),
      child: ContentColumn(
        child: ListView(
          children: [
            const SizedBox(height: Space.s4),
            Semantics(
              header: true,
              child: TwinninText.displayM(l10n.profileHubDatingPrefs),
            ),
            const SizedBox(height: Space.s3),
            // A compact introduction — no banner, nothing to dismiss.
            BrandText(
              l10n.datingPrefsIntroTitle,
              TypeScale.bodyL.copyWith(fontWeight: FontWeight.w600),
              BrandGold.light,
            ),
            BrandText(
              l10n.datingPrefsIntroBody,
              TypeScale.body,
              BrandGold.textSecondary,
            ),
            const SizedBox(height: Space.s5),
            if (who.isNotEmpty)
              SettingsGroup(title: l10n.datingPrefsWho, items: who),
            if (where.isNotEmpty)
              SettingsGroup(title: l10n.datingPrefsWhere, items: where),
            if (games.isNotEmpty)
              SettingsGroup(title: l10n.datingPrefsGames, items: games),
            const SizedBox(height: Space.s10),
          ],
        ),
      ),
    );
  }
}
