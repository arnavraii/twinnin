/// A destination made of light.
///
/// Some renderers need somewhere to put something: Chemistry Cards passes a card
/// to the shared centre, Red/Green Flag plants a flag in a scenario, Guess Me
/// sends a prediction across the mirror line. All three need the player to see
/// **where** before they can aim at it.
///
/// **The thing it must not be is a drop zone.** A dashed rectangle, a bordered
/// target, a rounded container that lights up — every one of those is the generic
/// component this product does not have (rules 4, 22, 71), and a border on a
/// Theatre stage would be the first one in the system. So the destination is
/// built from the vocabulary the stage already speaks:
///
///   * **light concentration** — the pool gathers where the object is going;
///   * **a floor** — a shallow ellipse of light, which is what gives the stage a
///     surface for an object to land on and why the card can look lifted above
///     it rather than floating in a void;
///   * **response** — it tightens and brightens as the object approaches, so the
///     feedback is the room reacting rather than a target switching on.
///
/// It appears only when there is something to place, and fades back when the
/// placing is done. A permanent glow in the middle of the stage would read as
/// decoration, and decoration on a Theatre surface is what AP-? calls a prop.
library;

import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

class DestinationLightPainter extends CustomPainter {
  const DestinationLightPainter({
    required this.centre,
    required this.radius,
    required this.presence,
    required this.pull,
    required this.hue,
    required this.light,
  });

  /// Where the object is going, in the painter's own coordinates.
  final Offset centre;

  /// The capture threshold. The destination is drawn to this size so that what
  /// the player sees IS the region that captures — a halo larger or smaller than
  /// the threshold would teach the wrong aim.
  final double radius;

  /// 0 → nothing to place, 1 → an object is in hand.
  final double presence;

  /// 0 → far, 1 → inside the threshold.
  final double pull;

  /// The intensity level's hue. The destination is the stage's own light
  /// gathering, not a second colour introduced for the occasion.
  final Color hue;

  /// The stage's current light intensity, so the destination breathes and dips
  /// with the room rather than holding steady through a beat.
  final double light;

  @override
  void paint(Canvas canvas, Size size) {
    if (presence <= 0.01) return;

    final a = presence.clamp(0.0, 1.0);
    // Tightens as the object approaches: the same closing-in the intensity
    // system uses for escalation, at the scale of a single gesture.
    final r = radius * (1.35 - 0.25 * pull);
    final warmth = 0.16 + 0.22 * pull;

    // The concentration.
    canvas.drawCircle(
      centre,
      r,
      Paint()
        ..shader = ui.Gradient.radial(
          centre,
          r,
          [
            hue.withValues(alpha: warmth * a * light),
            hue.withValues(alpha: warmth * 0.35 * a * light),
            hue.withValues(alpha: 0.0),
          ],
          const [0.0, 0.45, 1.0],
        ),
    );

    // The floor: a shallow ellipse of light under the destination. This is what
    // the card lands ON, and it is the reason a lifted card reads as lifted.
    final floor = Rect.fromCenter(
      center: centre.translate(0, radius * 0.52),
      width: radius * (2.05 + 0.25 * pull),
      height: radius * (0.52 + 0.10 * pull),
    );
    canvas.drawOval(
      floor,
      Paint()
        ..shader = ui.Gradient.radial(floor.center, floor.width / 2, [
          hue.withValues(alpha: (0.20 + 0.18 * pull) * a * light),
          hue.withValues(alpha: 0.0),
        ])
        ..maskFilter = const ui.MaskFilter.blur(ui.BlurStyle.normal, 10),
    );
  }

  @override
  bool shouldRepaint(DestinationLightPainter old) =>
      old.presence != presence ||
      old.pull != pull ||
      old.light != light ||
      old.centre != centre ||
      old.radius != radius ||
      old.hue != hue;
}
