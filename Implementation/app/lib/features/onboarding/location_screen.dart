/// PL — "Your next spark could be closer than you think." (owner copy, 2026-12-03; was "Finding people near you").
///
/// CR-040. The last step of building a profile, and the only one that asks the
/// operating system for something.
///
/// **It says what the permission is for before asking for it.** A system prompt
/// on its own gives the person no reason, and a dating app asking for location
/// with no explanation is indistinguishable from one harvesting it. The screen
/// states the purpose — finding matches near them — and what is kept, which is
/// an area rather than a place.
///
/// **It tells the truth about precision.** The coordinate is quantised to an
/// area a few kilometres across and discarded; no exact position is stored and
/// there is no history (FDD E2, D-M5-08). The copy says that in plain words
/// rather than claiming "we protect your privacy", which is a promise rather
/// than a fact.
///
/// **A refusal is an answer.** Declining is not an error, is not re-prompted
/// here, and leaves a usable account: the person can still finish, and the
/// screen says plainly what will not work until they change their mind. Nagging
/// a permission decision on the screen that asked for it is how an app teaches
/// people to deny permanently.
///
/// **No coordinate reaches this file.** `ProfileClient.updateLocation` asks the
/// device and posts the result; this screen receives only an outcome. Nothing
/// here logs (rule 50).
library;

import 'package:flutter/material.dart' show Icons;
import 'package:flutter/widgets.dart';

import '../../design/components/brand_gold.dart';
import '../../design/components/brand_step.dart';
import '../../design/components/text.dart';
import '../../design/tokens/colours.dart';
import '../../design/tokens/space.dart';
import '../../design/tokens/typography.dart';
import '../../domain/location_channel.dart';
import '../../l10n/app_localizations.dart';

class LocationScreen extends StatelessWidget {
  const LocationScreen({
    required this.onShare,
    required this.onSkip,
    this.outcome,
    this.onBack,
    this.busy = false,
    this.step,
    super.key,
  });

  /// ONBOARDING ONLY: (this step, all steps) from the profile flow — see `BrandStepScreen.step`.
  final (int, int)? step;

  /// Asks the device. The screen does not know how.
  final VoidCallback onShare;

  /// Carries on without it.
  final VoidCallback onSkip;

  /// What the last attempt produced, or null before one was made. Drives the
  /// sentence under the actions, never a severity treatment.
  final LocationOutcome? outcome;

  final VoidCallback? onBack;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);

    return BrandStepScreen(
      // Owner copy (2026-12-03). The sparkle and the heart are ICONS, never emoji (rule 29).
      title: l10n.locationTitle,
      goldWords: 6,
      breakBeforeGold:
          true, // "Your next spark / could be closer than you think." — never an orphaned "be"
      titleTrailing: const Icon(
        Icons.auto_awesome,
        size: 26,
        color: BrandGold.light,
      ),
      intro: l10n.locationWhy,
      step: step,
      onBack: onBack,
      // Both choices sit together above the gesture bar. "Maybe Later" is ALWAYS available: an account with no
      // location is a usable account; it is simply not reachable by distance yet.
      action: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          BrandButton(
            label: l10n.locationShare,
            trailing: const Icon(
              Icons.arrow_forward,
              size: 24,
              color: BrandGold.onGold,
            ),
            onPressed: busy ? null : onShare,
          ),
          const SizedBox(height: Space.s3),
          BrandButton(
            label: l10n.locationSkip,
            kind: BrandButtonKind.outline,
            onPressed: busy ? null : onSkip,
          ),
        ],
      ),
      children: [
        // WHAT IS ACTUALLY KEPT. The heading is the owner's; the sentence under it is a FACT about the data, never
        // only a reassurance about our intentions, and the heading never appears without it.
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            const ExcludeSemantics(
              child: Icon(
                Icons.favorite_border,
                size: 22,
                color: BrandGold.light,
              ),
            ),
            const SizedBox(width: Space.s2),
            Expanded(
              child: Semantics(
                header: true,
                child: BrandText(
                  l10n.locationPrivacyHeading,
                  TypeScale.bodyL.copyWith(fontWeight: FontWeight.w600),
                  BrandGold.textPrimary,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: Space.s2),
        BrandText(
          l10n.locationPrecision,
          TypeScale.body,
          BrandGold.textSecondary,
        ),

        if (outcome != null) ...[
          const SizedBox(height: Space.s6),
          TwinninText.caption(switch (outcome!) {
            // Not a failure treatment (rule 24's spirit: this is a
            // decision, not a mistake). It says what does not work and
            // stops there.
            LocationOutcome.denied => l10n.locationDeclined,
            // A missing fix is a condition, not a refusal, and saying
            // "you declined" when they did not would be both wrong and
            // discouraging.
            LocationOutcome.unavailable => l10n.locationUnavailable,
            LocationOutcome.ok => l10n.locationDone,
          }),
        ],
      ],
    );
  }
}
