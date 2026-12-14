/// CHEMISTRY FIELD (owner's brief "Unique Living Background System", 2026-12-06) — the BACKGROUND layer of the main
/// screens: two personalities approaching each other. Obsidian and charcoal are the foundation; a muted ROSE field is
/// one person and a muted TEAL field the other; metallic GOLD appears only where the two fields meet. A very faint grain
/// gives the black some depth.
///
/// Rules this layer keeps (they are why it is a painter, not an image):
///   * **Background only.** Never text, a control, a logo, a name or any data — so nothing a person must read depends
///     on it, and it can be retuned without touching a layout. It ignores pointers and is excluded from semantics.
///   * **Low opacity.** Decorative fields stay faint; a screen that needs more contrast darkens LOCALLY (a scrim),
///     never by brightening the whole field.
///   * **One slow ambient motion per field** (a 16-second drift and a gentle breathing of the gold meeting point),
///     driven by ONE controller — never per row. Reduced motion renders the same composition, still. The safety
///     variant never moves.
///   * **No blur.** Glow is drawn as widening, fading strokes and radial gradients — a `MaskFilter` blur showed as
///     dark rectangles behind scrolling content on the emulator's Impeller renderer (2026-12-03).
///   * **No invented data.** A field may reflect a state the screen already knows (a game in progress, a connection),
///     never a score or a status the server did not report.
library;

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../tokens/colours.dart';

/// Which atmosphere a screen stands in.
enum ChemistryVariant {
  /// Chemistry Aurora: a rose ribbon from the upper left, a teal ribbon from the lower right, gold where they overlap.
  discover,

  /// Duo Stage: rose light from one side, teal from the other, a narrow vertical gold glow where they meet.
  play,

  /// Connection Constellation: faint gold nodes joined by curved, low-opacity threads.
  connections,

  /// Crystal Identity Field: a faceted champagne halo behind the header, faint rose and teal reflections at the edges.
  you,

  /// Path to Connection: two coloured paths that start far apart and move closer as onboarding progresses.
  onboarding,

  /// Protected Space: deep charcoal layers and soft champagne linework. Nothing romantic, and never animated.
  safety,

  /// The family's quietest member: the foundation, the grain and a soft top light.
  neutral,
}

/// What the field may reflect about the people on the screen — only what the screen already knows.
enum ChemistryLink {
  /// Nobody in particular; the ambient field.
  apart,

  /// A game is under way between the two: the gold meeting point is a little stronger.
  playing,

  /// The two are connected: the gold meeting point is complete.
  connected,
}

class TwinninChemistryBackground extends StatefulWidget {
  const TwinninChemistryBackground({
    required this.variant,
    this.intensity = 1,
    this.accent,
    this.motion,
    this.scrollProgress,
    this.progress = 0,
    this.link = ChemistryLink.apart,
    super.key,
  });

  /// Whether ambient motion may run at all. `flutter_test_config.dart` turns it off so `pumpAndSettle` and the
  /// goldens see the still composition; a dedicated test turns it back on to prove the drift and its reduced-motion
  /// fallback.
  static bool ambientMotion = true;

  final ChemistryVariant variant;

  /// 0..1.5 — how present the field is. 1 is the designed level; lower it behind dense content.
  final double intensity;

  /// Where the gold meeting point sits. Null uses the variant's own composition.
  final Alignment? accent;

  /// Null follows the platform (reduced motion = still). False forces the still composition.
  final bool? motion;

  /// 0..1, e.g. how far a story has been read. The fields lean a little closer as it rises.
  final ValueListenable<double>? scrollProgress;

  /// 0..1, onboarding only: how far along the path the person is. The two paths move closer as it rises.
  final double progress;

  final ChemistryLink link;

  @override
  State<TwinninChemistryBackground> createState() => _ChemistryState();
}

