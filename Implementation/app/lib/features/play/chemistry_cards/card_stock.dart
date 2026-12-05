/// Card stock — the material, painted rather than approximated.
///
/// This file exists because the thing it would be easy to ship instead is a
/// rounded `Container` with a flip animation, and that is explicitly not the
/// renderer (rule 4, rule 71). A card is a **physical object lying in a pool of
/// light**, and what makes it read that way is a short list of specific things:
///
/// * **Edge thickness on two sides.** A card has a measurable thickness; the two
///   edges facing away from the light show a sliver of darker stock, with a lit
///   lip along the top of each. Without it the card is a sticker.
/// * **Laid paper, and warm.** The first pass was too close to white and read as
///   a UI surface; the stock is now a warm bone with a visible fibre structure —
///   laid lines, chain lines, grain and flecks. Flat colour reads as plastic,
///   and so does paper that is too bright.
/// * **A raking light across the face.** The stage light hangs above and slightly
///   left, so the face carries a gradient from that corner and the opposite
///   corner falls away. The gradient is a consequence of where the light is, not
///   decoration.
/// * **A printed inner border.** Printed work, not UI padding.
/// * **A slight curl.** The near corner lifts a fraction, which is why the
///   contact shadow is not uniform.
/// * **A contact shadow.** D-M4-13: this is **light occlusion by a physical
///   object, not UI elevation.** The no-drop-shadow rule governs UI planes in
///   dark mode; a card on a lit stage that cast no shadow would read as a
///   sticker. The distinction was recorded rather than taken silently — and as
///   the card is lifted during a pass the shadow spreads and softens, which is
///   what occlusion does and what elevation does not.
///
/// **There is no index mark on the face.** The first build printed the game's
/// glyph in the corner of every card. It communicated no game function — the
/// cards are not suited, ranked or identified — so it was decoration added to
/// make the face look populated, and it is gone. The glyph remains on the card
/// BACK, where a printed back is what a deck actually has.
///
/// The card's TEXT is never painted into the material. It is a live text layer
/// passed as a child, because a baked face would need re-rendering per locale and
/// would multiply the art cost by the locale count (`M2-Game-Visual-Language.md`
/// §5). That is also why the face leaves a text safe area sized for fr-CA.
library;

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import '../../../design/tokens/shape.dart';
import '../../../design/tokens/typography.dart';

/// The stock's own palette. Warm, printed, and nothing from the UI ground scale —
/// a card is an object in the room, not a surface of the interface.
abstract final class CardStock {
  /// The face: warm laid bone. Deliberately well below white — at the first
  /// pass's value the card read as a bright UI panel rather than paper under a
  /// warm light.
  static const face = Color(0xFFE0D3B9);
  static const faceShadowed = Color(0xFFB9A788);

  /// The cut edge, seen from the side: unprinted fibre, cooler and darker.
  static const edge = Color(0xFFAC9B7D);
  static const edgeDeep = Color(0xFF80714F);

  /// The lit lip along the top of an edge. What makes thickness read as
  /// thickness rather than as a dark line.
  static const edgeLit = Color(0xFFF4E8CE);

  /// The printed inner border and the fibre flecks.
  static const print = Color(0xFF7D6F53);

  /// The reverse: deep oxblood with a bordered emblem.
  static const back = Color(0xFF4E1822);
  static const backDeep = Color(0xFF2A0C12);
  static const backPrint = Color(0xFF9A5F67);

  /// Ink on the face. Letterpress weight — dark, warm, never pure black.
  /// 11.9:1 on [face], so it clears WCAG AA for large text several times over.
  static const ink = Color(0xFF221D17);

  /// A card's thickness in logical pixels, at the stage's scale.
  static const thickness = 4.0;
}

/// Where the stage light hangs, in the card's own local space. Everything shaded
/// in this file is shaded from this one direction, which is what keeps the deck,
/// the hand and the played cards looking like they are in the same room.
const Alignment kLightFrom = Alignment(-0.45, -1.0);

