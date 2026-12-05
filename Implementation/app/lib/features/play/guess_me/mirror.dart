/// The mirror — Guess Me's material and its geometry.
///
/// **Glass and shadow** (`M2-Game-Visual-Language.md` §2.3, M4 §3.3). The world
/// is one plane cut by a horizontal axis: above it, your side, lit; below it,
/// their side, a darkened reflective plane that stays dark until the server
/// reveals. Nothing here is a card, a plank or a scene — the only object is the
/// glass, and everything that happens is something light does on it.
///
/// **Nothing is painted that the participant did not do.** The marks on the
/// glass are this participant's own options and their own placement. The lower
/// plane holds a presence — a head and shoulders, drawn from paths and never
/// from profile media — that is static until the reveal: it does not breathe
/// faster, lean, brighten or move when the other participant answers, because
/// this painter has no input that could tell it they did. The only value that
/// lights their side is [MirrorState.backlight], and the stage raises it only
/// from an authoritative reveal.
///
/// **Depth is light, never elevation** (rule 22): reflections, a bloom on the
/// axis, a glow behind the figure. There is no shadow under a UI element here
/// and no edge that is not the glass's own.
library;

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Where things are on the mirror.
///
/// One definition, used by the painter (in the stage's coordinates) and by the
/// interaction surface (in its own), so the line that is painted and the line
/// a release is tested against cannot drift apart. Rule 79: the visible
/// destination and the actual capture region are the same region.
@immutable
class MirrorGeometry {
  const MirrorGeometry(this.band, this.count)
    : assert(count > 0, 'a mirror with nothing to place on it');

  /// The mirror area: everything between the prompt and the footer.
  final Rect band;

  /// How many options the round offers.
  final int count;

  /// The axis sits below the middle. The lit side needs room for every option
  /// and for the glass itself; the dark side needs only depth.
  static const lineFraction = 0.62;

  /// M4 §3.3 — a placed choice "scales to 0.84 and rests".
  static const restScale = 0.84;

  double get lineY => band.top + band.height * lineFraction;

  /// The lit side is divided into one slot per option plus one for the glass
  /// immediately above the axis.
  double get slot => (lineY - band.top) / (count + 1);

  /// Where option [index] waits before it is placed. Stacked, never side by
  /// side: this game's axis is horizontal and its options must not form a
  /// left/right pair.
  double homeY(int index) => band.top + slot * (index + 0.5);

  /// On the glass: the lit side's last slot, touching the axis. A truthful
  /// answer rests here — on its owner's side, never across.
  double get glassY => lineY - slot / 2;

  /// The far side: just under the axis. A guess rests here, on their side.
  double get farDepth => math.min(slot, band.bottom - lineY);
  double get farY => lineY + farDepth / 2;

  /// The presence cue stands in what the far side has left inside the band:
  /// under the resting guess, above the footer. Its head clears both, and its
  /// shoulders begin where the footer does — so a footer control lies on the
  /// figure's body and never across its face.
  ///
  /// FOUND ON A DEVICE. The figure used to be placed from the bottom of the
  /// screen, which is also where the footer is, and the control that moves to
  /// the next question was drawn through its neck.
  double get headRadius => math.max(
    band.width * 0.04,
    math.min((band.bottom - lineY - farDepth) * 0.42, band.width * 0.085),
  );
  double get headY => band.bottom - headRadius * 1.12;
  Rect get head => Rect.fromCircle(
    center: Offset(band.center.dx, headY),
    radius: headRadius,
  );

  /// Where a placed choice rests. [across] is true for a guess, which crosses
  /// the axis, and false for a truthful answer, which stays on the glass.
  double restY({required bool across}) => across ? farY : glassY;

  /// How far option [index] travels from its slot to its rest, in pixels.
  double reach(int index, {required bool across}) =>
      restY(across: across) - homeY(index);

  /// Where option [index] is at [travel] (0 = waiting, 1 = at rest).
  double y(int index, double travel, {required bool across}) =>
      homeY(index) + reach(index, across: across) * travel;

  /// The travel at which a release is accepted.
  ///
  /// A guess is captured when its centre is **past the axis**. A truthful
  /// answer is captured when its centre is **inside the glass slot**. These are
  /// the same two regions the painter lights, which is the point.
  double captureAt(int index, {required bool across}) {
    final edge = across ? lineY : lineY - slot;
    return ((edge - homeY(index)) / reach(index, across: across)).clamp(
      0.0,
      1.0,
    );
  }
}

