import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

/// Which flag. The two are **objects**, not two values of one object: they
/// differ by silhouette first, by glyph second, and by colour last
/// (D-M4-03 / D-M2-18, mandatory).
///
/// Red and green is the worst possible pair for colour-vision deficiency, so
/// the shapes carry the meaning on their own and the game stays playable with
/// every colour removed.
enum FlagKind {
  /// A **swallowtail**: the fly edge is cut back to a deep V. Narrower, sharper,
  /// and it reads as a notch at any size.
  red,

  /// A **square banner**: a full rectangular fly with a straight edge. Broader
  /// and blunter, and it reads as a solid block.
  green,
}

/// The cloth, as geometry.
///
/// A flag is not a rectangle with a wave applied to it. It is a sheet attached
/// along one edge to a pole, and everything else about it follows from that:
/// the attached edge cannot move, the free edge moves most, and the travelling
/// wave arrives at the fly later than it leaves the hoist. Drag and release
/// change the SHAPE of that sheet rather than playing an animation beside it.
///
/// The model is a one-dimensional travelling wave along the hoist-to-fly axis,
/// evaluated per column, with three things layered on it:
///
///   * **Attachment.** Amplitude is zero at the pole and grows along the fly.
///     Nothing else produces the look of cloth that is held at one end.
///   * **Inertia.** The wave's phase lags behind the hand. Cloth arrives after
///     the thing carrying it, and a flag whose fabric moves in lockstep with
///     the finger reads as a decal.
///   * **Weight.** Gravity sags the free corner, and the sag decreases as the
///     cloth is pulled taut by speed.
class Cloth {
  const Cloth({
    required this.kind,
    required this.rect,
    required this.phase,
    required this.lift,
    required this.speed,
    required this.slack,
    required this.front,
    required this.frontForce,
  });

  final FlagKind kind;

  /// The cloth's bounding box, pole at [rect].left.
  final Rect rect;

  /// The travelling wave's phase, in radians. Advanced by the stage's clock.
  final double phase;

  /// 0 resting at the base, 1 planted in the scenario. Lifts the hoist and
  /// opens the cloth out: a flag at rest hangs, a flag in the air flies.
  final double lift;

  /// How fast the hand is moving, 0–1. Pulls the cloth taut, deepens the trail
  /// and increases the lag, which is what makes a throw read as a throw.
  final double speed;

  /// How loosely the cloth is hanging, 0–1. One at rest and on the settle,
  /// falling toward zero while it flies.
  final double slack;

  /// **THE TENSION FRONT**, as a position along the hoist-to-fly axis.
  ///
  /// When the pole is accelerated — picked up, thrown, planted — the force does
  /// not reach the whole sheet at once. It enters at the attachment and travels
  /// outward, and the fly only moves when it arrives. This is that arrival,
  /// running from 0 at the hoist to past 1 when it has left the free edge.
  ///
  /// It is the difference between cloth and a panel: a panel adopts its new
  /// shape everywhere on the same frame.
  final double front;

  /// How hard the front hit, 0–1, decaying as it travels.
  final double frontForce;

  /// Where the pole is, and how long.
  Offset get poleTop => Offset(rect.left, rect.top);
  Offset get poleBottom => Offset(rect.left, rect.bottom + rect.height * 0.55);

  /// The cloth's vertical displacement at [t] along the hoist-to-fly axis,
  /// 0 at the pole and 1 at the fly, for the row at [v] (0 top, 1 bottom).
  ///
  /// Four things are summed, and each is one of the cues that says cloth:
  /// the **hold** at the attachment, the **ambient** wave, the **tension
  /// front** travelling out from the pole, and **gravity** on the free end.
  double wave(double t, double v) {
    final h = rect.height;
    return (_ambient(t, v) + _tension(t) + _gravity(t, v)) * h;
  }