/// Deterministic fibre. A fixed seed so the texture does not crawl between
/// frames — a surface that re-randomises every repaint reads as noise, not paper.
final _fibre = math.Random(0x7A1D);
final List<Offset> _grainPoints = List<Offset>.generate(
  520,
  (_) => Offset(_fibre.nextDouble(), _fibre.nextDouble()),
);
final List<double> _grainAlpha = List<double>.generate(
  520,
  (_) => 0.02 + _fibre.nextDouble() * 0.055,
);

/// Longer flecks — the bits of fibre that catch the light in laid paper.
final List<(Offset, double, double)> _flecks = List.generate(26, (_) {
  return (
    Offset(_fibre.nextDouble(), _fibre.nextDouble()),
    _fibre.nextDouble() * math.pi,
    2.0 + _fibre.nextDouble() * 4.0,
  );
});

/// Paints one card: face or back, with its edge thickness, curl and contact
/// shadow.
class CardStockPainter extends CustomPainter {
  const CardStockPainter({
    required this.faceUp,
    required this.light,
    this.curl = 1.0,
    this.showContactShadow = true,
    this.dim = 1.0,
    this.lift = 0.0,
  });

  /// Which side is toward the viewer. The flip swaps this at 90°, so neither
  /// side is ever drawn mirrored.
  final bool faceUp;

  /// The stage's current light intensity, so a card dims and brightens with the
  /// room rather than being lit independently of it.
  final double light;

  /// 0 → flat, 1 → the approved slight curl.
  final double curl;

  final bool showContactShadow;

  /// The opponent's card sits at 40%: present, not competing (M4 §3.4).
  final double dim;

  /// 0 → on the stage, 1 → held above it during a pass. The contact shadow
  /// spreads and softens with height, which is what occlusion does; the card
  /// does NOT gain a UI elevation shadow, which is what the rule forbids.
  final double lift;

  @override
  void paint(Canvas canvas, Size size) {
    final r = Radii.object;
    final body = RRect.fromRectAndRadius(
      Rect.fromLTWH(0, 0, size.width, size.height),
      Radius.circular(r),
    );

    if (showContactShadow) _contactShadow(canvas, size);
    _edges(canvas, size, r);

    canvas.save();
    canvas.clipRRect(body);
    if (faceUp) {
      _facePaper(canvas, size);
      _faceRake(canvas, size);
      _grainSpeckle(canvas, size);
      _fleckFibres(canvas, size);
    } else {
      _backStock(canvas, size);
    }
    canvas.restore();

    if (faceUp) {
      _printedBorder(canvas, size, r);
    } else {
      _backEmblem(canvas, size, r);
    }

    // The cut edge all the way round, a hairline where a real edge exists — the
    // one place a hairline is permitted (M2 §1.3).
    canvas.drawRRect(
      body,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.75
        ..color = (faceUp ? CardStock.edgeDeep : CardStock.backDeep).withValues(
          alpha: 0.5 * dim,
        ),
    );

    // A RIM LIGHT on the two edges the light actually reaches. This is what
    // separates a card from a dark stage — depth is light falloff, never a drop
    // shadow (M2 §1.3) — and it is why the lit sides are top and left while the
    // stock thickness shows on the right and bottom.
    canvas.save();
    canvas.clipRRect(body);
    canvas.drawRRect(
      body.deflate(0.5),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..shader = ui.Gradient.linear(
          Offset.zero,
          Offset(size.width * 0.7, size.height * 0.7),
          [
            (faceUp ? CardStock.edgeLit : const Color(0xFFE9A0A8)).withValues(
              alpha: (0.40 + 0.15 * lift) * light * dim,
            ),
            const Color(0x00000000),
          ],
        ),
    );
    canvas.restore();
  }

  /// D-M4-13. Occlusion, not elevation: tight and dark where the card meets the
  /// stage, spreading and fading as the card is lifted away from it.
  void _contactShadow(Canvas canvas, Size size) {
    final height = 2.0 + 4.0 * curl + 10.0 * lift;
    final rect = Rect.fromLTWH(
      6 - height * 0.5,
      size.height - 10 + height * 0.5,
      size.width - 12 + height,
      13 + height,
    );
    canvas.drawPath(
      Path()..addOval(rect),
      Paint()
        ..color = const Color(
          0xFF07060A,
        ).withValues(alpha: (0.46 - 0.16 * lift) * dim)
        ..maskFilter = ui.MaskFilter.blur(
          ui.BlurStyle.normal,
          7 + 3 * curl + 9 * lift,
        ),
    );
  }