class _ChemistryState extends State<TwinninChemistryBackground>
    with SingleTickerProviderStateMixin {
  /// One controller for the whole field: a slow 16-second drift.
  late final AnimationController _drift = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 16),
  );

  bool get _moves {
    if (!TwinninChemistryBackground.ambientMotion) return false;
    // Safety never moves; Discover never drifts either (owner, 2026-12-09: "do not make the background animate
    // continuously") — it moves only with the reader, as a slight parallax tied to the scroll.
    if (widget.variant == ChemistryVariant.safety ||
        widget.variant == ChemistryVariant.discover) {
      return false;
    }
    return widget.motion ?? !MediaQuery.disableAnimationsOf(context);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(TwinninChemistryBackground old) {
    super.didUpdateWidget(old);
    _sync();
  }

  void _sync() {
    if (_moves) {
      if (!_drift.isAnimating) _drift.repeat();
    } else if (_drift.isAnimating) {
      _drift
        ..stop()
        ..value = 0;
    }
  }

  @override
  void dispose() {
    _drift.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final progress = widget.scrollProgress;
    return IgnorePointer(
      child: ExcludeSemantics(
        child: RepaintBoundary(
          child: CustomPaint(
            key: const ValueKey('chemistry-field'),
            size: Size.infinite,
            painter: ChemistryFieldPainter(
              variant: widget.variant,
              intensity: widget.intensity.clamp(0.0, 1.5),
              accent: widget.accent,
              progress: widget.progress.clamp(0.0, 1.0),
              link: widget.link,
              phase: _drift,
              scroll: progress,
              repaint: Listenable.merge([_drift, ?progress]),
            ),
          ),
        ),
      ),
    );
  }
}

/// The painter. Public so a test can paint every variant still and compare them.
class ChemistryFieldPainter extends CustomPainter {
  ChemistryFieldPainter({
    required this.variant,
    required this.intensity,
    required this.progress,
    required this.link,
    required this.phase,
    this.accent,
    this.scroll,
    super.repaint,
  });

  final ChemistryVariant variant;
  final double intensity;
  final Alignment? accent;
  final double progress;
  final ChemistryLink link;
  final Animation<double> phase;
  final ValueListenable<double>? scroll;

  // ------------------------------------------------------------------ the grain (seeded, so every frame is identical)
  static final Float32List _grainUnit = () {
    final r = math.Random(20261206);
    final out = Float32List(1400 * 2);
    for (var i = 0; i < out.length; i++) {
      out[i] = r.nextDouble();
    }
    return out;
  }();

  static void _grain(Canvas canvas, Size s, double alpha) {
    final half = _grainUnit.length ~/ 2;
    for (final (from, colour) in [
      (0, BrandGold.champagneSolid),
      (half, BrandGold.black),
    ]) {
      final pts = Float32List(half);
      for (var i = 0; i < half; i += 2) {
        pts[i] = _grainUnit[from + i] * s.width;
        pts[i + 1] = _grainUnit[from + i + 1] * s.height;
      }
      canvas.drawRawPoints(
        ui.PointMode.points,
        pts,
        Paint()
          ..strokeWidth = 1
          ..color = colour.withValues(alpha: alpha),
      );
    }
  }

  // ------------------------------------------------------------------ primitives
  double get _k => intensity;