  /// **1 · THE HOIST CONSTRAINT.** How much of the sheet is free to move at
  /// [t], from nothing at the pole to everything at the fly.
  ///
  /// Cubed rather than squared: the first third of the cloth is now almost
  /// still, which is what an edge gripped along its whole length looks like.
  /// The attachment itself contributes exactly zero at `t == 0`, so the cloth
  /// cannot appear to slide up or down the pole however hard it is thrown.
  double _hold(double t) => t * t * t;

  /// The room's air, always present. Two waves that do not share a period:
  /// one sine is a ribbon.
  double _ambient(double t, double v) {
    final hold = _hold(t);
    // The wave LAGS along its own length — the crest leaves the pole first and
    // reaches the fly later.
    final lag = phase - t * (2.6 + 1.4 * speed);
    final amplitude = (0.085 + 0.06 * slack) * hold;
    return math.sin(lag) * amplitude +
        math.sin(lag * 2.3 + v * 1.7) * amplitude * 0.34;
  }

  /// **2 · TENSION PROPAGATION, and 3 · THE LEADING/TRAILING DISTINCTION.**
  ///
  /// A narrow crest centred on [front], so the cloth bulges where the force
  /// has reached and nowhere else yet. Behind the front the sheet has already
  /// taken the force and is **oscillating back**, with the decay slower
  /// further out — which is what makes the fly overshoot and settle last while
  /// the hoist is already still.
  double _tension(double t) {
    if (frontForce <= 0.001) return 0;
    // The crest itself: a narrow bump that is somewhere along the sheet, not
    // everywhere on it.
    final d = (t - front) / 0.26;
    final crest = math.exp(-d * d) * _hold(t);

    // Behind it, the ringing. Only where the front has already passed, and it
    // rings longer the further from the attachment it is: the hoist is damped
    // by being held, the fly is damped by nothing.
    var ring = 0.0;
    if (front > t) {
      final since = front - t;
      final damping = math.exp(-since * (7.0 - 4.2 * t));
      ring = math.sin(since * 11.0) * damping * _hold(t) * 0.55;
    }
    return (crest + ring) * frontForce * 0.42;
  }

  /// **4 · WEIGHT.** The free corner falls, and speed pulls it out straight.
  /// The bottom of the cloth hangs further than the top, and the fly hangs
  /// further than the hoist — gravity acts on what is not being held.
  double _gravity(double t, double v) =>
      0.30 * _hold(t) * slack * (1 - 0.75 * speed) * (0.35 + 0.65 * v);

  /// The outline, walked along the top edge out to the fly and back along the
  /// bottom. The fly edge is where the two kinds differ.
  Path outline() {
    final path = Path();
    const steps = 22;
    final top = <Offset>[];
    final bottom = <Offset>[];
    for (var i = 0; i <= steps; i++) {
      final t = i / steps;
      final x = rect.left + rect.width * t;
      top.add(Offset(x, rect.top + wave(t, 0)));
      bottom.add(Offset(x, rect.bottom + wave(t, 1)));
    }

    path.moveTo(top.first.dx, top.first.dy);
    for (final p in top.skip(1)) {
      path.lineTo(p.dx, p.dy);
    }

    // THE FLY EDGE — the silhouette difference, and it survives greyscale.
    switch (kind) {
      case FlagKind.red:
        // Swallowtail: cut back to a deep V between the two tails.
        final notch = Offset(
          rect.left + rect.width * 0.62,
          (top.last.dy + bottom.last.dy) / 2,
        );
        path.lineTo(notch.dx, notch.dy);
        path.lineTo(bottom.last.dx, bottom.last.dy);
      case FlagKind.green:
        // Square banner: straight across.
        path.lineTo(bottom.last.dx, bottom.last.dy);
    }

    for (final p in bottom.reversed.skip(1)) {
      path.lineTo(p.dx, p.dy);
    }
    path.close();
    return path;
  }

