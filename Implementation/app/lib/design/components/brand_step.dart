/// The profile steps' shared frame (owner's mockups, 2026-12-03): the ruby-wave brand frame, the logo header with
/// Back, the flow's REAL progress, a two-tone title, the step's own content in one scroll, and its action pinned above
/// the keyboard and the gesture bar.
///
/// It is a FRAME, not a composition: each step keeps its own content (rule 71 — a shared chrome, never a flattened
/// screen). It also provides the dark Workshop [SurfaceScope] that the design system's text and pills read, so a
/// step's existing content renders inside it unchanged.
library;

import 'package:flutter/material.dart' show Material, MaterialType;
import 'package:flutter/widgets.dart';

import '../../l10n/app_localizations.dart';
import '../surface.dart';
import '../tokens/colours.dart';
import '../tokens/space.dart';
import '../tokens/typography.dart';
import 'brand_gold.dart';

class BrandStepScreen extends StatelessWidget {
  const BrandStepScreen({
    required this.title,
    required this.children,
    this.goldWords = 1,
    this.breakBeforeGold = false,
    this.titleTrailing,
    this.intro,
    this.step,
    this.onBack,
    this.action,
    this.scene = TheatreScene.trail,
    this.sceneLit = 0,
    super.key,
  });

  /// [TheatreScene.points] only: how many points are lit.
  final int sceneLit;

  /// CHEMISTRY THEATRE (2026-12-05): the backdrop this step stands on (spec §4). Replaces the ruby waves.
  final TheatreScene scene;

  final String title;
  final int goldWords;
  final bool breakBeforeGold;
  final Widget? titleTrailing;

  /// The sentence under the title, if the step has one.
  final String? intro;

  /// ONBOARDING ONLY: (this step, all steps) from the flow's own sequence — never an invented count. Null (editing
  /// from You) draws no progress.
  final (int, int)? step;

  /// Back, where there is somewhere to go back to; null draws no back control (never one that does nothing).
  final VoidCallback? onBack;

  /// The step's main action, pinned at the bottom.
  final Widget? action;

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final step = this.step;
    final intro = this.intro;
    return SurfaceScope(
      // CR-065: the app is dark whatever the system setting, so the design system's text reads light on this frame.
      surface: Surface.resolve(
        surfaceClass: SurfaceClass.workshop,
        systemBrightness: Brightness.dark,
      ),
      child: Material(
        type: MaterialType.transparency,
        child: BrandFrame(
          scene: scene,
          sceneLit: sceneLit,
          child: Padding(
            // No Scaffold: the keyboard inset is applied here, so the action stays above it and the content scrolls.
            padding: EdgeInsets.only(
              bottom: MediaQuery.viewInsetsOf(context).bottom,
            ),
            child: Column(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(
                      horizontal: Layout.gutter,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        BrandLogoHeader(onBack: onBack),
                        if (step != null) ...[
                          const SizedBox(height: Space.s4),
                          BrandStepProgress(step: step.$1, total: step.$2),
                        ],
                        const SizedBox(height: Space.s6),
                        BrandTwoToneTitle(
                          title,
                          goldWords: goldWords,
                          breakBeforeGold: breakBeforeGold,
                          align: TextAlign.start,
                          trailing: titleTrailing,
                        ),
                        if (intro != null) ...[
                          const SizedBox(height: Space.s3),
                          BrandText(
                            intro,
                            TypeScale.body,
                            BrandGold.textSecondary,
                          ),
                        ],
                        const SizedBox(height: Space.s6),
                        ...children,
                        const SizedBox(height: Space.s4),
                      ],
                    ),
                  ),
                ),
                if (action != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      Layout.gutter,
                      Space.s3,
                      Layout.gutter,
                      Space.s4,
                    ),
                    // Full width: the step's one primary action spans the gutter-to-gutter line.
                    child: SizedBox(width: double.infinity, child: action),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The profile flow's real position: one segment per step, the done and current ones gold. Read as "Step n of m".
class BrandStepProgress extends StatelessWidget {
  const BrandStepProgress({required this.step, required this.total, super.key});

  final int step;
  final int total;

  @override
  Widget build(BuildContext context) => Semantics(
    label: L10n.of(context).profileStepOf(step, total),
    excludeSemantics: true,
    child: Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 1; i <= total; i++) ...[
          if (i > 1) const SizedBox(width: Space.s2),
          Container(
            width: 44,
            height: 6,
            decoration: ShapeDecoration(
              gradient: i <= step ? BrandGold.sheen : null,
              color: i <= step ? null : BrandGold.edge,
              shape: const StadiumBorder(),
            ),
          ),
        ],
      ],
    ),
  );
}
