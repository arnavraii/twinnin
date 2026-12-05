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

import 'package:flutter/widgets.dart';

import '../../design/components/pill.dart';
import '../../design/components/screen.dart';
import '../../design/components/text.dart';
import '../../design/surface.dart';
import '../../design/theme.dart';
import '../../design/tokens/colours.dart';
import '../../design/tokens/motion.dart';
import '../../design/tokens/space.dart';
import '../../l10n/app_localizations.dart';

class MatchScreen extends StatefulWidget {
  const MatchScreen({
    required this.counterpartyName,
    required this.onPlayNow,
    required this.onKeepLooking,
    super.key,
  });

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

    return TwinninScreen(
      surfaceClass: SurfaceClass.gallery,
      lightPool: false,
      child: PillAccentScope(
        screenName: 'Match celebration',
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) => _Body(
            progress: _controller.value,
            name: widget.counterpartyName,
            l10n: l10n,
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
  });

  final double progress;
  final String name;
  final L10n l10n;
  final VoidCallback onPlayNow;
  final VoidCallback onKeepLooking;

  @override
  Widget build(BuildContext context) {
    final surface = SurfaceScope.of(context);

    // Light leads: the pool completes in the first 40% of the beat, before the
    // type has finished arriving (M2-Motion §1).
    final light = Curves.easeOut.transform((progress / 0.4).clamp(0.0, 1.0));
    // The type settles over the remainder, with a long tail and no overshoot.
    final settle = Easings.settle.transform(
      ((progress - 0.2) / 0.8).clamp(0.0, 1.0),
    );

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: RadialGradient(
          center: const Alignment(0, -0.2),
          radius: 0.9 + (0.2 * light),
          colors: [
            // `accent.gold` is the celebration hue and never a lone state
            // signal — the headline carries the meaning in words.
            Accents.gold.withValues(alpha: 0.16 * light),
            Accents.gold.withValues(alpha: 0.0),
          ],
        ),
      ),
      child: ContentColumn(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Opacity(
              opacity: settle,
              child: Transform.translate(
                // Opacity and transform only (§2.3) — never layout.
                offset: Offset(0, 12 * (1 - settle)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    TwinninText.displayL(
                      l10n.matchHeadline,
                      align: TextAlign.center,
                    ),
                    const SizedBox(height: Space.s3),
                    TwinninText.bodyL(
                      l10n.matchBody(name),
                      ink: InkLevel.mid,
                      align: TextAlign.center,
                    ),
                    const SizedBox(height: Space.s4),
                    // TWINNIN UI redesign v2 §3.1: a match is not a chat. Said here, in the approved line the
                    // Connections list already uses, so nobody expects a message thread that does not exist yet
                    // (chat opens only after a finished game and a mutual Keep Talking — server-enforced, rule 78).
                    TwinninText.body(
                      l10n.connectionsPlayToUnlock,
                      ink: InkLevel.hi,
                      align: TextAlign.center,
                    ),
                    const SizedBox(height: Space.s2),
                    // Rule 15, said out loud.
                    TwinninText.caption(
                      l10n.matchCeilingNote,
                      align: TextAlign.center,
                    ),
                  ],
                ),
              ),
            ),

            SizedBox(height: surface.passageAir),

            Opacity(
              opacity: settle,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Pill(
                    label: l10n.matchPlayNow,
                    onPressed: onPlayNow,
                    emphasis: PillEmphasis.filled,
                    expand: true,
                  ),
                  const SizedBox(height: Space.s3),
                  // Not a dismissal and not a text link — a real control. The
                  // user may always decline to act on a match.
                  Pill(
                    label: l10n.matchKeepLooking,
                    onPressed: onKeepLooking,
                    emphasis: PillEmphasis.quiet,
                    expand: true,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
