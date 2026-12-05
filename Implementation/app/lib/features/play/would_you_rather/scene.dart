/// The two worlds — Would You Rather's production scene treatment.
///
/// M4 §3.1 asks for **one lit scene per half**, and a half that contains only a
/// gradient is a lit plane, not a world. What this file paints is an
/// **environmental world per option**: atmosphere, a horizon, layered forms
/// receding into haze, a ground plane, volumetric light raking in from the outer
/// edge, and particulate in the air. The whole half is the choice surface —
/// there is no card, no tile, no panel and no rounded rectangle anywhere in it,
/// because the moment an option sits *inside* something, the user is choosing
/// between two containers rather than between two possibilities.
///
/// **What these scenes are, stated honestly.** They are not illustrations of the
/// option text, and they do not claim to be. Drawing "always early" versus
/// "exactly on time" would need bespoke art per prompt, which is a content
/// pipeline and a cost per catalogue entry — a decision that belongs to the
/// product owner and the prompt-catalogue workstream, not to a renderer. These
/// are **environmental archetypes**, chosen deterministically from the prompt's
/// own source id so that a given option always gets the same world, and so the
/// two halves of a round are never the same world. The effect that matters is
/// the one the spec asks for: two places, not two buttons.
///
/// If bespoke per-prompt art is later approved, it replaces the archetype and
/// nothing else about the renderer changes — the composition, the gesture, the
/// seam and the reveal are all independent of what fills each half.
library;

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

/// The environmental worlds available to a half.
///
/// Six, deliberately abstract, and each with a different silhouette so that two
/// halves never read as the same place. The silhouette is the part that has to
/// survive the monochrome text-removed test.
enum SceneArchetype {
  /// A wide empty horizon under a big sky. The quietest of the six.
  openHorizon,

  /// Rolling land, receding in layers.
  hills,

  /// A treeline: vertical rhythm against the sky.
  treeline,

  /// A built edge — massing and windows, the only archetype with lit apertures.
  city,

  /// A low water plane with the light laid across it.
  water,

  /// Inside, looking out: a large opening with the light coming through it.
  interior;

  /// Deterministic from the prompt's own identity, so a given option always gets
  /// the same world — on both participants' devices, and on a re-entry after a
  /// reconnect. A random pick would make the same option a different place every
  /// time it was looked at.
  ///
  /// The two halves of a round are guaranteed to differ: the second is offset
  /// from the first by a non-zero amount modulo the set size.
  static SceneArchetype forOption({
    required String sourceId,
    required int slotIndex,
  }) {
    var hash = 0;
    for (final unit in sourceId.codeUnits) {
      hash = (hash * 31 + unit) & 0x7FFFFFFF;
    }
    final base = hash % SceneArchetype.values.length;
    final offset =
        slotIndex * (1 + (hash >> 8) % (SceneArchetype.values.length - 1));
    return SceneArchetype.values[(base + offset) %
        SceneArchetype.values.length];
  }
}

/// Deterministic particulate and form jitter. A fixed seed, because atmosphere
/// that re-randomises every frame is noise rather than air.
final _rng = math.Random(0x5EED);
final List<Offset> _moteAt = List<Offset>.generate(
  90,
  (_) => Offset(_rng.nextDouble(), _rng.nextDouble()),
);
final List<double> _moteSize = List<double>.generate(
  90,
  (_) => 0.6 + _rng.nextDouble() * 1.5,
);
final List<double> _formJitter = List<double>.generate(
  40,
  (_) => _rng.nextDouble(),
);

/// Paints one world, clipped to one half of the diptych.
///
/// Everything is lit from [fromLeft]'s outer edge: the light enters at the edge
/// of the screen and rakes inward toward the seam, so the seam sits in the
/// darkest part of both worlds and the two light sources genuinely oppose each
/// other.
class ScenePainter {
  const ScenePainter({
    required this.archetype,
    required this.hue,
    required this.level,
    required this.light,
    required this.fromLeft,
    required this.press,
    this.scenery = true,
  });

  final SceneArchetype archetype;

  /// Whether this world is PAINTED, or supplied as backdrop art.
  ///
  /// False once this game's backdrop image is in place: the image is then the
  /// two worlds, and a painted sky, ground and skyline over it would hide what
  /// was supplied. The seam, the raking light and the label shade are painted
  /// either way — those carry the diptych's geometry and its legibility, and a
  /// backdrop must not be able to take either away with it.
  final bool scenery;