  /// Where the cloth turns away from the light.
  ///
  /// **4 · FOLD HIERARCHY.** Not a comb of identical sine waves. Two DOMINANT
  /// folds carry the current state — one on the ambient crest, one riding the
  /// tension front while it is travelling — and three secondary folds answer
  /// around them at a fraction of the depth. Their spacing is driven by what
  /// the cloth is doing: tension pulls them apart, slack lets them crowd.
  ///
  /// A fold is the place where the surface normal has turned, so each carries
  /// the sign of that turn and the painter puts the highlight on the side
  /// facing the lamp. That is what keeps the lighting attached to the shape
  /// instead of becoming decorative stripes.
  List<({Path path, double turn, double weight})> folds() {
    final out = <({Path path, double turn, double weight})>[];

    // Where the ambient crest currently is, as a position along the sheet.
    final crestAt = (((phase % (math.pi * 2)) / (math.pi * 2)) * 0.8 + 0.15)
        .clamp(0.1, 0.95);
    // Tension spreads the folds; slack lets them gather.
    final spread = 0.10 + 0.07 * speed + 0.05 * frontForce;

    final dominant = <({double at, double weight})>[
      (at: crestAt, weight: 1.0),
      if (frontForce > 0.02 && front < 1.1)
        (at: front.clamp(0.12, 0.96), weight: 0.8 + 0.2 * frontForce),
    ];

    for (final d in dominant) {
      out.add(_fold(d.at, d.weight));
      // The secondaries answer either side of their parent, shallower and
      // closer in. Cloth folds in families, not in rows.
      out.add(_fold((d.at - spread).clamp(0.08, 0.97), d.weight * 0.45));
      out.add(_fold((d.at + spread).clamp(0.08, 0.97), d.weight * 0.38));
    }
    return out;
  }

  ({Path path, double turn, double weight}) _fold(double at, double weight) {
    // The surface turn here is the wave's own slope, sampled rather than
    // assumed: steeper slope, deeper fold, and the sign says which way the
    // surface faces.
    // A REAL DERIVATIVE, divided by the span it was measured over. Without
    // that division the number is a difference rather than a slope: tiny
    // whatever the cloth is doing, so every fold draws at its floor value —
    // which is exactly how the first device pass came out, a smooth sheet
    // with no folds visible at normal size.
    const eps = 0.03;
    final slope =
        (wave(math.min(1, at + eps), 0.5) - wave(math.max(0, at - eps), 0.5)) /
        (2 * eps * rect.height);
    final path = Path();
    for (var i = 0; i <= 12; i++) {
      final v = i / 12;
      // A fold is not vertical: it leans with the sheet it is in.
      final t = (at + math.sin(phase * 0.7 + v * 2.2) * 0.02 + v * slope * 0.12)
          .clamp(0.0, 1.0);
      final x = rect.left + rect.width * t;
      final y = rect.top + rect.height * v + wave(t, v);
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    return (path: path, turn: slope, weight: weight);
  }
}

/// The flag's material colours.
///
/// **Game-material tokens, not semantic state** (M7 G2 decision 3). They are
/// the colour of a physical object and carry no verdict: `state.danger` and
/// `state.success` are forbidden here, because disagreement on a game surface
/// is not an error (rule 36) and a flag is not a validation result.
///
/// They are also deliberately desaturated toward the Nocturne ground rather
/// than being signal red and signal green — a flag lit by one theatre lamp is
/// not a traffic light, and the stage has exactly one accent, which is not
/// either of these (rule 22).
abstract final class FlagMaterials {
  /// Deep madder, the colour of dyed cloth under a warm lamp.
  static const redCloth = Color(0xFF9E3B3B);
  static const redShade = Color(0xFF5A2020);

  /// Verdigris, the same dye depth on the other side of the wheel.
  static const greenCloth = Color(0xFF3E7A5C);
  static const greenShade = Color(0xFF1E4232);

  static Color cloth(FlagKind kind) =>
      kind == FlagKind.red ? redCloth : greenCloth;
  static Color shade(FlagKind kind) =>
      kind == FlagKind.red ? redShade : greenShade;
}

/// Paints one flag: pole, cloth, folds, light and contact.
class ClothPainter {
  const ClothPainter({required this.cloth, required this.light});

