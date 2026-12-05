/// SY-12 — not available where you are (CR-055, M11-E verdict 2026-11-20).
///
/// Shown when the server refuses the person's own request as `jurisdiction_unavailable`: Twinnin
/// is not currently available in their jurisdiction. **This is not SF-09.** M1 (State Model:
/// "Not a safety state") and M2 (D-M2-24) settled that SY-12 is **severity 2** while SF-09 is
/// severity 3 — a jurisdiction change is something the world did, not something the person did —
/// so it is a different glyph, different copy, a dismissable route and no appeal: there is no
/// decision about the person to appeal.
///
/// **What it says:** that new interactions are on hold where they are, that their conversations
/// and history are kept, and what still works. **What it never says:** why, by whose decision,
/// any legal or regulatory detail, or the word "restricted" — enforcement details are not the
/// person's notice, and a counterparty is never shown this screen at all (they get the neutral
/// `unavailable`, CR-050).
///
/// It is a [ProtectedSurface]: SF-09 never stacks on it, and it never stacks on Help, safety
/// resources or the notice and appeal. Its routes lead to Help & support and safety resources.
library;

import 'package:flutter/material.dart' show Icons;
import 'package:flutter/widgets.dart';

import '../../design/components/interstitial.dart';
import '../../l10n/app_localizations.dart';
import 'restriction_screen.dart' show ProtectedSurface;

class RegionUnavailableScreen extends StatelessWidget {
  const RegionUnavailableScreen({
    required this.onContinue,
    this.onHelp,
    this.onSafetyResources,
    super.key,
  });

  final VoidCallback onContinue;

  /// Null where Help is not wired (a fixture build); the route is then absent, never dead.
  final VoidCallback? onHelp;

  /// Null where safety resources are not wired.
  final VoidCallback? onSafetyResources;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    return ProtectedSurface(
      child: BlockingInterstitial(
        severity: Severity.actionRequired,
        glyph: Icons.public_off,
        headline: l10n.regionUnavailableHeadline,
        body: [
          l10n.regionUnavailableBody,
          l10n.regionUnavailableStillAvailable,
        ].join('\n\n'),
        routes: [
          if (onHelp != null)
            InterstitialRoute(
              label: l10n.regionUnavailableHelp,
              onSelected: onHelp!,
            ),
          if (onSafetyResources != null)
            InterstitialRoute(
              label: l10n.regionUnavailableSafety,
              onSelected: onSafetyResources!,
            ),
          InterstitialRoute(
            label: l10n.regionUnavailableContinue,
            onSelected: onContinue,
          ),
        ],
      ),
    );
  }
}