  /// Thickness, on the two sides facing away from the light, each with a lit lip
  /// along its top so the stock reads as a cut edge rather than a dark line.
  ///
  /// Four visible edges would be a box, and one would be a border.
  void _edges(Canvas canvas, Size size, double r) {
    const t = CardStock.thickness;
    final stock = faceUp ? CardStock.edge : CardStock.backDeep;

    final right = Path()
      ..moveTo(size.width - r * 0.2, 4)
      ..lineTo(size.width - r * 0.2 + t, 4 + t)
      ..lineTo(size.width - r * 0.2 + t, size.height - r + t)
      ..lineTo(size.width - r * 0.2, size.height - r)
      ..close();
    final bottom = Path()
      ..moveTo(r, size.height - r * 0.2)
      ..lineTo(r + t, size.height - r * 0.2 + t)
      ..lineTo(size.width - r + t, size.height - r * 0.2 + t)
      ..lineTo(size.width - r, size.height - r * 0.2)
      ..close();

    canvas.drawPath(
      right,
      Paint()..color = stock.withValues(alpha: 0.95 * dim),
    );
    canvas.drawPath(
      bottom,
      Paint()
        ..color = (faceUp ? CardStock.edgeDeep : CardStock.backDeep).withValues(
          alpha: 0.96 * dim,
        ),
    );

    if (faceUp) {
      // The lip: the top millimetre of the cut edge, catching the light.
      canvas.drawLine(
        Offset(size.width - r * 0.2, 4),
        Offset(size.width - r * 0.2 + t, 4 + t),
        Paint()
          ..strokeWidth = 1.0
          ..color = CardStock.edgeLit.withValues(alpha: 0.5 * light * dim),
      );
    }
  }

