/// CHEMISTRY THEATRE backdrops (owner's design spec, 2026-12-05, §2.4 and §5.2).
///
/// The BACKGROUND layer of a screen, and nothing else: abstract light — rose and teal ribbons for two people, gold
/// trails, contour lines, a stage. **Painted, never an image, and never carrying text, a button, a logo, a name or any
/// data** — so the artwork can be replaced without touching layout, and nothing a person must read depends on it.
///
/// Glow is drawn as widening, fading strokes, never a `MaskFilter` blur (a blur showed as dark rectangles behind
/// scrolling content on the emulator's Impeller renderer, 2026-12-03). Every scene is static: motion, where a screen
/// has any, belongs to the foreground and honours reduced motion.
library;

import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../tokens/colours.dart';

/// Which backdrop a screen stands on.
enum TheatreScene {
  /// Welcome: a rose ribbon and a teal ribbon that nearly meet behind the logo.
  paths,

  /// Country/region: faint map-like contour lines (no real map, no marker).
  contours,

  /// Sign-in methods: a narrow vertical opening of light, rose and teal at the edges.
  opening,

  /// Phone number: one large crystal facet with a soft gold edge.
  facet,

  /// OTP: six faint gold points joined by a line ([TheatreBackdrop.lit] of them lit).
  points,

  /// Age: a quiet protective gold arc.
  arc,

  /// Build your story: a thin gold trail with three stops.
  trail,

  /// Your Scenes: a very faint film strip.
  filmstrip,

  /// Choose your moments: faint, low-contrast quotation marks.
  quotes,

  /// The Play hub: a stage, rose light from one side and teal from the other.
  stage,

  /// Mutual spark / chemistry reveal: the two ribbons MEET at the centre in gold.
  meet,

  /// Chat: extremely faint intertwined lines, kept away from the messages' middle.
  intertwined,

  /// Safety and help: black to charcoal, nothing romantic.
  calm,
}

class TheatreBackdrop extends StatelessWidget {
  const TheatreBackdrop(this.scene, {this.lit = 0, super.key});

  final TheatreScene scene;

  /// [TheatreScene.points] only: how many of the six points are lit (one per digit entered).
  final int lit;

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: ExcludeSemantics(
      child: CustomPaint(
        painter: _TheatrePainter(scene, lit),
        size: Size.infinite,
      ),
    ),
  );
}

class _TheatrePainter extends CustomPainter {
  const _TheatrePainter(this.scene, this.lit);

  final TheatreScene scene;
  final int lit;

