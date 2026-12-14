/// The Safety Centre — TWINNIN UI redesign §3.5 (2026-12-02).
///
/// ONE PLACE for the safety paths that already exist, organised so they can be found in a hard moment: support lines
/// where you are; blocked accounts; how to report or block someone (an explanation, because a report needs the
/// person it is about — it is filed from their connection or from a game, never from a blank form); the restriction
/// notice and appeal when the server says one applies; privacy and data requests; Help & support.
///
/// Nothing new is activated. Every row is an existing route passed in by the shell, ABSENT (never inert) when its
/// callback is null. The screen is a [ProtectedSurface]: SF-09 never interrupts it, and no part of it is gated on
/// eligibility, a restriction, a purchase or `busy` (the safety-never-paywalled and CR-047 rules).
library;

import 'package:flutter/material.dart' show Icons;
import 'package:flutter/widgets.dart';

import '../../design/components/back.dart';
import '../../design/components/chemistry_background.dart';
import '../../design/components/screen.dart';
import '../../design/components/text.dart';
import '../../design/surface.dart';
import '../../design/theme.dart';
import '../../design/tokens/space.dart';
import '../../l10n/app_localizations.dart';
import '../shared/settings_group.dart';
import 'restriction_screen.dart';

class SafetyCentreScreen extends StatelessWidget {
  const SafetyCentreScreen({
    required this.onBack,
    this.onSafetyResources,
    this.onBlocked,
    this.onRestriction,
    this.onPrivacy,
    this.onHelp,
    super.key,
  });

  final VoidCallback onBack;
  final VoidCallback? onSafetyResources;
  final VoidCallback? onBlocked;

  /// Present only while the server says the account is restricted.
  final VoidCallback? onRestriction;
  final VoidCallback? onPrivacy;
  final VoidCallback? onHelp;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    return ProtectedSurface(
      child: TwinninScreen(
        background: const TwinninChemistryBackground(
          variant: ChemistryVariant.safety,
        ),
        surfaceClass: SurfaceClass.workshop,
        chrome: BackChrome(onBack: onBack),
        child: ContentColumn(
          child: ListView(
            children: [
              const SizedBox(height: Space.s6),
              Semantics(
                header: true,
                child: TwinninText.displayL(l10n.safetyCentreTitle),
              ),
              const SizedBox(height: Space.s2),
              TwinninText.bodyL(l10n.safetyCentreIntro, ink: InkLevel.mid),
              const SizedBox(height: Space.s6),
              if (onSafetyResources != null)
                SettingsGroup(
                  title: l10n.safetyCentreGetHelp,
                  items: [
                    GroupItem(
                      Icons.health_and_safety_outlined,
                      l10n.youSafetyResourcesRow,
                      l10n.youSafetyResourcesDetail,
                      onSafetyResources,
                    ),
                  ],
                ),
              SettingsGroup(
                title: l10n.safetyCentrePeople,
                items: [
                  // An explanation, not a control: a report is always ABOUT someone, so it starts from them.
                  GroupItem(
                    Icons.flag_outlined,
                    l10n.safetyCentreReportTitle,
                    l10n.safetyCentreReportHow,
                    null,
                  ),
                  if (onBlocked != null)
                    GroupItem(
                      Icons.block,
                      l10n.youBlockedRow,
                      l10n.youBlockedDetail,
                      onBlocked,
                    ),
                ],
              ),
              if (onRestriction != null || onPrivacy != null)
                SettingsGroup(
                  title: l10n.safetyCentreAccount,
                  items: [
                    if (onRestriction != null)
                      GroupItem(
                        Icons.report_gmailerrorred_outlined,
                        l10n.youRestrictedRow,
                        l10n.youRestrictedDetail,
                        onRestriction,
                      ),
                    if (onPrivacy != null)
                      GroupItem(
                        Icons.download_outlined,
                        l10n.youPrivacyRow,
                        l10n.youPrivacyDetail,
                        onPrivacy,
                      ),
                  ],
                ),
              if (onHelp != null)
                SettingsGroup(
                  title: null,
                  items: [
                    GroupItem(
                      Icons.help_outline,
                      l10n.youHelpRow,
                      l10n.youHelpCardDetail,
                      onHelp,
                    ),
                  ],
                ),
              const SizedBox(height: Space.s10),
            ],
          ),
        ),
      ),
    );
  }
}