  /// The intensity level's hue: the world is lit by the room it is in, so the
  /// escalation system reaches the scenes without any per-scene colour of its
  /// own (D-M2-16).
  final Color hue;

  /// 0 → this world is the unchosen one (44%), 1 → full.
  final double level;

  /// The stage's current light intensity, so the worlds breathe and dip with
  /// the beat.
  final double light;

  final bool fromLeft;

  /// 0 → untouched, 1 → under the finger. The world's light lifts 6% (M2 §3.1).
  final double press;

  double get _l => level * light * (1 + 0.06 * press);

  /// Where the ground meets the sky in this world, as a fraction of height.
  /// Raised from the first pass. At 0.54–0.70 the ground took the bottom third
  /// of the half and sat empty, and the forms landed exactly where the option
  /// label does. A high horizon gives the sky — which is where the light lives —
  /// the space, and puts the forms low enough to be a place rather than an
  /// obstacle.
  double get _horizon => switch (archetype) {
    SceneArchetype.openHorizon => 0.82,
    SceneArchetype.hills => 0.78,
    SceneArchetype.treeline => 0.80,
    SceneArchetype.city => 0.84,
    SceneArchetype.water => 0.74,
    SceneArchetype.interior => 0.88,
  };

  void paint(Canvas canvas, Rect half) {
    canvas.save();
    canvas.clipRect(half);

    if (scenery) _atmosphere(canvas, half);
    _volumetricLight(canvas, half);
    _labelShade(canvas, half);
    if (scenery) {
      _forms(canvas, half);
      _ground(canvas, half);
      _particulate(canvas, half);
    }
    _haze(canvas, half);

    canvas.restore();
  }

  /// Sky and air: a vertical gradient, warmest and lightest near the horizon on
  /// the lit side, falling to near-black at the top.
  void _atmosphere(Canvas canvas, Rect half) {
    final y = half.top + half.height * _horizon;
    canvas.drawRect(
      half,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(half.center.dx, half.top),
          Offset(half.center.dx, y),
          [
            const Color(0xFF07070A),
            Color.lerp(const Color(0xFF07070A), hue, 0.46 * _l)!,
          ],
        ),
    );