/// Everything the painter is allowed to know.
@immutable
class MirrorState {
  const MirrorState({
    required this.hue,
    required this.pool,
    required this.breath,
    required this.band,
    required this.travel,
    required this.presence,
    required this.across,
    required this.flare,
    required this.backlight,
    this.scenery = true,
  });

  /// Whether this painter draws the ROOM as well as the mirror.
  ///
  /// False once a backdrop image is supplied for this game: the room is then the
  /// image, and painting a room over it would hide what was supplied. What is
  /// never dropped is the mirror itself — the axis, the marks, the flare, the
  /// reflected pool — because the gesture is aimed at that line and a backdrop
  /// must not be able to take the player's reference away with it.
  final bool scenery;

  /// The intensity level's light.
  final Color hue;

  /// The intensity level's pool radius, as the stage defines it. The lower
  /// pool mirrors the upper one (M4 §3.3: "two pools, one per half").
  final double pool;

  /// The stage light, 0–1. The reflection breathes with the light it reflects.
  final double breath;

  /// The measured mirror area in the painter's coordinates, or null before the
  /// first layout. With no measurement the axis is drawn and nothing is placed
  /// on it.
  final Rect? band;

  /// How far each of THIS participant's options has travelled, 0–1.
  final List<double> travel;

  /// How present each option's mark is, 0–1.
  final List<double> presence;

  /// True when this participant's choice crosses the axis (a guess).
  final bool across;

  /// The axis answering a choice that has reached its capture region, 0–1.
  final double flare;

  /// Their side lighting from behind, 0–1. Zero until the server reveals.
  final double backlight;
}

class MirrorPainter extends CustomPainter {
  const MirrorPainter({required this.state});

  final MirrorState state;

  static const _glass = Color(0xFFE9E4DC);
  static const _deep = Color(0xFF040407);

  @override
  void paint(Canvas canvas, Size size) {
    final band = state.band;
    final count = math.max(1, state.travel.length);
    final geometry = MirrorGeometry(
      band ??
          Rect.fromLTWH(0, size.height * 0.30, size.width, size.height * 0.55),
      count,
    );
    final lineY = geometry.lineY;
    final lit = Color.lerp(_glass, state.hue, 0.30)!;

    if (state.scenery) _paintLitSide(canvas, size, lineY, lit);
    _paintFarSide(canvas, size, lineY, lit);
    if (state.scenery) _paintFigure(canvas, size, geometry, lit);
    if (band != null) _paintMarks(canvas, size, geometry, lit);
    _paintAxis(canvas, size, lineY, lit);
    _paintFlare(canvas, size, lineY, lit);
  }

  /// The lit side: a sheen that gathers toward the axis, the way a pane
  /// catches light at a grazing angle.
  void _paintLitSide(Canvas canvas, Size size, double lineY, Color lit) {
    final rect = Rect.fromLTRB(0, lineY * 0.42, size.width, lineY);
    canvas.drawRect(
      rect,
      Paint()
        ..shader = ui.Gradient.linear(rect.topCenter, rect.bottomCenter, [
          lit.withValues(alpha: 0),
          lit.withValues(alpha: 0.055 * (0.5 + 0.5 * state.breath)),
        ]),
    );
  }

  /// Their side: opaque, so the stage's own pool cannot reach it. "Their half
  /// stays fully dark" is this rectangle.
  void _paintFarSide(Canvas canvas, Size size, double lineY, Color lit) {
    final rect = Rect.fromLTRB(0, lineY, size.width, size.height);
    // THE ONE OPAQUE FILL IN THIS PAINTER, and therefore the one thing that
    // would hide a supplied backdrop completely. Everything after it is
    // translucent and reads over art as well as over the fill.
    if (state.scenery) {
      canvas.drawRect(
        rect,
        Paint()
          ..shader = ui.Gradient.linear(rect.topCenter, rect.bottomCenter, [
            Color.lerp(const Color(0xFF0C0C12), state.hue, 0.05)!,
            _deep,
          ]),
      );
    }

    canvas.save();
    canvas.clipRect(rect);

    // The mirrored pool: the upper light, seen in dark glass. It tightens with
    // the level exactly as the pool above it does.
    final radius = size.width * (0.42 + 0.50 * state.pool);
    canvas.save();
    canvas.translate(size.width / 2, lineY);
    canvas.scale(1, 0.46);
    canvas.drawCircle(
      Offset.zero,
      radius,
      Paint()
        ..shader = ui.Gradient.radial(Offset.zero, radius, [
          lit.withValues(alpha: 0.10 * (0.55 + 0.45 * state.breath)),
          lit.withValues(alpha: 0),
        ]),
    );
    canvas.restore();

    // Glass is never perfectly even. Four faint vertical runs, deepest near
    // the axis, are what make the plane read as a reflective surface rather
    // than as an absence.
    const runs = [0.17, 0.39, 0.64, 0.86];
    const widths = [0.050, 0.028, 0.060, 0.034];
    for (var i = 0; i < runs.length; i++) {
      final run = Rect.fromLTWH(
        size.width * runs[i],
        lineY,
        size.width * widths[i],
        (size.height - lineY) * 0.82,
      );
      canvas.drawRect(
        run,
        Paint()
          ..shader = ui.Gradient.linear(run.topCenter, run.bottomCenter, [
            lit.withValues(alpha: 0.030),
            lit.withValues(alpha: 0),
          ])
          ..maskFilter = const MaskFilter.blur(ui.BlurStyle.normal, 6),
      );
    }
    canvas.restore();
  }

