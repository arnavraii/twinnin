/// The blocking-interstitial family — M2-Surface-Language §5, D-UX-09.
///
/// **One family, three severities.** Ten surfaces inherit it, and the SY-12 /
/// SF-09 split is the point of having severities at all: it is what stops a house
/// move from looking like a ban.
///
/// ---
///
/// **Recorded discrepancy between two frozen baselines — CR-029.**
///
/// `M2-Surface-Language.md` §5 gives severity 3 the ground `ground.0`. M3 then
/// made `ground.0` **exclusive to Class A Theatre** (rule 1, D-M3-08, resolved
/// against the design recommendation), and §2.3 of the luminance strategy lists
/// **all blocking interstitials as Class C Workshop**. CLAUDE.md rule 21 restates
/// D-M3-08 as binding with "no exception, including navigation chrome".
///
/// M3 is the later approved baseline and governance has already resolved the
/// question, so the M2 table's severity-3 cell is stale rather than in force.
/// Severity 3 here takes the deepest **permitted** ground and recovers its weight
/// from three independent signals that do not depend on `ground.0` at all: a
/// heavy vignette, a **filled** glyph, and **no dismiss route**. None of those is
/// colour-alone, which also keeps the family compliant with FDD 6 / WCAG 1.4.1.
///
/// This is recorded, not silently accommodated. See `Milestones/CHANGE-REQUESTS.md`.
library;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../surface.dart';
import '../tokens/colours.dart';
import '../tokens/space.dart';
import 'pill.dart';
import 'screen.dart';
import 'text.dart';
import '../theme.dart';

enum Severity {
  /// Informational. A person is asking, or the system is telling you something
  /// neutral. Dismissable by a single control.
  ///
  /// CN-08 call request · DT-17 safety check-in · CN-14 connection ended.
  informational,

  /// Action required. Must be explicitly acknowledged.
  ///
  /// PL-33 partner disconnected · DT-08 cross-border notice · AC-11
  /// re-verification · **SY-12 suspended, deliberately severity 2** because a
  /// jurisdiction change is something the world did, not something the user did ·
  /// SF-08 moderation notice · SY-03 maintenance · SY-02 reconnecting.
  actionRequired,

  /// Blocking. **No dismiss — only the stated route.**
  ///
  /// SF-09 account restricted · SY-04 force update · ON-09 under 18 (terminal).
  blocking,
}

/// One route out of an interstitial. Severity 3 may have exactly one, or none at
/// all where the state is terminal.
class InterstitialRoute {
  const InterstitialRoute({required this.label, required this.onSelected});

  final String label;
  final VoidCallback onSelected;
}

class BlockingInterstitial extends StatefulWidget {
  BlockingInterstitial({
    required this.severity,
    required this.glyph,
    required this.headline,
    required this.body,
    this.routes = const [],
    this.footnote,
    super.key,
  }) : assert(
         severity != Severity.blocking || !_isOutlined(glyph),
         'Severity 3 takes a FILLED 32pt glyph (M2-Surface-Language §5). The '
         'fill is one of the three signals carrying severity 3 without '
         '`ground.0`, which M3 rule 1 withdrew from this class.',
       );

  /// Material's outline variants all end in `_outlined` or `_outline`, which is
  /// enough to catch the mistake the assertion is aimed at.
  static bool _isOutlined(IconData glyph) {
    final name = glyph.toString();
    return name.contains('_outlined') || name.contains('_outline');
  }

  final Severity severity;
  final IconData glyph;
  final String headline;
  final String body;

  /// The stated routes. For [Severity.blocking] there is **no** implicit dismiss:
  /// an empty list means terminal, and that is a legitimate design (ON-09).
  final List<InterstitialRoute> routes;

  /// Optional quiet line beneath the routes.
  final String? footnote;

  @override
  State<BlockingInterstitial> createState() => _BlockingInterstitialState();
}