    // AND horizontally, toward the outer edge. Without this the sky is lit from
    // above and the two worlds look like one sky cut in half; with it, each is
    // lit from its own side and the seam is where both of them run out of light.
    canvas.drawRect(
      half,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(fromLeft ? half.left : half.right, half.center.dy),
          Offset(fromLeft ? half.right : half.left, half.center.dy),
          [
            hue.withValues(alpha: (0.30 * _l).clamp(0.0, 1.0)),
            hue.withValues(alpha: 0.0),
          ],
          const [0.0, 0.85],
        ),
    );
  }

  /// A broad, soft band of shade across the sky where the option label sits.
  ///
  /// Text over artwork needs contrast it does not have to be lucky to get
  /// (M2 §1.7). The first attempt put a radial scrim behind the words as a
  /// widget, and it read as exactly what it was: a dark rounded box floating in
  /// the sky. So the shade is part of the WORLD instead — a wide, heavily
  /// blurred band, like cloud across the upper air. It darkens the sky where the
  /// words are and has no edge anywhere.
  void _labelShade(Canvas canvas, Rect half) {
    // Placed against the FULL-BLEED backdrop, not against the interaction band:
    // the diptych runs edge to edge, so the option labels land around a third of
    // the way down the screen rather than a tenth of the way down a half.
    final band = Rect.fromLTRB(
      half.left - half.width * 0.3,
      half.top + half.height * 0.26,
      half.right + half.width * 0.3,
      half.top + half.height * 0.48,
    );
    canvas.drawOval(
      band,
      Paint()
        ..color = const Color(0xFF05050A).withValues(alpha: 0.52)
        ..maskFilter = const ui.MaskFilter.blur(ui.BlurStyle.normal, 34),
    );
  }

  /// The light itself, entering from the outer edge: a broad soft cone plus a
  /// hot core near the edge. This is the material of the renderer — hard
  /// directional light with a short falloff — and the scenes sit inside it.
  void _volumetricLight(Canvas canvas, Rect half) {
    final origin = Offset(
      fromLeft ? half.left - half.width * 0.12 : half.right + half.width * 0.12,
      half.top + half.height * 0.42,
    );
    canvas.drawRect(
      half,
      Paint()
        ..blendMode = BlendMode.plus
        ..shader = ui.Gradient.radial(
          origin,
          half.height * 0.95,
          [
            hue.withValues(alpha: (0.46 * _l).clamp(0.0, 1.0)),
            hue.withValues(alpha: (0.14 * _l).clamp(0.0, 1.0)),
            hue.withValues(alpha: 0.0),
          ],
          const [0.0, 0.38, 1.0],
        ),
    );

    // A few broad rays, so the light has direction as well as presence. Three,
    // widely spaced: any more and it reads as a graphic effect rather than air.
    for (var i = 0; i < 3; i++) {
      final spread = 0.18 + i * 0.22;
      final path = Path()
        ..moveTo(origin.dx, origin.dy)
        ..lineTo(
          fromLeft ? half.right : half.left,
          half.top + half.height * (spread - 0.06),
        )
        ..lineTo(
          fromLeft ? half.right : half.left,
          half.top + half.height * (spread + 0.14),
        )
        ..close();
      canvas.drawPath(
        path,
        Paint()
          ..blendMode = BlendMode.plus
          ..color = hue.withValues(alpha: (0.035 * _l).clamp(0.0, 1.0))
          ..maskFilter = const ui.MaskFilter.blur(ui.BlurStyle.normal, 26),
      );
    }
  }

  /// The world's forms, in three depth layers. Each layer is darker and sharper
  /// than the one behind it, which is what makes the half read as a place with
  /// distance in it rather than a flat picture.
  void _forms(Canvas canvas, Rect half) {
    const layers = 3;
    for (var layer = layers - 1; layer >= 0; layer--) {
      final depth = layer / (layers - 1); // 1 = farthest
      final colour = Color.lerp(
        const Color(0xFF14131A),
        Color.lerp(const Color(0xFF14131A), hue, 0.30 * _l)!,
        depth,
      )!;
      final paint = Paint()
        ..color = colour
        ..maskFilter = depth > 0.5
            ? const ui.MaskFilter.blur(ui.BlurStyle.normal, 3)
            : null;
      _formLayer(canvas, half, layer, depth, paint);
    }
  }

  void _formLayer(
    Canvas canvas,
    Rect half,
    int layer,
    double depth,
    Paint paint,
  ) {
    final y = half.top + half.height * _horizon + layer * half.height * 0.035;
    final path = Path()..moveTo(half.left, half.bottom);

    switch (archetype) {
      case SceneArchetype.openHorizon:
        // Almost nothing: a long low swell. The emptiness is the world.
        path
          ..lineTo(half.left, y + 6)
          ..quadraticBezierTo(
            half.center.dx,
            y - 10 - layer * 4,
            half.right,
            y + 4,
          )
          ..lineTo(half.right, half.bottom);

      case SceneArchetype.hills:
        path.lineTo(half.left, y);
        final steps = 4 + layer;
        for (var i = 0; i <= steps; i++) {
          final t = i / steps;
          final jitter = _formJitter[(layer * 7 + i) % _formJitter.length];
          path.quadraticBezierTo(
            half.left + half.width * (t + 0.5 / steps),
            y - half.height * (0.04 + 0.08 * jitter) * (1.2 - depth * 0.5),
            half.left + half.width * (t + 1 / steps),
            y - half.height * 0.01 * jitter,
          );
        }
        path.lineTo(half.right, half.bottom);

      case SceneArchetype.treeline:
        path.lineTo(half.left, y);
        final count = 7 + layer * 3;
        for (var i = 0; i < count; i++) {
          final x0 = half.left + half.width * (i / count);
          final w = half.width / count;
          final h =
              half.height *
              (0.05 +
                  0.10 * _formJitter[(layer * 5 + i) % _formJitter.length]) *
              (1.2 - depth * 0.4);
          path
            ..lineTo(x0 + w * 0.15, y - h * 0.3)
            ..lineTo(x0 + w * 0.5, y - h)
            ..lineTo(x0 + w * 0.85, y - h * 0.3)
            ..lineTo(x0 + w, y);
        }
        path.lineTo(half.right, half.bottom);

      case SceneArchetype.city:
        path.lineTo(half.left, y);
        final count = 5 + layer * 2;
        for (var i = 0; i < count; i++) {
          final x0 = half.left + half.width * (i / count);
          final w = half.width / count;
          final h =
              half.height *
              (0.06 +
                  0.16 * _formJitter[(layer * 11 + i) % _formJitter.length]) *
              (1.2 - depth * 0.45);
          path
            ..lineTo(x0, y - h)
            ..lineTo(x0 + w * 0.92, y - h)
            ..lineTo(x0 + w * 0.92, y);
        }
        path.lineTo(half.right, half.bottom);

      case SceneArchetype.water:
        // A flat plane: the horizon IS the form. The interest is the light laid
        // across it, drawn in _ground.
        path
          ..lineTo(half.left, y + layer * 2.0)
          ..lineTo(half.right, y + layer * 2.0)
          ..lineTo(half.right, half.bottom);

      case SceneArchetype.interior:
        // An opening in a near wall, seen slightly off-axis, with the light
        // coming through it. The far layer is the view.
        //
        // Corrected after the production-art review: the first version drew the
        // opening as a plain axis-aligned `addRect` in TWO layers at constant
        // insets, which stacked into two concentric uniform-width frames and
        // read as a translucent bordered panel rather than as a room — close to
        // what AP-2 exists to prevent, even though the border itself is a real
        // edge. Three things fix the reading and none of them redesigns the
        // archetype: the opening is now a QUADRILATERAL whose lintel falls away
        // and whose sill rises toward the far jamb, so it has perspective
        // instead of parallel sides; there is ONE wall rather than two nested
        // frames; and the sill runs BELOW the horizon, so the ground plane
        // drawn after this meets the wall instead of leaving the opening
        // floating in it.
        if (layer == 2) {
          path
            ..lineTo(half.left, y)
            ..lineTo(half.right, y)
            ..lineTo(half.right, half.bottom);
        } else if (layer == 1) {
          // No second frame. The depth that layer used to carry is now in the
          // near wall's own taper.
          return;
        } else {
          // Off-axis toward the light: the near jamb is the one the light
          // enters past, so it is the tall edge.
          final near = fromLeft
              ? half.left + half.width * 0.08
              : half.right - half.width * 0.08;
          final far = fromLeft
              ? half.right - half.width * 0.26
              : half.left + half.width * 0.26;
          final lintelNear = half.top + half.height * 0.17;
          final lintelFar = half.top + half.height * 0.27;
          final sillFar = half.top + half.height * (_horizon + 0.04);
          final sillNear = half.top + half.height * (_horizon + 0.10);
          path
            ..lineTo(half.left, half.top)
            ..lineTo(half.right, half.top)
            ..lineTo(half.right, half.bottom)
            ..close()
            ..moveTo(near, lintelNear)
            ..lineTo(far, lintelFar)
            ..lineTo(far, sillFar)
            ..lineTo(near, sillNear)
            ..close();
          // The near wall is a surface in shadow, not a stroke: at the shared
          // form colour it sat barely darker than the sky behind the opening,
          // which is the other half of why the frame read as a border.
          canvas.drawPath(
            path..fillType = PathFillType.evenOdd,
            Paint()
              ..color = Color.lerp(paint.color, const Color(0xFF05050A), 0.55)!
              ..maskFilter = paint.maskFilter,
          );
          return;
        }
    }

    path.close();
    canvas.drawPath(path, paint);
  }

  /// The near ground: the darkest plane, with the light raking across it from
  /// the outer edge. Water gets a specular path instead of a matte one.
  void _ground(Canvas canvas, Rect half) {
    final y = half.top + half.height * _horizon;
    final ground = Rect.fromLTRB(half.left, y, half.right, half.bottom);
    if (ground.height <= 0) return;

    canvas.drawRect(
      ground,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(fromLeft ? ground.left : ground.right, ground.top),
          Offset(fromLeft ? ground.right : ground.left, ground.bottom),
          [
            Color.lerp(const Color(0xFF0A0A0E), hue, 0.22 * _l)!,
            const Color(0xFF060609),
          ],
        ),
    );

    if (archetype == SceneArchetype.water) {
      // A specular run from the light across the plane: the one archetype
      // where the ground is brighter than the sky near the source.
      final x = fromLeft ? ground.left : ground.right;
      canvas.drawRect(
        ground,
        Paint()
          ..blendMode = BlendMode.plus
          ..shader = ui.Gradient.radial(
            Offset(x, ground.top + ground.height * 0.1),
            ground.width * 1.1,
            [
              hue.withValues(alpha: (0.30 * _l).clamp(0.0, 1.0)),
              hue.withValues(alpha: 0.0),
            ],
          ),
      );
      // Broken horizontal glints, so the plane reads as a surface with movement.
      for (var i = 0; i < 9; i++) {
        final t = _formJitter[(i * 3) % _formJitter.length];
        final gy = ground.top + ground.height * (0.08 + i * 0.1);
        final gw = ground.width * (0.12 + 0.3 * t);
        canvas.drawRect(
          Rect.fromLTWH(
            fromLeft
                ? ground.left + ground.width * 0.04 * i
                : ground.right - gw,
            gy,
            gw,
            1.2,
          ),
          Paint()
            ..color = hue.withValues(
              alpha: (0.14 * _l * (1 - i / 9)).clamp(0.0, 1.0),
            ),
        );
      }
    }

    if (archetype == SceneArchetype.city) {
      // Lit apertures: the only place a small bright rectangle is legitimate
      // here, because a window IS one. They are part of the world, never a UI
      // element, and they carry no state.
      for (var i = 0; i < 14; i++) {
        final t = _formJitter[(i * 5) % _formJitter.length];
        final wx = half.left + half.width * (0.08 + 0.84 * t);
        final wy = y - half.height * (0.02 + 0.16 * _formJitter[(i * 7) % 40]);
        canvas.drawRect(
          Rect.fromLTWH(wx, wy, 2.2, 3.4),
          Paint()
            ..color = const Color(
              0xFFFFE6C2,
            ).withValues(alpha: (0.30 * _l * (0.4 + 0.6 * t)).clamp(0.0, 1.0)),
        );
      }
    }
  }

  /// Particulate in the light. Dense near the source, gone by the seam.
  void _particulate(Canvas canvas, Rect half) {
    final p = Paint();
    for (var i = 0; i < _moteAt.length; i++) {
      final o = _moteAt[i];
      final x = half.left + half.width * o.dx;
      final y = half.top + half.height * o.dy;
      // Distance from the light's edge, 0 → at the source.
      final d = fromLeft ? o.dx : 1 - o.dx;
      p.color = hue.withValues(
        alpha: (0.22 * _l * (1 - d) * (1 - d)).clamp(0.0, 1.0),
      );
      canvas.drawCircle(Offset(x, y), _moteSize[i], p);
    }
  }

  /// Aerial haze toward the seam, which is what puts the two worlds at a
  /// distance from each other instead of butting them together.
  void _haze(Canvas canvas, Rect half) {
    canvas.drawRect(
      half,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(fromLeft ? half.left : half.right, half.center.dy),
          Offset(fromLeft ? half.right : half.left, half.center.dy),
          [
            const Color(0x00000000),
            const Color(0xFF05050A).withValues(alpha: 0.72),
          ],
          const [0.45, 1.0],
        ),
    );
  }
}