  void _soft(
    Canvas canvas,
    Path path,
    Color colour,
    double strength, {
    double width = 1,
  }) {
    // A ribbon of light: wide and faint outside, narrow and brighter at the core. Never a blur.
    for (final (w, a) in const [
      (90.0, 0.025),
      (56.0, 0.04),
      (30.0, 0.06),
      (14.0, 0.09),
      (5.0, 0.16),
    ]) {
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = w * width
          ..strokeCap = StrokeCap.round
          ..color = colour.withValues(
            alpha: (a * strength * _k).clamp(0.0, 1.0),
          ),
      );
    }
  }

  void _thread(
    Canvas canvas,
    Path path,
    Color colour,
    double alpha, [
    double width = 1,
  ]) => canvas.drawPath(
    path,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..color = colour.withValues(alpha: (alpha * _k).clamp(0.0, 1.0)),
  );

  void _pool(
    Canvas canvas,
    Offset c,
    double radius,
    Color colour,
    double alpha,
  ) => canvas.drawCircle(
    c,
    radius,
    Paint()
      ..shader = RadialGradient(
        colors: [
          colour.withValues(alpha: (alpha * _k).clamp(0.0, 1.0)),
          colour.withValues(alpha: 0),
        ],
      ).createShader(Rect.fromCircle(center: c, radius: radius)),
  );

  static void _foundation(Canvas canvas, Size s, Color top, Color bottom) =>
      canvas.drawRect(
        Offset.zero & s,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [top, bottom],
          ).createShader(Offset.zero & s),
      );

  Offset _at(Size s, Alignment a) => a.alongSize(s);

  // ------------------------------------------------------------------ paint
  @override
  void paint(Canvas canvas, Size s) {
    if (s.isEmpty) return;
    final t = phase.value * 2 * math.pi;
    final drift = math.sin(t); // -1..1 over 16 s
    final breathe =
        0.85 +
        0.15 * (0.5 + 0.5 * math.sin(t * 2)); // the gold meeting point breathes
    final read = scroll?.value ?? 0;
    final w = s.width, h = s.height;

    switch (variant) {
      case ChemistryVariant.discover:
        _foundation(canvas, s, BrandGold.obsidian, const Color(0xFF0B0A0D));
        // The two fields lean a little closer the further a story has been read.
        final meet = _at(
          s,
          accent ?? Alignment(-0.1 + drift * 0.04, 0.05 - read * 0.1),
        );
        final approach = 0.06 * (1 - read);
        // Parallax: the field's forms drift a little with the reading.
        final lift = h * 0.04 * read;
        final rose = Path()
          ..moveTo(-w * 0.2, h * (0.02 + drift * 0.01))
          ..cubicTo(
            w * 0.15,
            h * 0.08,
            w * 0.05,
            meet.dy - h * 0.12,
            meet.dx - w * approach,
            meet.dy,
          );
        final teal = Path()
          ..moveTo(w * 1.2, h * (0.98 - drift * 0.01))
          ..cubicTo(
            w * 0.85,
            h * 0.92,
            w * 0.95,
            meet.dy + h * 0.12,
            meet.dx + w * approach,
            meet.dy,
          );
        _pool(
          canvas,
          Offset(-w * 0.1, h * 0.05),
          w * 0.9,
          BrandGold.roseDeep,
          0.45,
        );
        _pool(
          canvas,
          Offset(w * 1.1, h * 0.95),
          w * 0.9,
          BrandGold.tealDeep,
          0.45,
        );
        _soft(canvas, rose, BrandGold.rose, 1.7, width: 1.6);
        _soft(canvas, teal, BrandGold.teal, 1.7, width: 1.6);
        // THE WRAP (owner, 2026-12-09): rose runs down the left edge and teal up the right, so the two people's
        // light frames the story. It stays at the EDGES, behind the content; the photographs stay dominant.
        _soft(
          canvas,
          Path()
            ..moveTo(w * 0.42, -h * 0.02 - lift * 0.5)
            ..cubicTo(
              -w * 0.04,
              h * 0.10,
              -w * 0.06,
              h * 0.42,
              w * 0.06,
              h * 0.66 - lift,
            ),
          BrandGold.rose,
          1.35,
          width: 1.2,
        );
        _soft(
          canvas,
          Path()
            ..moveTo(w * 0.96, h * 0.30 - lift)
            ..cubicTo(
              w * 1.06,
              h * 0.58,
              w * 1.02,
              h * 0.88,
              w * 0.58,
              h * 1.02,
            ),
          BrandGold.teal,
          1.35,
          width: 1.2,
        );
        // A second, fainter strand beside each: an aurora, not a single line.
        _soft(
          canvas,
          rose.shift(Offset(w * 0.05, h * 0.03)),
          BrandGold.roseDeep,
          1.2,
          width: 2.2,
        );
        _soft(
          canvas,
          teal.shift(Offset(-w * 0.05, -h * 0.03)),
          BrandGold.tealDeep,
          1.2,
          width: 2.2,
        );
        // The Twinnin heart/crystal, barely there: two long champagne curves that lean together like the halves of
        // a heart and meet at the point where the fields do. Parallax: they drift a little with the reading.
        for (final side in const [-1.0, 1.0]) {
          _thread(
            canvas,
            Path()
              ..moveTo(w * (0.5 + side * 0.62), h * 0.22 - lift)
              ..cubicTo(
                w * (0.5 + side * 0.78),
                h * 0.48 - lift,
                w * (0.5 + side * 0.30),
                h * 0.60 - lift,
                meet.dx,
                meet.dy + h * 0.30 - lift,
              ),
            BrandGold.champagneSolid,
            0.05,
            1,
          );
        }
        // Metallic-gold micro accents: a few tiny points of light, fixed in place (seeded, never random per frame).
        for (final (x, y, r) in const [
          (0.18, 0.31, 1.3),
          (0.83, 0.17, 1.0),
          (0.72, 0.58, 1.2),
          (0.09, 0.74, 0.9),
          (0.56, 0.86, 1.1),
        ]) {
          final c = Offset(w * x, h * y - lift * 0.5);
          _pool(canvas, c, r * 7, BrandGold.brightGold, 0.10);
          canvas.drawCircle(
            c,
            r,
            Paint()..color = BrandGold.highlight.withValues(alpha: 0.35 * _k),
          );
        }
        // A thin metallic-gold light only where the fields overlap.
        _pool(canvas, meet, w * 0.28, BrandGold.brightGold, 0.10 * breathe);
        _thread(
          canvas,
          Path()
            ..moveTo(meet.dx - w * 0.12, meet.dy + h * 0.01)
            ..quadraticBezierTo(
              meet.dx,
              meet.dy - h * 0.012,
              meet.dx + w * 0.12,
              meet.dy + h * 0.01,
            ),
          BrandGold.brightGold,
          0.30 * breathe,
          1.1,
        );
        _grain(canvas, s, 0.035);

      case ChemistryVariant.play:
        _foundation(canvas, s, BrandGold.obsidian, BrandGold.charcoal);
        _pool(
          canvas,
          Offset(-w * 0.2, h * (0.34 + drift * 0.02)),
          w * 0.95,
          BrandGold.rose,
          0.17,
        );
        _pool(
          canvas,
          Offset(w * 1.2, h * (0.34 - drift * 0.02)),
          w * 0.95,
          BrandGold.teal,
          0.17,
        );
        // The narrow vertical gold glow where the two lights meet; stronger while a game is under way.
        final strength =
            switch (link) {
              ChemistryLink.apart => 0.07,
              ChemistryLink.playing => 0.12,
              ChemistryLink.connected => 0.15,
            } *
            breathe;
        final cx = _at(s, accent ?? Alignment.center).dx;
        final column = Rect.fromLTWH(cx - w * 0.16, 0, w * 0.32, h);
        canvas.drawRect(
          column,
          Paint()
            ..shader = LinearGradient(
              colors: [
                BrandGold.brightGold.withValues(alpha: 0),
                BrandGold.brightGold.withValues(
                  alpha: (strength * _k).clamp(0.0, 1.0),
                ),
                BrandGold.brightGold.withValues(alpha: 0),
              ],
            ).createShader(column),
        );
        // The stage floor: a low warm pool, so the game panels stand on something.
        _pool(canvas, Offset(cx, h * 1.05), w * 0.75, BrandGold.mid, 0.09);
        _grain(canvas, s, 0.03);

      case ChemistryVariant.connections:
        _foundation(canvas, s, BrandGold.obsidian, const Color(0xFF0C0B0E));
        _pool(
          canvas,
          Offset(-w * 0.15, h * 0.12),
          w * 0.7,
          BrandGold.roseDeep,
          0.3,
        );
        _pool(
          canvas,
          Offset(w * 1.15, h * 0.82),
          w * 0.7,
          BrandGold.tealDeep,
          0.3,
        );
        // Seeded nodes: relationship paths, not a network diagram — curved, few, and faint.
        final r = math.Random(7);
        final nodes = [
          for (var i = 0; i < 16; i++)
            Offset(
              w * (0.04 + r.nextDouble() * 0.92),
              h * (0.04 + r.nextDouble() * 0.92),
            ),
        ];
        // Each node reaches for its nearest neighbour: short local paths, never lines across the screen.
        final paired = <int>{};
        var drawn = 0;
        for (var i = 0; i < nodes.length; i++) {
          if (paired.contains(i)) continue;
          var best = -1;
          var bestD = double.infinity;
          for (var k = 0; k < nodes.length; k++) {
            if (k == i || paired.contains(k)) continue;
            final dd = (nodes[k] - nodes[i]).distance;
            if (dd < bestD) {
              bestD = dd;
              best = k;
            }
          }
          if (best < 0) break;
          paired
            ..add(i)
            ..add(best);
          final a = nodes[i], b = nodes[best];
          final mid = Offset(
            (a.dx + b.dx) / 2 + (b.dy - a.dy) * 0.3,
            (a.dy + b.dy) / 2 - (b.dx - a.dx) * 0.3,
          );
          final path = Path()
            ..moveTo(a.dx, a.dy)
            ..quadraticBezierTo(mid.dx, mid.dy, b.dx, b.dy);
          // Every third path is incomplete — it stops short, the way an unfinished connection does.
          if (drawn++ % 3 == 0) {
            final m = path.computeMetrics().first;
            _thread(
              canvas,
              m.extractPath(0, m.length * 0.6),
              BrandGold.champagneSolid,
              0.10,
              0.8,
            );
          } else {
            _thread(canvas, path, BrandGold.mid, 0.16, 0.9);
          }
        }
        for (final (i, n) in nodes.indexed) {
          // One slow shared twinkle across the field, never a per-row animation.
          final glow = 0.5 + 0.5 * math.sin(t + i * 0.8);
          _pool(canvas, n, 9, BrandGold.brightGold, 0.10 + 0.08 * glow);
          canvas.drawCircle(
            n,
            1.4,
            Paint()
              ..color = BrandGold.champagneSolid.withValues(alpha: 0.28 * _k),
          );
        }
        _grain(canvas, s, 0.03);

      case ChemistryVariant.you:
        _foundation(canvas, s, const Color(0xFF0B0A0C), BrandGold.obsidian);
        // Faint rose and teal reflections at the edges.
        _pool(
          canvas,
          Offset(-w * 0.12, h * 0.3),
          w * 0.55,
          BrandGold.rose,
          0.16,
        );
        _pool(
          canvas,
          Offset(w * 1.12, h * 0.36),
          w * 0.55,
          BrandGold.teal,
          0.16,
        );
        // The faceted halo behind the header: thin champagne crystal lines, turning very slowly.
        final c = _at(s, accent ?? const Alignment(0, -0.72));
        _pool(canvas, c, w * 0.5, BrandGold.champagneSolid, 0.07);
        final turn = drift * 0.03;
        for (final (ring, alpha) in const [
          (0.30, 0.12),
          (0.42, 0.08),
          (0.56, 0.05),
        ]) {
          final radius = w * ring;
          final facet = Path();
          for (var i = 0; i <= 8; i++) {
            final a = turn + i * math.pi / 4 + math.pi / 8;
            final p =
                c + Offset(math.cos(a) * radius, math.sin(a) * radius * 0.82);
            i == 0 ? facet.moveTo(p.dx, p.dy) : facet.lineTo(p.dx, p.dy);
          }
          _thread(canvas, facet, BrandGold.champagneSolid, alpha, 0.8);
        }
        for (var i = 0; i < 8; i += 2) {
          final a = turn + i * math.pi / 4 + math.pi / 8;
          final inner =
              c + Offset(math.cos(a) * w * 0.30, math.sin(a) * w * 0.30 * 0.82);
          final outer =
              c + Offset(math.cos(a) * w * 0.56, math.sin(a) * w * 0.56 * 0.82);
          _thread(
            canvas,
            Path()
              ..moveTo(inner.dx, inner.dy)
              ..lineTo(outer.dx, outer.dy),
            BrandGold.mid,
            0.07,
            0.8,
          );
        }
        _grain(canvas, s, 0.03);

      case ChemistryVariant.onboarding:
        _foundation(canvas, s, BrandGold.obsidian, BrandGold.charcoal);
        // Two paths come in from the side margins and sweep along the BOTTOM band, under the pinned action — never
        // behind the form's fields. Far apart at the start; nearly meeting by the end.
        final gap = ui.lerpDouble(0.42, 0.06, progress)!;
        final top = h * 0.955 + drift * h * 0.004;
        final roseEnd = Offset(w * (0.5 - gap / 2), top);
        final tealEnd = Offset(w * (0.5 + gap / 2), top);
        _soft(
          canvas,
          Path()
            ..moveTo(-w * 0.04, h * 0.72)
            ..cubicTo(
              w * 0.01,
              h * 0.88,
              roseEnd.dx - w * 0.16,
              top,
              roseEnd.dx,
              roseEnd.dy,
            ),
          BrandGold.rose,
          0.55,
          width: 0.5,
        );
        _soft(
          canvas,
          Path()
            ..moveTo(w * 1.04, h * 0.72)
            ..cubicTo(
              w * 0.99,
              h * 0.88,
              tealEnd.dx + w * 0.16,
              top,
              tealEnd.dx,
              tealEnd.dy,
            ),
          BrandGold.teal,
          0.55,
          width: 0.5,
        );
        // A thin gold path between them that fills in as onboarding progresses.
        if (progress > 0) {
          final between = Path()
            ..moveTo(roseEnd.dx, roseEnd.dy)
            ..lineTo(tealEnd.dx, tealEnd.dy);
          _thread(
            canvas,
            between,
            BrandGold.brightGold,
            0.12 + 0.3 * progress,
            1,
          );
          _pool(
            canvas,
            Offset(w / 2, top),
            w * 0.2,
            BrandGold.brightGold,
            0.06 * progress * breathe,
          );
        }
        _grain(canvas, s, 0.03);

      case ChemistryVariant.safety:
        // Deep charcoal tonal layers and a soft protective arc. Calm, still, nothing romantic.
        _foundation(canvas, s, BrandGold.obsidian, BrandGold.charcoal);
        _pool(
          canvas,
          Offset(w / 2, -h * 0.05),
          w * 0.9,
          BrandGold.charcoalHigh,
          0.9,
        );
        for (final (r, a) in const [(0.62, 0.10), (0.70, 0.06)]) {
          _thread(
            canvas,
            Path()..addArc(
              Rect.fromCircle(center: Offset(w / 2, h * 0.02), radius: w * r),
              math.pi * 0.12,
              math.pi * 0.76,
            ),
            BrandGold.champagneSolid,
            a,
            0.9,
          );
        }
        _grain(canvas, s, 0.025);

      case ChemistryVariant.neutral:
        _foundation(canvas, s, BrandGold.obsidian, BrandGold.charcoal);
        _pool(
          canvas,
          Offset(w / 2, -h * 0.1),
          w * 0.9,
          BrandGold.champagneSolid,
          0.04,
        );
        _grain(canvas, s, 0.03);
    }
  }

  @override
  bool shouldRepaint(ChemistryFieldPainter old) =>
      old.variant != variant ||
      old.intensity != intensity ||
      old.accent != accent ||
      old.progress != progress ||
      old.link != link ||
      old.phase != phase ||
      old.scroll != scroll;
}