class _BlockingInterstitialState extends State<BlockingInterstitial> {
  @override
  void initState() {
    super.initState();
    // §5 — haptic per severity, fired once on arrival.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      switch (widget.severity) {
        case Severity.informational:
          break;
        case Severity.actionRequired:
          HapticFeedback.lightImpact();
        case Severity.blocking:
          HapticFeedback.heavyImpact();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final severity = widget.severity;

    return PopScope(
      // Severity 3 has no dismiss. That includes the system back gesture, which
      // is otherwise a dismiss route the design never granted.
      canPop: severity != Severity.blocking,
      child: TwinninScreen(
        // All blocking interstitials are Class C Workshop (M3 §2.3).
        surfaceClass: SurfaceClass.workshop,
        lightPool: false,
        child: _Body(
          severity: severity,
          glyph: widget.glyph,
          headline: widget.headline,
          body: widget.body,
          routes: widget.routes,
          footnote: widget.footnote,
        ),
      ),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({
    required this.severity,
    required this.glyph,
    required this.headline,
    required this.body,
    required this.routes,
    required this.footnote,
  });

  final Severity severity;
  final IconData glyph;
  final String headline;
  final String body;
  final List<InterstitialRoute> routes;
  final String? footnote;

  @override
  Widget build(BuildContext context) {
    final surface = SurfaceScope.of(context);

    // §5 — ground per severity, as amended by M3 rule 1. Severity 1 is the
    // *raised* plane because it is the lightest-touch of the three; the
    // progression runs toward the app ground, not past it into the theatre floor.
    final ground = switch (severity) {
      Severity.informational => surface.raised,
      Severity.actionRequired => surface.ground,
      Severity.blocking => surface.ground,
    };

    final accent = switch (severity) {
      Severity.informational => States.info.of(surface.brightness),
      Severity.actionRequired => States.caution.of(surface.brightness),
      Severity.blocking => States.danger.of(surface.brightness),
    };

    return Container(
      decoration: BoxDecoration(
        color: ground,
        // Lighting per severity: a soft broad pool, then narrowed, then a tight
        // pool with a heavy vignette.
        gradient: switch (severity) {
          Severity.informational => RadialGradient(
            center: const Alignment(0, -0.8),
            radius: 1.4,
            colors: [
              surface.inkHi.withValues(alpha: surface.isDark ? 0.04 : 0.0),
              surface.inkHi.withValues(alpha: 0.0),
            ],
          ),
          Severity.actionRequired => RadialGradient(
            center: const Alignment(0, -0.6),
            radius: 0.95,
            colors: [
              surface.inkHi.withValues(alpha: surface.isDark ? 0.05 : 0.0),
              surface.inkHi.withValues(alpha: 0.0),
            ],
          ),
          Severity.blocking => RadialGradient(
            center: const Alignment(0, -0.35),
            radius: 0.7,
            colors: [
              surface.inkHi.withValues(alpha: surface.isDark ? 0.06 : 0.0),
              surface.inkHi.withValues(alpha: 0.0),
            ],
          ),
        },
      ),
      foregroundDecoration: severity == Severity.blocking
          // The heavy vignette that carries the weight `ground.0` would have.
          ? const BoxDecoration(gradient: Scrims.vignette)
          : null,
      child: PillAccentScope(
        screenName: 'BlockingInterstitial(${severity.name})',
        child: ContentColumn(
          // SCROLLS WHEN IT MUST, CENTRED WHEN IT FITS (M11-D bilingual QA). A
          // fixed centred column overflowed SF-09 by 975 px at 200% text — in
          // English and French alike — leaving its routes unreachable, on a
          // surface whose whole job is to state the routes. When the content fits
          // it is laid out exactly as before; when it does not, it scrolls.
          child: LayoutBuilder(
            builder: (context, constraints) => SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: Align(child: _content(accent, surface)),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _content(Color accent, Surface surface) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      // A 32pt glyph: outline at severities 1 and 2, **filled** at 3.
      // The fill is one of the three non-colour signals that carry the
      // step up in gravity, so the caller passes the filled variant of
      // the glyph at severity 3 — asserted in the constructor rather
      // than left to review.
      Icon(glyph, size: 32, color: accent),
      const SizedBox(height: Space.s4),

      // A hairline in the severity accent. A *real* edge beneath the
      // glyph, not a box drawn around the content.
      Container(width: 48, height: 1, color: accent),
      const SizedBox(height: Space.s6),

      if (severity == Severity.informational)
        TwinninText.title(headline)
      else
        TwinninText.displayM(headline),

      SizedBox(height: surface.passageAir / 2),
      TwinninText.bodyL(body, ink: InkLevel.mid),

      if (routes.isNotEmpty) ...[
        const SizedBox(height: Space.s14),
        for (var i = 0; i < routes.length; i++) ...[
          if (i > 0) const SizedBox(height: Space.s3),
          Pill(
            label: routes[i].label,
            onPressed: routes[i].onSelected,
            expand: true,
            // Only the first route may be the accent fill, and only when
            // there is a route at all. Rule 2 permits exactly one.
            emphasis: i == 0 ? PillEmphasis.filled : PillEmphasis.outlined,
          ),
        ],
      ],

      if (footnote != null) ...[
        const SizedBox(height: Space.s6),
        TwinninText.caption(footnote!, ink: InkLevel.lo),
      ],
    ],
  );
}
