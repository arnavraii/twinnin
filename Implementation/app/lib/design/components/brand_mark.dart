/// The approved brand marks — drawn, never a glyph (CR-034, rules 29, 37, 75).
///
/// The M6 approval wrote the two branded outcome strings with a leading ✨ and
/// ⚡. Rule 29 permits no emoji in UI copy, and CR-034 resolved the conflict by
/// separating copy from artwork: the sentence carries no pictograph, and the
/// sparkle and spark live on as **drawn artwork beside it**.
///
/// Three properties are load-bearing, not decoration:
///
/// * **Never a text emoji anywhere** — not in a string, a label, a tooltip, a
///   notification body or a store listing. This is a painter, so there is no
///   codepoint to leak into one.
/// * **Never the sole carrier of meaning.** Each mark is `excludeSemantics`,
///   and every sentence it accompanies must read correctly with the mark
///   absent. A screen reader hears the sentence, which is the whole message.
/// * **Token-driven.** Colour comes from the surface, size from the icon scale.
///   Nothing here is a literal (rule 71).
///
/// Reduced motion is honoured by having **no motion at all**: these are static
/// marks. Where a future animated treatment is wanted, rule 37 applies — the
/// copy inherits the job the motion was doing.
library;

import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../surface.dart';
import '../tokens/shape.dart';

/// A four-point sparkle, as drawn artwork.
///
/// Used beside the positive outcome. It is a brand mark and **not** a reward
/// badge: there is no burst, no confetti and no casino treatment, because there
/// is no gamification layer to reward (rule 25).
class SparkleMark extends StatelessWidget {
  const SparkleMark({this.size = IconSpec.prominent, this.tone, super.key});

  final double size;

  /// Defaults to the surface's action accent. At most ONE accent-filled element
  /// per screen (rule 22), so a screen using this mark does not also fill a
  /// button with the accent.
  final Color? tone;

  @override
  Widget build(BuildContext context) {
    final surface = SurfaceScope.of(context);
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: size,
        child: CustomPaint(painter: _SparklePainter(tone ?? surface.action)),
      ),
    );
  }
}

class _SparklePainter extends CustomPainter {
  const _SparklePainter(this.tone);

  final Color tone;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;

    // Four tapered points, long on the vertical and horizontal axes and a
    // smaller pair at 45°, so the mark reads as light rather than as a star
    // shape. Drawn as one path: a stroke would need a width, and a width here
    // would be a hardcoded dimension.
    final path = Path();
    void point(double angle, double length, double waist) {
      final tip = Offset(
        c.dx + math.cos(angle) * length,
        c.dy + math.sin(angle) * length,
      );
      final left = Offset(
        c.dx + math.cos(angle + math.pi / 2) * waist,
        c.dy + math.sin(angle + math.pi / 2) * waist,
      );
      final right = Offset(
        c.dx + math.cos(angle - math.pi / 2) * waist,
        c.dy + math.sin(angle - math.pi / 2) * waist,
      );
      path
        ..moveTo(c.dx, c.dy)
        ..lineTo(left.dx, left.dy)
        ..quadraticBezierTo(tip.dx, tip.dy, right.dx, right.dy)
        ..close();
    }

    for (var i = 0; i < 4; i++) {
      point(i * math.pi / 2, r, r * 0.16);
    }
    for (var i = 0; i < 4; i++) {
      point(math.pi / 4 + i * math.pi / 2, r * 0.42, r * 0.09);
    }

    canvas.drawPath(path, Paint()..color = tone);
  }

  @override
  bool shouldRepaint(_SparklePainter old) => old.tone != tone;
}
