/// The split stage — Would You Rather's material.
///
/// **Two opposed hard light sources, a strong edge and a short falloff** (M4
/// §3.1). Nothing here is an object: there is no card, no container, no radius
/// and no border anywhere in this file. The two halves are *lit planes*, and
/// what separates them is a 2 pt dark seam that runs the full height of the
/// screen.
///
/// That is the whole identity, and it is deliberately unlike Chemistry Cards:
///
/// | | Chemistry Cards | Would You Rather |
/// |---|---|---|
/// | Composition | centred deck and loose fan | full-height vertical diptych |
/// | Material | card stock, soft, matte, with thickness | hard directional light, no object at all |
/// | Reveal | turning in place, centred | halves converge inward, horizontally |
///
/// **Why the light is hard.** Chemistry Cards is lit by one soft source hanging
/// over the table; this is lit by two sources that face each other across the
/// seam. Each half's light originates at its own outer edge, is bright close to
/// it and falls away quickly toward the centre — so the seam sits in the darkest
/// part of the composition and reads as a genuine division of the room rather
/// than a line drawn on it. A soft, even wash would turn the diptych into two
/// panels, which is the failure mode this renderer has to avoid.
library;

import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import 'scene.dart';

/// The state of one half, as the renderer sees it.
enum HalfState {
  /// Both halves equally lit. Nothing chosen.
  open,

  /// This half is the chosen one: it holds full light.
  chosen,

  /// The other half was chosen. This one falls to 44% — dimmed, NOT greyed out
  /// or disabled, because the answer can still be changed until it locks (M2
  /// §3.1) and a disabled appearance would lie about that.
  unchosen,
}

class DiptychPainter extends CustomPainter {
  const DiptychPainter({
    required this.hue,
    required this.light,
    required this.leftState,
    required this.rightState,
    required this.seam,
    required this.converge,
    required this.pressed,
    required this.vignette,
    required this.leftScene,
    required this.rightScene,
    this.scenery = true,
    this.matchedSide,
  });

  /// The intensity level's hue. The two halves are lit by the same room.
  final Color hue;

  /// The stage's current light intensity, so both halves breathe and dip with
  /// the beat rather than holding steady through it.
  final double light;

  final HalfState leftState;
  final HalfState rightState;

  /// Where the seam sits, 0 → hard left, 0.5 → centre, 1 → hard right.
  ///
  /// Committing **pulls the seam toward the chosen side** (M4 §3.1): the choice
  /// is expressed by the composition moving, not by a control lighting up.
  final double seam;

  /// 0 → two halves apart, 1 → one shared pool.
  ///
  /// The reveal: the seam dissolves and the halves slide inward into a single
  /// pool of light. On a match they become one continuous scene; on a mismatch
  /// the seam re-forms as a hairline and the halves hold apart.
  final double converge;

  /// -1 → the left half is under the finger, 1 → the right, 0 → neither.
  /// `motion.instant`, light pool brightens 6% (M2 §3.1).
  final double pressed;

  /// The level's vignette depth, applied per half so each has its own falloff.
  final double vignette;

  /// The world in each half. The scenes are the production treatment; the
  /// diptych supplies the division, the light direction and the seam.
  final SceneArchetype leftScene;
  final SceneArchetype rightScene;

  /// Whether the two worlds are painted here, or supplied as backdrop art.
  /// Passed straight through to [ScenePainter], which documents what still gets
  /// painted when art is supplied.
  final bool scenery;

  /// On a MATCH, the side both participants chose takes the whole stage.
  ///
  /// This is what "the two halves become one continuous scene" (M4 §3.1) means
  /// once each half is a different world: they cannot merge into one picture, so
  /// the agreed world expands and the other gives way. Null on a mismatch and
  /// before the reveal, when there are still two worlds.
  final int? matchedSide;

  /// The light each half holds.
  ///
  /// A committed choice must read as **"this is what I chose"**, not as the
  /// surviving half of a disabled pair. So the chosen world does not merely keep
  /// its light — it **gains** a little, settling and intensifying, while the
  /// other recedes into its own air rather than being dimmed to a disabled grey.
  ///
  /// 0.58 rather than M4 §3.1's 0.44: at 44% with the atmosphere thickening over
  /// it as well, the unchosen world read as switched off. Receding and
  /// unavailable are different states, and the answer can still be changed until
  /// it locks (M2 §3.1).
  double _levelFor(HalfState state) => switch (state) {
    HalfState.open => 1.0,
    HalfState.chosen => 1.12,
    HalfState.unchosen => 0.58,
  };