/// A photo that has not arrived yet (Discover's loading state): a dark charcoal frame the shape of the final photo, a
/// faint image-frame texture and a very slow champagne shimmer — never a bright grey block, never a spinner (we cannot
/// know how long it will take). Still under reduced motion.
class PhotoSkeleton extends StatefulWidget {
  const PhotoSkeleton({this.radius = 0, super.key});

  /// Match the final photo's corners.
  final double radius;

  @override
  State<PhotoSkeleton> createState() => _PhotoSkeletonState();
}

class _PhotoSkeletonState extends State<PhotoSkeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _shimmer = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2200),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final moves =
        TwinninChemistryBackground.ambientMotion &&
        !MediaQuery.disableAnimationsOf(context);
    if (moves && !_shimmer.isAnimating) {
      _shimmer.repeat();
    } else if (!moves) {
      _shimmer
        ..stop()
        ..value = 0.5;
    }
  }

  @override
  void dispose() {
    _shimmer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: ClipRRect(
      key: const ValueKey('photo-skeleton'),
      borderRadius: BorderRadius.circular(widget.radius),
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size.infinite,
          painter: _SkeletonPainter(_shimmer),
        ),
      ),
    ),
  );
}

class _SkeletonPainter extends CustomPainter {
  _SkeletonPainter(this.shimmer) : super(repaint: shimmer);