  /// The presence cue: a head and shoulders in the dark glass, at 30% until
  /// the reveal (M4 §3.3). Paths only — no profile media, no likeness.
  ///
  /// The outline is public so that where it stands can be asked of the same
  /// path that is painted, not of a second description of it.
  static Path figure(MirrorGeometry geometry, Size size) {
    final cx = geometry.band.center.dx;
    final headY = geometry.headY;
    final headR = geometry.headRadius;
    final shoulderY = headY + headR * 1.55;
    final span = headR * 3.0;
    return Path()
      ..addOval(geometry.head)
      ..moveTo(cx - span, size.height + 2)
      ..quadraticBezierTo(cx - span, shoulderY, cx - headR * 0.9, shoulderY)
      ..lineTo(cx + headR * 0.9, shoulderY)
      ..quadraticBezierTo(cx + span, shoulderY, cx + span, size.height + 2)
      ..close();
  }

  void _paintFigure(
    Canvas canvas,
    Size size,
    MirrorGeometry geometry,
    Color lit,
  ) {
    final lineY = geometry.lineY;
    final depth = size.height - lineY;
    if (depth <= 0) return;
    final cx = geometry.band.center.dx;
    final headY = geometry.headY;
    final figure = MirrorPainter.figure(geometry, size);

    final b = state.backlight.clamp(0.0, 1.0);

    if (b > 0) {
      // Their side lights FROM BEHIND: the glow is drawn first and the figure
      // over it, so the figure becomes a true silhouette against it.
      final glowR = math.max(depth * 0.95, size.width * 0.62);
      canvas.save();
      canvas.clipRect(Rect.fromLTRB(0, lineY, size.width, size.height));
      canvas.drawCircle(
        Offset(cx, headY),
        glowR,
        Paint()
          ..shader = ui.Gradient.radial(
            Offset(cx, headY),
            glowR,
            [
              lit.withValues(alpha: 0.34 * b),
              lit.withValues(alpha: 0.10 * b),
              lit.withValues(alpha: 0),
            ],
            const [0, 0.45, 1],
          ),
      );
      canvas.restore();
    }

    const presence = 0.30;
    final body = Color.lerp(
      Color.lerp(
        const Color(0xFF6A6572),
        state.hue,
        0.12,
      )!.withValues(alpha: presence),
      const Color(0xF2020203),
      b,
    )!;
    canvas.drawPath(
      figure,
      Paint()
        ..color = body
        ..maskFilter = const MaskFilter.blur(ui.BlurStyle.normal, 2.5),
    );

    if (b > 0) {
      canvas.drawPath(
        figure,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = lit.withValues(alpha: 0.22 * b)
          ..maskFilter = const MaskFilter.blur(ui.BlurStyle.normal, 2),
      );
    }
  }