  @override
  void paint(Canvas canvas, Size size) {
    final seamX = size.width * seam;

    // A MATCH: the agreed world takes the stage. One scene, full bleed, lit from
    // the side it came from, and no seam at all.
    if (matchedSide != null && converge >= 1) {
      final fromLeft = matchedSide == 0;
      ScenePainter(
        archetype: fromLeft ? leftScene : rightScene,
        hue: hue,
        level: 1,
        light: light,
        fromLeft: fromLeft,
        press: 0,
        scenery: scenery,
      ).paint(canvas, Offset.zero & size);
      paintChromeShade(canvas, Offset.zero & size);
      return;
    }
    // As the halves converge the seam closes to nothing and the two lit areas
    // overlap into one.
    final slide = size.width * 0.5 * converge;

    _half(
      canvas,
      size,
      rect: Rect.fromLTRB(0, 0, seamX, size.height),
      // The light hangs at the OUTER edge of each half and falls toward the
      // seam. Two sources facing each other across a dark centre.
      from: Offset(-size.width * 0.06 + slide, size.height * 0.46),
      level: _levelFor(leftState),
      press: pressed < 0 ? -pressed : 0,
      shift: slide,
      scene: leftScene,
    );
    _half(
      canvas,
      size,
      rect: Rect.fromLTRB(seamX, 0, size.width, size.height),
      from: Offset(size.width * 1.06 - slide, size.height * 0.46),
      level: _levelFor(rightState),
      press: pressed > 0 ? pressed : 0,
      shift: -slide,
      scene: rightScene,
    );

    _seam(canvas, size, seamX);

    // Last, over both halves and over the light passes above: see
    // `paintChromeShade`. Painted here rather than inside the scene because the
    // hard source and the warm key are laid on AFTER the scene.
    paintChromeShade(canvas, Offset.zero & size);
  }

  /// One lit plane: a hard source at its outer edge, a short falloff, and a
  /// vignette of its own so the light dies before it reaches the seam.
  void _half(
    Canvas canvas,
    Size size, {
    required Rect rect,
    required Offset from,
    required double level,
    required double press,
    required double shift,
    required SceneArchetype scene,
  }) {
    if (rect.width <= 0) return;
    canvas.save();
    canvas.clipRect(rect);

    // Pressing brightens the half's pool by 6% (M2 §3.1).
    final l = level * light * (1 + 0.06 * press);

    // THE WORLD. Painted first, so everything below is light falling ON it
    // rather than a wash sitting over it.
    ScenePainter(
      archetype: scene,
      hue: hue,
      level: level,
      light: light,
      fromLeft: from.dx < size.width / 2,
      press: press,
      scenery: scenery,
    ).paint(canvas, rect);

    // The hard source. A short radius and a steep stop list: bright at the
    // outer edge, gone by two-thirds of the way across.
    canvas.drawRect(
      rect,
      Paint()
        ..shader = ui.Gradient.radial(
          from,
          // Scaled to the HEIGHT: the diptych is full-height, and a radius taken
          // from the width left the bottom two-thirds of each half unlit, which
          // read as a dark screen with two lamps at the top rather than as two
          // lit planes.
          size.height * 0.82,
          // Lighter than before: the scene now carries most of the light, and
          // the pass over it is the key rather than the whole material. At the
          // old weight it flooded the world flat.
          [
            hue.withValues(alpha: (0.26 * l).clamp(0.0, 1.0)),
            hue.withValues(alpha: (0.10 * l).clamp(0.0, 1.0)),
            hue.withValues(alpha: (0.02 * l).clamp(0.0, 1.0)),
            hue.withValues(alpha: 0.0),
          ],
          const [0.0, 0.30, 0.62, 1.0],
        ),
    );

    // A warm key on the outer edge itself — the source, not a reflection of it.
    canvas.drawRect(
      rect,
      Paint()
        ..blendMode = BlendMode.plus
        ..shader = ui.Gradient.linear(
          Offset(from.dx, 0),
          Offset(
            from.dx + (from.dx < size.width / 2 ? 1 : -1) * size.width * 0.42,
            0,
          ),
          [
            const Color(
              0xFFFFE9CF,
            ).withValues(alpha: (0.20 * l).clamp(0.0, 1.0)),
            const Color(0x00FFE9CF),
          ],
        ),
    );

    // An unchosen world recedes into its own air rather than being greyed out:
    // the atmosphere thickens over it. It stays legible, which is the point —
    // the answer can still be changed until it locks (M2 §3.1).
    if (level < 1) {
      canvas.drawRect(
        rect,
        Paint()
          ..color = const Color(
            0xFF05050A,
          ).withValues(alpha: (1 - level) * 0.52),
      );
    }

    // The half's own vignette, deepening toward the seam.
    canvas.drawRect(
      rect,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(from.dx < size.width / 2 ? rect.left : rect.right, 0),
          Offset(from.dx < size.width / 2 ? rect.right : rect.left, 0),
          [
            const Color(0x000B0A0C),
            // The falloff toward the seam. Scaled down from the stage's own
            // vignette: applied at full depth it crushed both halves to black
            // and the "hard light" read as no light at all.
            // Fades out as the halves converge: on a match the two become ONE
            // CONTINUOUS SCENE, and a falloff still dying at the old seam line
            // would leave a tonal step exactly where the seam used to be.
            Color(0xFF0B0A0C).withValues(
              alpha: (vignette * 0.55 * (1 - converge)).clamp(0.0, 1.0),
            ),
          ],
        ),
    );

