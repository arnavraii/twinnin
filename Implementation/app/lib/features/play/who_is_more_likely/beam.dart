/// The balance — Who Is More Likely's material, and nothing else's.
///
/// A beam on a fulcrum, with two weighted tokens that have mass, make contact
/// and cast the contact shadow D-M4-13 permits inside a Theatre stage. It is
/// painted as a physical object in a lit room: there is **no rounded
/// rectangle, no card, no container, no border and no Material elevation**
/// anywhere in this file (rules 4, 22, 71).
///
/// **The privacy model is the physics.** A participant's weight exerts torque
/// only once it is resting on the beam, and the counterparty's token does not
/// rest on the beam until the server reveals. Until then it HOVERS above their
/// end — visibly present, as M4 §3.5 requires, and carrying no information:
/// no contact, no shadow, no torque, no movement. The shared-object invariant
/// is therefore not a rule the painter has to remember, it is the only thing
/// the painter can draw: a hovering weight cannot tilt a beam.
///
/// The tokens are **game pieces, not avatars**. A circle with a letter in it
/// sitting on a line would be a profile picture on a progress bar. These are
/// turned weights seen slightly from above — an elliptical face, a visible
/// side wall, a lit rim, a shadow welded to the beam under them — whose
/// monogram happens to say whose they are. If richer profile media arrives in
/// a later milestone it goes on the face; the mechanic does not change.
library;

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

/// Which end of the beam a weight has been set down on.
///
/// Deliberately **not** the wire keys. `self` and `counterparty` are the stored
/// semantics; this is which way the mass went. Keeping them apart is what stops
/// a painter from quietly becoming the thing that decides an answer.
enum BeamSide { own, theirs }

/// One participant's weight.
class Weight {
  const Weight({
    required this.monogram,
    required this.side,
    required this.resting,
    required this.presence,
  });

  /// One or two letters. Never a name — a name does not fit on a turned weight
  /// and would make the piece a label rather than an object.
  final String monogram;

  /// Null while the weight is still in the hand: nowhere on the beam yet.
  final BeamSide? side;

  /// Whether the weight is DOWN. A weight that is not resting exerts no torque
  /// and casts no contact shadow, and that is the whole privacy model.
  final bool resting;

  /// 1.0 for this participant's own weight. M4 §3.5 puts the counterparty at
  /// 60% — "the most present of the five" — which is presence, not progress.
  final double presence;
}

/// Everything the balance needs to draw itself at one instant.
class BeamState {
  const BeamState({
    required this.own,
    required this.theirs,
    required this.tiltDegrees,
    required this.lift,
    required this.hue,
  });

  final Weight own;
  final Weight theirs;

  /// Positive tips toward the counterparty's end. The CALLER computes it from
  /// what is resting, so that a painter can never invent a tilt from a weight
  /// that has not landed.
  final double tiltDegrees;

  /// 0 → 1, how far a hovering weight has descended. Drives the reveal: both
  /// weights land together, because staggering them would imply one matters
  /// more (M2 §3.3).
  final double lift;

  final Color hue;
}

/// Paints the balance. Full-bleed: the beam IS the composition, not an object
/// inside a column.
class BeamPainter extends CustomPainter {
  BeamPainter({
    required this.state,
    required this.reduced,
    this.silhouette = false,
  });

  final BeamState state;
  final bool reduced;

  /// The four-axis test asks whether the COMPOSITION identifies the game with
  /// text removed. A monogram is incised material rather than a text layer,
  /// but it is still a letter, so it goes too — rigour is cheaper than the
  /// argument about whether it counted.
  final bool silhouette;

  /// Where a weight sits along the half-length, as a fraction. Outboard enough
  /// that the two sides read as opposed, inboard enough that a landed pair on
  /// one side still both fit.
  /// Far enough apart that two weights on the SAME side read as two weights
  /// rather than one colliding with another — they overlapped at 0.62/0.44,
  /// which the first agreement capture showed plainly.
  static const _ownStop = 0.70;
  static const _theirStop = 0.38;

  /// M4 §3.5: the weight travels 46 px along the beam.
  static const travel = 46.0;

  @override
  void paint(Canvas canvas, Size size) {
    final pivot = Offset(size.width / 2, size.height * 0.60);
    final half = size.width * 0.40;
    final theta = state.tiltDegrees * math.pi / 180;

    _fulcrum(canvas, pivot, size);
    _plank(canvas, pivot, half, theta);

    // Order matters: whichever weight is lower on screen is drawn last so it
    // occludes correctly. On a tilted beam that is the down-side weight.
    final entries = <_Placed>[
      _place(state.own, pivot, half, theta, _ownStop, isOwn: true),
      _place(state.theirs, pivot, half, theta, _theirStop, isOwn: false),
    ]..sort((a, b) => a.centre.dy.compareTo(b.centre.dy));

    for (final e in entries) {
      _weight(canvas, e);
    }
  }