  /// This participant's own options, as light on the glass.
  ///
  /// The labels themselves are type, drawn by the stage. What is painted here
  /// is what the glass does about them: a faint sheen where each one sits, its
  /// reflection in the dark plane — closer and stronger as it nears the axis —
  /// and, for a guess that has crossed, the trail it left (M4 §3.3).
  void _paintMarks(
    Canvas canvas,
    Size size,
    MirrorGeometry geometry,
    Color lit,
  ) {
    final cx = size.width / 2;
    final lineY = geometry.lineY;
    final upper = math.max(1.0, lineY - geometry.band.top);

    for (var i = 0; i < state.travel.length; i++) {
      final presence = i < state.presence.length
          ? state.presence[i].clamp(0.0, 1.0)
          : 1.0;
      if (presence <= 0) continue;
      final y = geometry.y(i, state.travel[i], across: state.across);

      if (y <= lineY) {
        final near = 1 - ((lineY - y) / upper).clamp(0.0, 1.0);
        _sheen(
          canvas,
          Offset(cx, y),
          size.width * 0.50,
          13,
          lit.withValues(alpha: (0.060 + 0.035 * near) * presence),
        );
        // The reflection: mirrored, compressed, and never as bright as the
        // thing it reflects.
        _sheen(
          canvas,
          Offset(cx, lineY + (lineY - y) * 0.40 + 6),
          size.width * (0.34 + 0.10 * near),
          9,
          lit.withValues(alpha: (0.035 + 0.150 * near * near) * presence),
        );
      } else {
        final fall = y - lineY;
        final trail = Rect.fromLTRB(cx - 9, lineY, cx + 9, y);
        canvas.drawRect(
          trail,
          Paint()
            ..shader = ui.Gradient.linear(trail.topCenter, trail.bottomCenter, [
              lit.withValues(alpha: 0.26 * presence),
              lit.withValues(alpha: 0),
            ])
            ..maskFilter = const MaskFilter.blur(ui.BlurStyle.normal, 7),
        );
        _sheen(
          canvas,
          Offset(cx, y),
          size.width * 0.44,
          12,
          lit.withValues(
            alpha: (0.050 + 0.030 * (fall / upper).clamp(0.0, 1.0)) * presence,
          ),
        );
      }
    }
  }

  void _sheen(
    Canvas canvas,
    Offset centre,
    double width,
    double height,
    Color colour,
  ) {
    canvas.drawOval(
      Rect.fromCenter(center: centre, width: width, height: height),
      Paint()
        ..color = colour
        ..maskFilter = const MaskFilter.blur(ui.BlurStyle.normal, 10),
    );
  }

  /// The axis: the one real edge in the composition, and so the one place a
  /// hairline is permitted. Edge to edge — it divides the world, it is not an
  /// object in it.
  void _paintAxis(Canvas canvas, Size size, double lineY, Color lit) {
    final strength = (0.55 + 0.25 * state.breath + 0.20 * state.backlight)
        .clamp(0.0, 1.0);
    final bloom = Rect.fromLTRB(0, lineY - 7, size.width, lineY + 7);
    canvas.drawRect(
      bloom,
      Paint()
        ..shader = ui.Gradient.linear(
          bloom.centerLeft,
          bloom.centerRight,
          [
            lit.withValues(alpha: 0.04 * strength),
            lit.withValues(alpha: 0.30 * strength),
            lit.withValues(alpha: 0.04 * strength),
          ],
          const [0, 0.5, 1],
        )
        ..maskFilter = const MaskFilter.blur(ui.BlurStyle.normal, 8),
    );
    canvas.drawLine(
      Offset(0, lineY),
      Offset(size.width, lineY),
      Paint()
        ..strokeWidth = 1.25
        ..shader = ui.Gradient.linear(
          Offset(0, lineY),
          Offset(size.width, lineY),
          [
            lit.withValues(alpha: 0.18 * strength),
            lit.withValues(alpha: 0.85 * strength),
            lit.withValues(alpha: 0.18 * strength),
          ],
          const [0, 0.5, 1],
        ),
    );
  }

  /// The axis answering a choice that has reached its capture region. It is
  /// light on the glass and nothing else: no ring, no outline, no drop zone.
  void _paintFlare(Canvas canvas, Size size, double lineY, Color lit) {
    final f = state.flare.clamp(0.0, 1.0);
    if (f <= 0) return;
    final radius = size.width * 0.30;
    canvas.save();
    canvas.translate(size.width / 2, lineY);
    canvas.scale(1, 0.22);
    canvas.drawCircle(
      Offset.zero,
      radius,
      Paint()
        ..shader = ui.Gradient.radial(Offset.zero, radius, [
          lit.withValues(alpha: 0.55 * f),
          lit.withValues(alpha: 0),
        ]),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(MirrorPainter old) {
    final a = state;
    final b = old.state;
    return a.hue != b.hue ||
        a.pool != b.pool ||
        a.breath != b.breath ||
        a.band != b.band ||
        a.across != b.across ||
        a.flare != b.flare ||
        a.backlight != b.backlight ||
        a.scenery != b.scenery ||
        !listEquals(a.travel, b.travel) ||
        !listEquals(a.presence, b.presence);
  }
}