  final Cloth cloth;

  /// The stage light, 0–1.
  final double light;

  void paint(Canvas canvas, {required bool silhouette}) {
    _pole(canvas, silhouette);

    final outline = cloth.outline();
    final kind = cloth.kind;
    final base = silhouette
        ? const Color(0xFF8A8A8A)
        : FlagMaterials.cloth(kind);
    final shade = silhouette
        ? const Color(0xFF3A3A3A)
        : FlagMaterials.shade(kind);

    // THE BODY, lit from the upper left — the same lamp the scenario has.
    canvas.drawPath(
      outline,
      Paint()
        ..shader = ui.Gradient.linear(
          cloth.rect.topLeft,
          cloth.rect.bottomRight,
          [
            Color.lerp(base, const Color(0xFFFFFFFF), 0.16 * light)!,
            base,
            shade,
          ],
          const [0.0, 0.45, 1.0],
        ),
    );

    canvas.save();
    canvas.clipPath(outline);

    // THE FOLDS. Soft bands rather than lines: a fold is a region of turned
    // surface, and a hairline would read as a seam printed on the cloth.
    // Depth follows the turn AND the fold's place in the hierarchy, so a
    // dominant fold reads as the shape of the sheet and its secondaries read
    // as the cloth answering around it.
    for (final fold in cloth.folds()) {
      final depth = (fold.turn.abs() * 1.6).clamp(0.12, 1.0) * fold.weight;
      canvas.drawPath(
        fold.path,
        Paint()
          ..color = shade.withValues(alpha: 0.16 + 0.42 * depth)
          ..style = PaintingStyle.stroke
          ..strokeWidth = cloth.rect.height * (0.08 + 0.13 * depth)
          ..maskFilter = MaskFilter.blur(
            BlurStyle.normal,
            cloth.rect.height * 0.055,
          ),
      );
      // ITS LIT FACE, on the side the surface turned toward the lamp. Offset
      // by the sign of the turn, so the pair reads as one ridge rather than
      // two unrelated marks.
      canvas.drawPath(
        fold.path.shift(Offset(cloth.rect.height * 0.09 * (fold.turn.sign), 0)),
        Paint()
          ..color = const Color(
            0xFFFFFFFF,
          ).withValues(alpha: (0.05 + 0.11 * depth) * light)
          ..style = PaintingStyle.stroke
          ..strokeWidth = cloth.rect.height * 0.055
          ..maskFilter = MaskFilter.blur(
            BlurStyle.normal,
            cloth.rect.height * 0.04,
          ),
      );
    }

    // THE HOIST SHADOW: the cloth is darker where it wraps the pole.
    canvas.drawRect(
      Rect.fromLTWH(
        cloth.rect.left,
        cloth.rect.top - cloth.rect.height,
        cloth.rect.width * 0.08,
        cloth.rect.height * 3,
      ),
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(cloth.rect.left, 0),
          Offset(cloth.rect.left + cloth.rect.width * 0.08, 0),
          [shade.withValues(alpha: 0.55), shade.withValues(alpha: 0)],
        ),
    );
    canvas.restore();
  }

  void _pole(Canvas canvas, bool silhouette) {
    final top = cloth.poleTop;
    final bottom = cloth.poleBottom;
    canvas.drawLine(
      Offset(top.dx, top.dy - cloth.rect.height * 0.22),
      bottom,
      Paint()
        ..strokeWidth = math.max(2, cloth.rect.height * 0.055)
        ..strokeCap = StrokeCap.round
        ..shader = ui.Gradient.linear(
          top,
          bottom,
          silhouette
              ? const [Color(0xFF9A9A9A), Color(0xFF4A4A4A)]
              : [
                  Color.lerp(
                    const Color(0xFF8A7F74),
                    const Color(0xFFFFFFFF),
                    0.2 * light,
                  )!,
                  const Color(0xFF3A342F),
                ],
        ),
    );
  }
}