    canvas.restore();
  }

  /// The seam: 2 pt of dark, the full height.
  ///
  /// On a match it dissolves completely and the two halves become one
  /// continuous scene. On a mismatch it re-forms as a **hairline** — present,
  /// thin, and carrying no colour (M4 §3.1). A mismatch is content, not failure
  /// (rule 24), so the seam says "these are two things" and nothing else.
  void _seam(Canvas canvas, Size size, double seamX) {
    if (converge >= 1) return;
    final width = 2.0 * (1 - converge);
    if (width <= 0.01) return;

    // THE BOUNDARY, treated rather than thickened. A 2 pt line between two lit
    // worlds is almost invisible; a 6 pt line would be a graphic divider laid
    // over them. So the presence comes from the light instead: a band of shadow
    // falling away on both sides, which reads as a gap between two places and
    // stays subordinate to the worlds themselves.
    final falloff = size.width * 0.085;
    canvas.drawRect(
      Rect.fromLTRB(seamX - falloff, 0, seamX + falloff, size.height),
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(seamX - falloff, 0),
          Offset(seamX + falloff, 0),
          [
            const Color(0x0007060A),
            const Color(0xFF07060A).withValues(alpha: 0.62 * (1 - converge)),
            const Color(0x0007060A),
          ],
          const [0.0, 0.5, 1.0],
        ),
    );

    canvas.drawRect(
      Rect.fromLTWH(seamX - width / 2, 0, width, size.height),
      Paint()..color = const Color(0xFF07060A).withValues(alpha: 0.92),
    );
    // The lit lip on each side of the cut: what makes the seam read as a gap
    // between two lit planes rather than a line painted over them.
    //
    // ASYMMETRIC once a side is chosen. The chosen world's lip brightens and
    // widens; the other's fades. This is the seam RESPONDING to the choice —
    // the renderer's own vocabulary — and it is one of the non-colour carriers
    // that replaced the generic check glyph. The others are the seam's position,
    // the chosen world's light gaining, the other receding, the caption, and the
    // screen-reader label, which says "chosen" in words.
    final leftLip = leftState == HalfState.chosen
        ? 0.52
        : (leftState == HalfState.unchosen ? 0.08 : 0.22);
    final rightLip = rightState == HalfState.chosen
        ? 0.52
        : (rightState == HalfState.unchosen ? 0.08 : 0.22);
    canvas.drawRect(
      Rect.fromLTWH(
        seamX - width / 2 - (leftState == HalfState.chosen ? 2.6 : 1.2),
        0,
        leftState == HalfState.chosen ? 2.6 : 1.2,
        size.height,
      ),
      Paint()
        ..color = hue.withValues(
          alpha: (leftLip * light * (1 - converge)).clamp(0.0, 1.0),
        ),
    );
    canvas.drawRect(
      Rect.fromLTWH(
        seamX + width / 2,
        0,
        rightState == HalfState.chosen ? 2.6 : 1.2,
        size.height,
      ),
      Paint()
        ..color = hue.withValues(
          alpha: (rightLip * light * (1 - converge)).clamp(0.0, 1.0),
        ),
    );
  }

  @override
  bool shouldRepaint(DiptychPainter old) =>
      old.hue != hue ||
      old.light != light ||
      old.leftState != leftState ||
      old.rightState != rightState ||
      old.seam != seam ||
      old.converge != converge ||
      old.pressed != pressed ||
      old.vignette != vignette ||
      old.scenery != scenery;
}