  final Animation<double> shimmer;

  @override
  void paint(Canvas canvas, Size s) {
    if (s.isEmpty) return;
    final rect = Offset.zero & s;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            BrandGold.charcoalHigh,
            BrandGold.charcoal,
            BrandGold.obsidian,
          ],
        ).createShader(rect),
    );
    _facets(canvas, s, 0.035);
    // The image-frame texture: a faint inner frame and a soft vignette.
    canvas.drawRect(
      rect.deflate(14),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = BrandGold.champagneSolid.withValues(alpha: 0.05),
    );
    // The slow shimmer: a narrow, diagonal champagne band at very low opacity.
    final x = -s.width + shimmer.value * s.width * 3;
    final band = Rect.fromLTWH(x - s.width * 0.4, 0, s.width * 0.8, s.height);
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            BrandGold.champagneSolid.withValues(alpha: 0),
            BrandGold.champagneSolid.withValues(alpha: 0.055),
            BrandGold.champagneSolid.withValues(alpha: 0),
          ],
        ).createShader(band),
    );
  }

  @override
  bool shouldRepaint(_SkeletonPainter old) => old.shimmer != shimmer;
}

/// The faceted texture shared by the skeleton and the unavailable photo: a few large, quiet planes, like light on cut
/// stone — never a pattern that competes with what will stand there.
void _facets(Canvas canvas, Size s, double alpha) {
  final w = s.width, h = s.height;
  final paint = Paint()
    ..color = BrandGold.champagneSolid.withValues(alpha: alpha);
  for (final f in const [
    [0.0, 0.0, 0.62, 0.0, 0.0, 0.38],
    [1.0, 0.18, 1.0, 0.64, 0.58, 0.42],
    [0.0, 0.7, 0.46, 1.0, 0.0, 1.0],
  ]) {
    canvas.drawPath(
      Path()
        ..moveTo(f[0] * w, f[1] * h)
        ..lineTo(f[2] * w, f[3] * h)
        ..lineTo(f[4] * w, f[5] * h)
        ..close(),
      paint,
    );
  }
}