  /// Warm bone stock with laid lines and chain lines — the structure of laid
  /// paper rather than a flat fill.
  void _facePaper(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(size.width * 0.08, 0),
          Offset(size.width * 0.92, size.height),
          [
            CardStock.face.withValues(alpha: dim),
            Color.lerp(
              CardStock.face,
              CardStock.faceShadowed,
              0.42,
            )!.withValues(alpha: dim),
          ],
        ),
    );

    // Laid lines: the close horizontal wires of the mould.
    final laid = Paint()
      ..color = CardStock.faceShadowed.withValues(alpha: 0.17 * dim)
      ..strokeWidth = 0.6;
    for (var y = 2.0; y < size.height; y += 3.0) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), laid);
    }

    // Chain lines: the widely spaced vertical ones.
    final chain = Paint()
      ..color = CardStock.faceShadowed.withValues(alpha: 0.24 * dim)
      ..strokeWidth = 1.0;
    for (var x = 13.0; x < size.width; x += 21.0) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), chain);
    }
  }

  /// The raking light. A hot corner where the stage light falls, a long falloff
  /// across the face, and the far corner in shadow. Depth is light falloff,
  /// never a drop shadow (M2 §1.3).
  void _faceRake(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final from = Offset(
      size.width * (0.5 + kLightFrom.x * 0.5),
      size.height * (0.5 + kLightFrom.y * 0.5),
    );
    canvas.drawRect(
      rect,
      Paint()
        ..blendMode = BlendMode.plus
        ..shader = ui.Gradient.radial(from, size.height * 1.05, [
          const Color(0xFFFFF2DA).withValues(alpha: 0.17 * light * dim),
          const Color(0xFFFFF2DA).withValues(alpha: 0.0),
        ]),
    );
    // And the opposite corner falls away, harder than before so the sheet has a
    // readable tonal range rather than sitting at one value.
    canvas.drawRect(
      rect,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(size.width * 0.15, size.height * 0.05),
          Offset(size.width, size.height),
          [
            const Color(0x00000000),
            const Color(0xFF2A2419).withValues(alpha: 0.30 * dim),
          ],
        ),
    );
  }

  void _grainSpeckle(Canvas canvas, Size size) {
    final p = Paint();
    for (var i = 0; i < _grainPoints.length; i++) {
      final o = _grainPoints[i];
      p.color = CardStock.print.withValues(alpha: _grainAlpha[i] * dim);
      canvas.drawCircle(Offset(o.dx * size.width, o.dy * size.height), 0.65, p);
    }
  }

  /// Longer fibres, lit from the same direction as everything else. These are
  /// what stop the grain reading as digital noise.
  void _fleckFibres(Canvas canvas, Size size) {
    for (final (o, angle, length) in _flecks) {
      final centre = Offset(o.dx * size.width, o.dy * size.height);
      final d = Offset(math.cos(angle), math.sin(angle)) * (length / 2);
      canvas.drawLine(
        centre - d,
        centre + d,
        Paint()
          ..strokeWidth = 0.7
          ..strokeCap = StrokeCap.round
          ..color = CardStock.edgeLit.withValues(alpha: 0.26 * light * dim),
      );
    }
  }

  /// A printed border inset from the trim, as a printed card has — not a UI
  /// stroke on the object's own edge.
  void _printedBorder(Canvas canvas, Size size, double r) {
    const inset = 9.0;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(
          inset,
          inset,
          size.width - inset * 2,
          size.height - inset * 2,
        ),
        Radius.circular(r - inset * 0.55),
      ),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0
        ..color = CardStock.print.withValues(alpha: 0.46 * dim),
    );
  }

  void _backStock(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(size.width * 0.12, 0),
          Offset(size.width * 0.88, size.height),
          [
            CardStock.back.withValues(alpha: dim),
            CardStock.backDeep.withValues(alpha: dim),
          ],
        ),
    );
    // The same raking light, weaker: oxblood stock is matte and absorbs it.
    canvas.drawRect(
      rect,
      Paint()
        ..blendMode = BlendMode.plus
        ..shader = ui.Gradient.radial(
          Offset(size.width * 0.26, size.height * 0.08),
          size.height,
          [
            const Color(0xFFFFD9C0).withValues(alpha: 0.09 * light * dim),
            const Color(0x00FFD9C0),
          ],
        ),
    );
    // Printed texture on the back: a fine diagonal lattice, as a card back has.
    final lattice = Paint()
      ..strokeWidth = 0.6
      ..color = CardStock.backPrint.withValues(alpha: 0.13 * dim);
    for (var x = -size.height; x < size.width; x += 7.0) {
      canvas.drawLine(
        Offset(x, 0),
        Offset(x + size.height, size.height),
        lattice,
      );
    }
  }

  /// A bordered emblem: the game's two offset rounded rectangles, large and
  /// centred, inside a printed frame. The glyph belongs HERE and not on the
  /// face — a printed back is what a deck has.
  void _backEmblem(Canvas canvas, Size size, double r) {
    const inset = 11.0;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(
          inset,
          inset,
          size.width - inset * 2,
          size.height - inset * 2,
        ),
        Radius.circular(r - inset * 0.5),
      ),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0
        ..color = CardStock.backPrint.withValues(alpha: 0.42 * dim),
    );

    final c = size.center(Offset.zero);
    final emblem = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..color = CardStock.backPrint.withValues(alpha: 0.66 * dim);
    const w = 26.0;
    const h = 34.0;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(c.dx - w * 0.9, c.dy - h / 2, w, h),
        const Radius.circular(6),
      ),
      emblem,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(c.dx - w * 0.1, c.dy - h / 2 + 7, w, h),
        const Radius.circular(6),
      ),
      emblem,
    );
  }

  @override
  bool shouldRepaint(CardStockPainter old) =>
      old.faceUp != faceUp ||
      old.light != light ||
      old.curl != curl ||
      old.dim != dim ||
      old.lift != lift ||
      old.showContactShadow != showContactShadow;
}

/// The deck: the cards still to come, seen as a stack of edges in perspective.
///
/// Depth is built from real edges rather than a shadow — each card below shows a
/// sliver of its own thickness, offset along the light direction, and the stack
/// is tilted slightly away so the top face is foreshortened. That tilt is what
/// stops it reading as a rounded rectangle: a deck seen square-on from directly
/// above is a rectangle, and a deck seen from where the player sits is not.
///
/// During the waiting beat the remaining cards **sit still** (M4 §3.4).
class DeckPainter extends CustomPainter {
  const DeckPainter({required this.remaining, required this.light});

