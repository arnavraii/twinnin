/// The match moment — Class B Gallery.
///
/// `motion.celebrate` (720 ms) is the longest beat in the product, and this is
/// one of the three moments allowed to use it. **Light leads**: the pool rises
/// before the type arrives, and the type settles with no overshoot.
///
/// Two things the copy must not do:
///
///   * **Promise messaging.** A match grants *play*, not chat, calls or date
///     plans (CN-03, FDD B3). "Play now" is the route; there is no "Say hello".
///   * **Imply a starting intensity.** Comfort is a ceiling, never a starting
///     level (rule 15), so the screen states plainly that the pair starts at
///     Icebreaker rather than at whatever ceiling the pair happens to allow.
///
/// Under reduced motion the celebration does not simply disappear: rule 37 says
/// copy inherits the job motion was doing, so the beat becomes a still frame
/// that already says, in words, what the animation was announcing.
library;

import 'package:flutter/material.dart' show Icons;
import 'package:flutter/widgets.dart';

import '../../design/components/brand_gold.dart';
import '../../design/components/media.dart';
import '../../design/surface.dart';
import '../../design/tokens/colours.dart';
import '../../design/tokens/motion.dart';
import '../../design/tokens/space.dart';
import '../../design/tokens/typography.dart';
import '../../l10n/app_localizations.dart';
import 'discover_screen.dart' show PersonPhoto;

class MatchScreen extends StatefulWidget {
  const MatchScreen({
    required this.counterpartyName,
    required this.onPlayNow,
    required this.onKeepLooking,
    this.theirPhoto,
    this.myPhoto,
    super.key,
  });

  /// CHEMISTRY THEATRE: the two people's photos in soft frames (their first approved photo; yours, if loaded).
  final String? theirPhoto;
  final String? myPhoto;

  final String counterpartyName;
  final VoidCallback onPlayNow;
  final VoidCallback onKeepLooking;

  @override
  State<MatchScreen> createState() => _MatchScreenState();
}

class _MatchScreenState extends State<MatchScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: MotionDuration.celebrate,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MotionPolicy.of(context).reduced) {
      // Jump to the settled frame. The screen is fully legible without ever
      // having moved — which is the contract, not a degradation.
      _controller.value = 1.0;
    } else if (!_controller.isAnimating && _controller.value == 0) {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);

    // CHEMISTRY THEATRE (2026-12-05, page 14): two paths meet — the rose and teal ribbons converge in gold.
    return SurfaceScope(
      surface: Surface.resolve(surfaceClass: SurfaceClass.gallery, systemBrightness: Brightness.dark),
      child: BrandFrame(
        scene: TheatreScene.meet,
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) => _Body(
            progress: _controller.value,
            name: widget.counterpartyName,
            l10n: l10n,
            theirPhoto: widget.theirPhoto,
            myPhoto: widget.myPhoto,
            onPlayNow: widget.onPlayNow,
            onKeepLooking: widget.onKeepLooking,
          ),
        ),
      ),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({
    required this.progress,
    required this.name,
    required this.l10n,
    required this.onPlayNow,
    required this.onKeepLooking,
    this.theirPhoto,
    this.myPhoto,
  });

  final double progress;
  final String name;
  final L10n l10n;
  final VoidCallback onPlayNow;
  final VoidCallback onKeepLooking;
  final String? theirPhoto;
  final String? myPhoto;

  @override
  Widget build(BuildContext context) {
    // The words settle over the beat with no overshoot (opacity and transform only, never layout). Under reduced
    // motion the controller starts settled, and the words already say what the motion announced (rule 37).
    final settle = Easings.settle.transform(((progress - 0.2) / 0.8).clamp(0.0, 1.0));
    Widget frame(String? url, String label) => Semantics(
      image: true,
      label: label,
      child: Container(
        width: 120,
        height: 150,
        padding: const EdgeInsets.all(1.4),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(60),
          gradient: BrandGold.sheen,
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(59),
          child: url == null ? const PlaceholderMedia(label: false) : PersonPhoto(url: url),
        ),
      ),
    );
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: Layout.gutter),
      children: [
        const SizedBox(height: Space.s8),
        Center(
          child: BrandText(
            l10n.appName.toUpperCase(),
            TypeScale.label.copyWith(letterSpacing: 2.4, fontWeight: FontWeight.w600),
            BrandGold.brightGold,
          ),
        ),
        const SizedBox(height: Space.s6),
        Opacity(
          opacity: settle,
          child: Transform.translate(
            offset: Offset(0, 12 * (1 - settle)),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    frame(myPhoto, l10n.matchYourPhoto),
                    const SizedBox(width: Space.s3),
                    // The small crystal between them: a gold diamond, artwork only.
                    ExcludeSemantics(
                      child: Transform.rotate(
                        angle: 0.785398,
                        child: Container(
                          width: 14,
                          height: 14,
                          decoration: const BoxDecoration(gradient: BrandGold.sheen),
                        ),
                      ),
                    ),
                    const SizedBox(width: Space.s3),
                    frame(theirPhoto, l10n.matchTheirPhoto(name)),
                  ],
                ),
                const SizedBox(height: Space.s8),
                BrandText(
                  l10n.matchSparkedTitle,
                  TypeScale.displayL,
                  BrandGold.headlineIvory,
                  header: true,
                  isDisplay: true,
                  align: TextAlign.center,
                ),
                const SizedBox(height: Space.s2),
                BrandText(l10n.matchSparkedBody, TypeScale.bodyL, BrandGold.titleGold, align: TextAlign.center),
                const SizedBox(height: Space.s4),
                // A match is not a chat (rule 78): said here, in the approved line the Connections list uses.
                BrandText(l10n.connectionsPlayToUnlock, TypeScale.body, BrandGold.textSecondary,
                    align: TextAlign.center),
                const SizedBox(height: Space.s2),
                // Rule 15, said out loud.
                BrandText(l10n.matchCeilingNote, TypeScale.caption, BrandGold.textSecondary,
                    align: TextAlign.center),
              ],
            ),
          ),
        ),
        const SizedBox(height: Space.s10),
        Opacity(
          opacity: settle,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              BrandButton(
                label: l10n.matchFirstGame,
                leading: const Icon(Icons.sports_esports_outlined, size: 22, color: BrandGold.onGold),
                onPressed: onPlayNow,
              ),
              const SizedBox(height: Space.s3),
              // Not a dismissal and not a text link — a real control. A match never has to be acted on.
              BrandButton(label: l10n.matchNotNow, kind: BrandButtonKind.outline, onPressed: onKeepLooking),
              const SizedBox(height: Space.s6),
            ],
          ),
        ),
      ],
    );
  }
}