  // ---------------------------------------------------------------- primitives
  static void _glow(
    Canvas canvas,
    Path path,
    Color colour, {
    double core = 1.4,
    double strength = 1,
  }) {
    for (final (width, a) in const [(26.0, 0.06), (16.0, 0.12), (9.0, 0.22), (5.0, 0.38)]) {
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = width
          ..strokeCap = StrokeCap.round
          ..color = colour.withValues(alpha: a * strength),
      );
    }
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = core
        ..strokeCap = StrokeCap.round
        ..color = colour.withValues(alpha: 0.85 * strength),
    );
  }

  static void _line(Canvas canvas, Path path, Color colour, double alpha, [double width = 1]) =>
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = width
          ..color = colour.withValues(alpha: alpha),
      );

  static void _vertical(Canvas canvas, Size s, Color top, Color bottom) => canvas.drawRect(
    Offset.zero & s,
    Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [top, bottom],
      ).createShader(Offset.zero & s),
  );

  static void _pool(Canvas canvas, Size s, Offset centre, double radius, Color colour, double alpha) =>
      canvas.drawCircle(
        centre,
        radius,
        Paint()
          ..shader = RadialGradient(
            colors: [colour.withValues(alpha: alpha), colour.withValues(alpha: 0)],
          ).createShader(Rect.fromCircle(center: centre, radius: radius)),
      );

  /// One flowing ribbon from an edge toward [to]: three strands, the first bright.
  static void _ribbon(Canvas canvas, Size s, {required bool fromLeft, required Offset to, required Color colour,
      required Color deep, double reach = 1}) {
    final w = s.width, h = s.height;
    for (var i = 0; i < 3; i++) {
      final dy = (i - 1) * h * 0.022;
      final start = Offset(fromLeft ? -w * 0.1 : w * 1.1, h * (0.18 + i * 0.05));
      final end = Offset(to.dx + (fromLeft ? -1 : 1) * w * 0.04 * (1 - reach) , to.dy + dy);
      final path = Path()
        ..moveTo(start.dx, start.dy)
        ..cubicTo(
          fromLeft ? w * 0.18 : w * 0.82, h * (0.05 + i * 0.04),
          fromLeft ? w * 0.18 : w * 0.82, end.dy + h * 0.12,
          end.dx, end.dy,
        );
      if (i == 0) {
        _glow(canvas, path, colour, strength: 0.9);
      } else {
        _line(canvas, path, i == 1 ? colour : deep, 0.35, 1);
      }
    }
  }

  // ---------------------------------------------------------------- scenes
  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width, h = s.height;
    canvas.drawRect(Offset.zero & s, Paint()..color = BrandGold.obsidian);
    switch (scene) {
      case TheatreScene.paths:
        final meet = Offset(w * 0.5, h * 0.26);
        _ribbon(canvas, s, fromLeft: true, to: meet.translate(-w * 0.06, 0), colour: BrandGold.rose,
            deep: BrandGold.roseDeep, reach: 0.6);
        _ribbon(canvas, s, fromLeft: false, to: meet.translate(w * 0.06, 0), colour: BrandGold.teal,
            deep: BrandGold.tealDeep, reach: 0.6);
        _pool(canvas, s, meet, w * 0.32, BrandGold.mid, 0.10);
        // Fine metallic-gold highlights low across the stage.
        final gold = Path()
          ..moveTo(0, h * 0.9)
          ..cubicTo(w * 0.3, h * 0.84, w * 0.7, h * 0.96, w, h * 0.88);
        _glow(canvas, gold, BrandGold.mid, core: 1, strength: 0.45);

      case TheatreScene.contours:
        _vertical(canvas, s, BrandGold.charcoal, BrandGold.obsidian);
        for (var i = 0; i < 9; i++) {
          final cx = w * 0.78, cy = h * 0.22;
          final rx = w * (0.12 + i * 0.09), ry = h * (0.06 + i * 0.045);
          final path = Path();
          for (var t = 0.0; t <= math.pi * 2 + 0.01; t += math.pi / 36) {
            final wobble = 1 + 0.06 * math.sin(t * 3 + i);
            final p = Offset(cx + rx * wobble * math.cos(t), cy + ry * wobble * math.sin(t));
            t == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
          }
          _line(canvas, path, BrandGold.champagneSolid, 0.05 - i * 0.003);
        }

      case TheatreScene.opening:
        final slit = Rect.fromCenter(center: Offset(w / 2, h * 0.32), width: w * 0.16, height: h * 0.7);
        canvas.drawRect(
          slit,
          Paint()
            ..shader = RadialGradient(
              radius: 0.9,
              colors: [BrandGold.champagneSolid.withValues(alpha: 0.10), BrandGold.champagneSolid.withValues(alpha: 0)],
            ).createShader(slit),
        );
        _pool(canvas, s, Offset(-w * 0.1, h * 0.55), w * 0.6, BrandGold.rose, 0.10);
        _pool(canvas, s, Offset(w * 1.1, h * 0.45), w * 0.6, BrandGold.teal, 0.10);

      case TheatreScene.facet:
        final facet = Path()
          ..moveTo(w * 0.55, -h * 0.05)
          ..lineTo(w * 1.15, h * 0.18)
          ..lineTo(w * 0.92, h * 0.52)
          ..lineTo(w * 0.38, h * 0.30)
          ..close();
        canvas.drawPath(
          facet,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [BrandGold.charcoalHigh.withValues(alpha: 0.8), BrandGold.obsidian.withValues(alpha: 0)],
            ).createShader(Offset.zero & s),
        );
        _glow(canvas, Path()..moveTo(w * 0.38, h * 0.30)..lineTo(w * 0.92, h * 0.52), BrandGold.mid,
            core: 1, strength: 0.35);

      case TheatreScene.points:
        final y = h * 0.2;
        final pts = [for (var i = 0; i < 6; i++) Offset(w * (0.15 + i * 0.14), y + (i.isEven ? 0 : h * 0.025))];
        final line = Path()..moveTo(pts.first.dx, pts.first.dy);
        for (final p in pts.skip(1)) {
          line.lineTo(p.dx, p.dy);
        }
        _line(canvas, line, BrandGold.mid, 0.16);
        for (var i = 0; i < 6; i++) {
          final on = i < lit;
          if (on) _pool(canvas, s, pts[i], 18, BrandGold.brightGold, 0.35);
          canvas.drawCircle(pts[i], on ? 3 : 2, Paint()..color = BrandGold.brightGold.withValues(alpha: on ? 0.95 : 0.25));
        }

      case TheatreScene.arc:
        _vertical(canvas, s, BrandGold.obsidian, BrandGold.charcoal);
        final arc = Path()
          ..addArc(Rect.fromCircle(center: Offset(w / 2, h * 0.62), radius: w * 0.72), math.pi * 1.12, math.pi * 0.76);
        _glow(canvas, arc, BrandGold.mid, core: 1, strength: 0.35);

      case TheatreScene.trail:
        // In the left MARGIN, never under text: a hairline trail with three quiet stops.
        final x = w * 0.022;
        _line(canvas, Path()..moveTo(x, h * 0.12)..lineTo(x, h * 0.9), BrandGold.mid, 0.35, 1);
        for (final f in const [0.38, 0.56, 0.74]) {
          _pool(canvas, s, Offset(x, h * f), 10, BrandGold.brightGold, 0.3);
          canvas.drawCircle(Offset(x, h * f), 2.2, Paint()..color = BrandGold.brightGold);
        }

      case TheatreScene.filmstrip:
        for (final x in [w * 0.03, w * 0.97]) {
          for (var y = h * 0.02; y < h; y += 22) {
            canvas.drawRRect(
              RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(x, y), width: 7, height: 10), const Radius.circular(2)),
              Paint()..color = BrandGold.champagneSolid.withValues(alpha: 0.04),
            );
          }
        }

      case TheatreScene.quotes:
        _vertical(canvas, s, BrandGold.charcoal, BrandGold.obsidian);
        final tp = TextPainter(
          text: TextSpan(
            // A glyph as ARTWORK (never content): an outsized quotation mark at 4% gold.
            text: '“',
            style: TextStyle(fontSize: w * 0.9, color: BrandGold.mid.withValues(alpha: 0.04), height: 1),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, Offset(-w * 0.08, -h * 0.04));

      case TheatreScene.stage:
        _pool(canvas, s, Offset(-w * 0.15, h * 0.35), w * 0.8, BrandGold.rose, 0.16);
        _pool(canvas, s, Offset(w * 1.15, h * 0.35), w * 0.8, BrandGold.teal, 0.16);
        _pool(canvas, s, Offset(w / 2, h * 1.02), w * 0.7, BrandGold.mid, 0.10);

      case TheatreScene.meet:
        // The ribbons meet BETWEEN the two people (near the top), clear of the words below.
        final c = Offset(w * 0.5, h * 0.18);
        _ribbon(canvas, s, fromLeft: true, to: c, colour: BrandGold.rose, deep: BrandGold.roseDeep);
        _ribbon(canvas, s, fromLeft: false, to: c, colour: BrandGold.teal, deep: BrandGold.tealDeep);
        _pool(canvas, s, c, w * 0.42, BrandGold.brightGold, 0.18);

      case TheatreScene.intertwined:
        _vertical(canvas, s, BrandGold.charcoal, BrandGold.obsidian);
        for (var i = 0; i < 2; i++) {
          final path = Path()..moveTo(-w * 0.1, h * (0.1 + i * 0.03));
          path.cubicTo(w * 0.3, h * (0.0 + i * 0.06), w * 0.6, h * (0.2 - i * 0.05), w * 1.1, h * (0.08 + i * 0.04));
          _line(canvas, path, i == 0 ? BrandGold.rose : BrandGold.teal, 0.10);
        }

      case TheatreScene.calm:
        _vertical(canvas, s, BrandGold.obsidian, BrandGold.charcoal);
    }
  }

  @override
  bool shouldRepaint(covariant _TheatrePainter old) => old.scene != scene || old.lit != lit;
}