  /// The support. A wedge standing on the ground plane, lit from the same
  /// direction as everything else — it is what makes the beam read as resting
  /// on something rather than floating at an angle.
  void _fulcrum(Canvas canvas, Offset pivot, Size size) {
    final w = size.width * 0.052;
    final h = size.height * 0.135;
    final base = pivot.dy + h;

    // The ground it stands on: a soft pool of occlusion, never a drawn line.
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(pivot.dx, base),
        width: w * 3.1,
        height: h * 0.30,
      ),
      Paint()
        ..color = const Color(0xFF05050A).withValues(alpha: 0.55)
        ..maskFilter = const ui.MaskFilter.blur(ui.BlurStyle.normal, 14),
    );

    final wedge = Path()
      ..moveTo(pivot.dx, pivot.dy + 2)
      ..lineTo(pivot.dx + w, base)
      ..lineTo(pivot.dx - w, base)
      ..close();

    canvas.drawPath(
      wedge,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(pivot.dx - w, base),
          Offset(pivot.dx + w, base),
          [
            const Color(0xFF14131A),
            Color.lerp(const Color(0xFF2A2730), state.hue, 0.18)!,
            const Color(0xFF0E0D12),
          ],
          const [0.0, 0.42, 1.0],
        ),
    );
  }

  /// The beam. A turned bar with a lit top edge and a dark underside, so it
  /// reads as having thickness and a direction of light.
  void _plank(Canvas canvas, Offset pivot, double half, double theta) {
    canvas.save();
    canvas.translate(pivot.dx, pivot.dy);
    canvas.rotate(theta);

    const thickness = 13.0;
    final bar = Rect.fromLTRB(-half, -thickness / 2, half, thickness / 2);

    // Body, lit along its length from the stage pool above.
    canvas.drawRect(
      bar,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(0, bar.top),
          Offset(0, bar.bottom),
          [
            Color.lerp(const Color(0xFF3A3640), state.hue, 0.22)!,
            const Color(0xFF221F28),
            const Color(0xFF0C0B10),
          ],
          const [0.0, 0.45, 1.0],
        ),
    );

    // The lit top arris. A real edge exists here, which is the only condition
    // under which a hairline is permitted (rule 22).
    canvas.drawRect(
      Rect.fromLTRB(-half, bar.top, half, bar.top + 1.4),
      Paint()
        ..color = Color.lerp(
          state.hue,
          const Color(0xFFFFFFFF),
          0.55,
        )!.withValues(alpha: 0.42),
    );

    // The ends are cut square and fall off into the dark, so the beam does not
    // read as a bar floating on a background.
    for (final end in [-half, half]) {
      canvas.drawRect(
        Rect.fromLTWH(end < 0 ? -half : half - 22, bar.top, 22, thickness),
        Paint()
          ..shader = ui.Gradient.linear(
            Offset(end < 0 ? -half : half, 0),
            Offset(end < 0 ? -half + 22 : half - 22, 0),
            [
              const Color(0xFF07070B).withValues(alpha: 0.85),
              const Color(0x0007070B),
            ],
          ),
      );
    }

    canvas.restore();
  }

  _Placed _place(
    Weight w,
    Offset pivot,
    double half,
    double theta,
    double stop, {
    required bool isOwn,
  }) {
    // A weight with no side yet waits over its own end — present, uncommitted.
    final home = isOwn ? -stop : stop;
    final along = switch (w.side) {
      null => home,
      BeamSide.own => -stop,
      BeamSide.theirs => stop,
    };

    final onBeam = Offset(
      pivot.dx + math.cos(theta) * along * half,
      pivot.dy + math.sin(theta) * along * half,
    );

    // A hovering weight sits above the beam. `lift` closes that gap on reveal.
    final hover = w.resting ? 0.0 : 54.0 * (1 - state.lift);
    return _Placed(
      weight: w,
      centre: Offset(onBeam.dx, onBeam.dy - hover - 15),
      contact: onBeam,
      theta: theta,
      hovering: hover > 0.5,
    );
  }

  /// A turned weight: elliptical face, side wall, lit rim, incised monogram.
  void _weight(Canvas canvas, _Placed p) {
    final w = p.weight;
    final alpha = w.presence;
    const rx = 30.0;
    const ry = 16.0;
    const wall = 15.0;

    // THE CONTACT SHADOW — light occlusion beneath a physical object inside a
    // Theatre stage (D-M4-13), and NOT UI elevation. A hovering weight has a
    // softer, wider, fainter one, because it is further from the surface: that
    // difference is how "not yet resting" is legible without a word.
    final gap = (p.centre.dy - p.contact.dy).abs();
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(p.contact.dx, p.contact.dy + 3),
        width: rx * (1.9 + gap * 0.012),
        height: ry * (0.8 + gap * 0.010),
      ),
      Paint()
        ..color = const Color(
          0xFF05050A,
        ).withValues(alpha: (0.62 * alpha) / (1 + gap * 0.035))
        ..maskFilter = ui.MaskFilter.blur(ui.BlurStyle.normal, 8 + gap * 0.22),
    );

    canvas.save();
    canvas.translate(p.centre.dx, p.centre.dy);
    // The weight stays upright as the beam tilts — a mass on a slope does not
    // rotate with it — but its wall shears slightly, which is what sells the
    // contact.
    canvas.rotate(p.theta * 0.35);

    // Side wall.
    final wallPath = Path()
      ..addArc(
        Rect.fromCenter(center: Offset.zero, width: rx * 2, height: ry * 2),
        0,
        math.pi,
      )
      ..lineTo(-rx, 0)
      ..lineTo(-rx, wall)
      ..arcTo(
        Rect.fromCenter(
          center: const Offset(0, wall),
          width: rx * 2,
          height: ry * 2,
        ),
        math.pi,
        -math.pi,
        false,
      )
      ..close();

    canvas.drawPath(
      wallPath,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(-rx, 0),
          Offset(rx, 0),
          [
            const Color(0xFF0B0A0F).withValues(alpha: alpha),
            Color.lerp(
              const Color(0xFF423D48).withValues(alpha: alpha),
              state.hue,
              0.20,
            )!.withValues(alpha: alpha),
            const Color(0xFF0F0E13).withValues(alpha: alpha),
          ],
          const [0.0, 0.46, 1.0],
        ),
    );

    // Face.
    final face = Rect.fromCenter(
      center: Offset.zero,
      width: rx * 2,
      height: ry * 2,
    );
    canvas.drawOval(
      face,
      Paint()
        ..shader = ui.Gradient.radial(const Offset(-8, -6), rx * 1.5, [
          Color.lerp(
            const Color(0xFF5B5566),
            state.hue,
            0.26,
          )!.withValues(alpha: alpha),
          const Color(0xFF1B1922).withValues(alpha: alpha),
        ]),
    );

    // The lit rim. A real edge, so a hairline belongs here.
    canvas.drawOval(
      face,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = Color.lerp(
          state.hue,
          const Color(0xFFFFFFFF),
          0.6,
        )!.withValues(alpha: 0.34 * alpha),
    );

    if (!silhouette) _monogram(canvas, w.monogram, alpha);
    canvas.restore();
  }

  /// Incised rather than printed: a dark cut with a lit lower lip, so it reads
  /// as cut into the metal rather than a letter laid on top of a circle.
  void _monogram(Canvas canvas, String text, double alpha) {
    if (text.isEmpty) return;
    for (final (dy, color) in [
      (0.9, const Color(0xFFCFC7BC)),
      (0.0, const Color(0xFF17151C)),
    ]) {
      final painter = TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(
            fontSize: 17,
            height: 1,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.5,
            color: color.withValues(alpha: (dy == 0 ? 0.92 : 0.30) * alpha),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      painter.paint(
        canvas,
        Offset(-painter.width / 2, -painter.height / 2 + dy),
      );
    }
  }

  @override
  bool shouldRepaint(BeamPainter old) =>
      old.state.tiltDegrees != state.tiltDegrees ||
      old.state.lift != state.lift ||
      old.state.own.side != state.own.side ||
      old.state.own.resting != state.own.resting ||
      old.state.theirs.side != state.theirs.side ||
      old.state.theirs.resting != state.theirs.resting ||
      old.state.hue != state.hue ||
      old.silhouette != silhouette;
}

class _Placed {
  const _Placed({
    required this.weight,
    required this.centre,
    required this.contact,
    required this.theta,
    required this.hovering,
  });

  final Weight weight;
  final Offset centre;
  final Offset contact;
  final double theta;
  final bool hovering;
}
