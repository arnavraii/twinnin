/// The back control.
///
/// A quiet `depth.3` pill in the top-leading corner, 44pt touch target, with a
/// localised semantic label — not a bare Material `IconButton`, and not a
/// borrowed `AppBar`, both of which would be the generic-component substitution
/// rule 71 excludes.
///
/// **Where it does not appear, and why.** A severity-3 blocking interstitial has
/// **no dismiss — only the stated route** (M2-Surface-Language §5, D-UX-09).
/// ON-09 is terminal. Putting a back control there would hand the user a route
/// the approved design deliberately withheld, and would contradict the
/// `PopScope(canPop: false)` that already refuses the system back gesture. So
/// [BackChrome] is available to every screen that legitimately has somewhere to
/// go back to, and severity 3 is the one place it is withheld on purpose.
///
/// The same reasoning covers the eligibility gate: there is no
/// `ineligible -> eligible` edge on the server, so "back out of the gate" is not
/// a transition that exists to offer.
library;

import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform;
import 'package:flutter/material.dart' show Icons;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../depth.dart';
import '../surface.dart';
import '../tokens/colours.dart';
import '../tokens/motion.dart';
import '../tokens/shape.dart';
import 'hit_target.dart';
import '../tokens/space.dart';
import '../../l10n/app_localizations.dart';

class BackChrome extends StatelessWidget {
  const BackChrome({required this.onBack, this.trailing, super.key});

  /// Null renders the row without a back control, so a screen can still carry
  /// [trailing] chrome when going back is not offered.
  final VoidCallback? onBack;

  /// Optional trailing control — report and block on a profile, for instance,
  /// which M2 requires to be present at every scroll position.
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(
      Layout.gutter,
      Space.s2,
      Layout.gutter,
      Space.s1,
    ),
    child: Row(
      children: [
        if (onBack != null) BackPill(onBack: onBack!),
        const Spacer(),
        ?trailing,
      ],
    ),
  );
}

class BackPill extends StatefulWidget {
  const BackPill({required this.onBack, super.key});

  final VoidCallback onBack;

  @override
  State<BackPill> createState() => _BackPillState();
}

class _BackPillState extends State<BackPill> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final surface = SurfaceScope.of(context);
    final motion = MotionPolicy.of(context);
    final l10n = L10n.of(context);

    return Semantics(
      button: true,
      label: l10n.back,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) {
          HapticFeedback.lightImpact();
          setState(() => _pressed = true);
        },
        onTapUp: (_) => setState(() => _pressed = false),
        onTapCancel: () => setState(() => _pressed = false),
        onTap: widget.onBack,
        // CR-031: 44pt disc, 48pt hit and semantic box.
        child: HitTarget(
          child: AnimatedScale(
            scale: _pressed ? 0.975 : 1.0,
            duration: motion.duration(MotionDuration.instant),
            curve: motion.curve(Easings.standard),
            child: Container(
              width: Layout.touchTarget,
              height: Layout.touchTarget,
              alignment: Alignment.center,
              // CR-065 app-wide: on dark, the brand's gold-edged circle (the Welcome / location back control).
              decoration: BoxDecoration(
                color: surface.isDark ? null : Depth.d3.groundOn(surface),
                borderRadius: Shapes.pill(Layout.touchTarget),
                border: surface.isDark
                    ? Border.all(color: BrandGold.ring)
                    : Depth.d3.hairlineOn(surface),
                boxShadow: Depth.d3.shadowOn(surface),
              ),
              child: Icon(
                // Platform-correct: a chevron reads as "back" on iOS, an arrow on
                // Android. One glyph for both would look borrowed on one of them,
                // and both are shipping products.
                defaultTargetPlatform == TargetPlatform.iOS
                    ? Icons.arrow_back_ios_new
                    : Icons.arrow_back,
                size: IconSpec.inline,
                // `ink.mid` default — the back control is never the primary action,
                // so it never takes the accent (M3 rule 2).
                color: surface.isDark ? BrandGold.light : surface.inkMid,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