/// A photo that exists but cannot be shown (an expired or failed link): a dark faceted field and a neutral silhouette —
/// never a bright grey block, never a broken glyph, never an error detail.
class PhotoUnavailable extends StatelessWidget {
  const PhotoUnavailable({super.key});

  @override
  Widget build(BuildContext context) => const ExcludeSemantics(
    child: RepaintBoundary(
      child: CustomPaint(
        key: ValueKey('photo-unavailable'),
        size: Size.infinite,
        painter: _UnavailablePainter(),
      ),
    ),
  );
}

class _UnavailablePainter extends CustomPainter {
  const _UnavailablePainter();

  @override
  void paint(Canvas canvas, Size s) {
    if (s.isEmpty) return;
    final rect = Offset.zero & s;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            BrandGold.charcoalHigh,
            BrandGold.charcoal,
            BrandGold.obsidian,
          ],
        ).createShader(rect),
    );
    _facets(canvas, s, 0.04);
    // The silhouette: a head and shoulders, centred a little high, in faint champagne.
    final c = Offset(s.width / 2, s.height * 0.38);
    final r = s.shortestSide * 0.13;
    final ink = Paint()
      ..color = BrandGold.champagneSolid.withValues(alpha: 0.09);
    canvas.drawCircle(c, r, ink);
    canvas.drawPath(
      Path()
        ..moveTo(c.dx - r * 2.3, c.dy + r * 3.4)
        ..quadraticBezierTo(
          c.dx - r * 2.2,
          c.dy + r * 1.4,
          c.dx,
          c.dy + r * 1.35,
        )
        ..quadraticBezierTo(
          c.dx + r * 2.2,
          c.dy + r * 1.4,
          c.dx + r * 2.3,
          c.dy + r * 3.4,
        )
        ..close(),
      ink,
    );
  }

  @override
  bool shouldRepaint(_UnavailablePainter old) => false;
}