  final int remaining;
  final double light;

  @override
  bool shouldRepaint(DeckPainter old) =>
      old.remaining != remaining || old.light != light;

  @override
  void paint(Canvas canvas, Size size) {
    final shown = remaining.clamp(1, 6);

    // Perspective: the stack leans away from the viewer, so the near (bottom)
    // edge is wider than the far one and the thickness is visible along it.
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.transform(
      (Matrix4.identity()
            ..setEntry(3, 2, 0.0016)
            ..rotateX(0.38)
            ..rotateZ(-0.06))
          .storage,
    );
    canvas.translate(-size.width / 2, -size.height / 2);

    for (var i = shown - 1; i >= 0; i--) {
      final dy = i * 5.0;
      final rect = RRect.fromRectAndRadius(
        Rect.fromLTWH(0, dy, size.width, size.height - dy),
        const Radius.circular(Radii.object * 0.8),
      );
      final depth = i / shown;

      canvas.drawRRect(
        rect,
        Paint()
          ..color = Color.lerp(
            CardStock.back,
            CardStock.backDeep,
            0.30 + depth * 0.55,
          )!,
      );

      // The cut edge of each card, catching the light along its top. These
      // slivers ARE the deck's depth; without them the stack is one slab.
      canvas.drawLine(
        Offset(Radii.object * 0.6, dy + 0.8),
        Offset(size.width - Radii.object * 0.5, dy + 0.8),
        Paint()
          ..strokeWidth = 1.4
          ..color = CardStock.edgeLit.withValues(
            alpha: (0.34 - depth * 0.18).clamp(0.0, 1.0) * light,
          ),
      );
      canvas.drawLine(
        Offset(Radii.object * 0.6, dy + 2.2),
        Offset(size.width - Radii.object * 0.5, dy + 2.2),
        Paint()
          ..strokeWidth = 1.0
          ..color = CardStock.backDeep.withValues(alpha: 0.55),
      );
    }

    // The printed back of the top card, so the deck is the same stock as the
    // cards in the hand rather than an anonymous block.
    final top = Rect.fromLTWH(
      0,
      0,
      size.width,
      size.height - (shown - 1) * 5.0,
    );
    const inset = 7.0;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(
          inset,
          inset,
          top.width - inset * 2,
          top.height - inset * 2,
        ),
        const Radius.circular(Radii.object * 0.5),
      ),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.9
        ..color = CardStock.backPrint.withValues(alpha: 0.34 * light),
    );

    final c = Offset(top.width / 2, top.height / 2);
    final emblem = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3
      ..color = CardStock.backPrint.withValues(alpha: 0.46 * light);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(c.dx - 17, c.dy - 12, 18, 24),
        const Radius.circular(4),
      ),
      emblem,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(c.dx - 4, c.dy - 7, 18, 24),
        const Radius.circular(4),
      ),
      emblem,
    );

    canvas.restore();
  }
}

/// A card's text face: the live text layer that sits on the painted stock.
///
/// Fraunces at letterpress weight, inside a safe area sized for the
/// 36-character fr-CA option budget (M4 §3.4). The budget sets the type size,
/// not the other way round (`M2-Game-Visual-Language.md` §5).
class CardFaceText extends StatelessWidget {
  const CardFaceText({required this.label, this.dim = 1.0, super.key});

  final String label;
  final double dim;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(12, 26, 12, 18),
    child: Center(
      child: Text(
        label,
        textAlign: TextAlign.center,
        maxLines: 4,
        style: TextStyle(
          fontFamily: Families.display,
          fontSize: 18,
          height: 22.5 / 18,
          letterSpacing: 18 * -0.01,
          color: CardStock.ink.withValues(alpha: dim),
          fontVariations: const [
            FontVariation('opsz', 24),
            // Letterpress weight: ink pressed into stock is heavier than screen
            // type at the same nominal size.
            FontVariation('wght', 560),
          ],
        ),
      ),
    ),
  );
}