/// A band of shade along the top of the sky, where the stage chrome sits.
///
/// The same problem as the option label, answered the same way. The back and
/// safety controls sit at the two OUTER edges of the stage — which is exactly
/// where each half's light enters — so measured against the painted sky they
/// came out at 1.5-2.9:1, below the 3.0:1 floor for a non-text control and well
/// below 4.5:1 for the round title. `Scrims.top` alone is tuned for a dark
/// surface and has fallen to roughly 29% by the height the controls occupy. The
/// two controls a user reaches for when they want OUT of a game are not ones to
/// leave at the mercy of where the light happens to fall.
///
/// So the sky is darker up there, the way a sky is darkest at the zenith: a
/// vertical falloff over the top quarter of the stage, with no edge anywhere.
/// No plate, no panel, no blur pane, nothing behind either control — the
/// controls keep their weight and the world absorbs the difference.
///
/// It lives OUTSIDE `ScenePainter` and is called by the diptych as its last
/// act, because the diptych lays its own hard source and a `BlendMode.plus`
/// warm key over each half AFTER the scene paints. Shading inside the scene
/// left the mismatch reveal — where both halves are at full light, so both
/// outer edges are hot — still at 2.7:1. A shade that something later paints
/// over is not a shade.
void paintChromeShade(Canvas canvas, Rect stage) {
  canvas.drawRect(
    stage,
    Paint()
      ..shader = ui.Gradient.linear(
        Offset(stage.center.dx, stage.top),
        Offset(stage.center.dx, stage.top + stage.height * 0.24),
        const [Color(0xF205050A), Color(0x0005050A)],
      ),
  );
}
