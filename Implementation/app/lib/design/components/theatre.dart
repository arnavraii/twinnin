/// CHEMISTRY THEATRE shared foreground pieces (owner's design spec, 2026-12-05, §2.3).
///
/// Small, reusable and token-driven: the chapter marker ("01 / 03 — First Impression"), the section label, the gold
/// progress line, the editorial heading and the 18+ mark. They implement the design system; they never flatten a
/// distinct composition into a generic card (rule 71). Native widgets over a [TheatreBackdrop] — never baked into it.
library;

import 'package:flutter/widgets.dart';

import '../tokens/colours.dart';
import '../tokens/space.dart';
import '../tokens/typography.dart';
import 'brand_gold.dart';

/// "01 / 03 — FIRST IMPRESSION": a quiet gold marker for a chapter of a story. [label] is localized copy.
class TheatreChapterMarker extends StatelessWidget {
  const TheatreChapterMarker({
    required this.index,
    required this.total,
    required this.label,
    super.key,
  });

  final int index;
  final int total;
  final String label;

  @override
  Widget build(BuildContext context) {
    String two(int n) => n.toString().padLeft(2, '0');
    return BrandText(
      '${two(index)} / ${two(total)} — ${label.toUpperCase()}',
      TypeScale.label.copyWith(letterSpacing: 1.2, fontWeight: FontWeight.w600),
      BrandGold.brightGold,
    );
  }
}

/// A small section label in gold capitals ("YOUR SCENES").
class TheatreSectionLabel extends StatelessWidget {
  const TheatreSectionLabel(this.text, {this.trailing, super.key});

  final String text;
  final String? trailing;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Flexible(
          child: BrandText(
            text.toUpperCase(),
            TypeScale.label.copyWith(letterSpacing: 1.4, fontWeight: FontWeight.w600),
            BrandGold.brightGold,
          ),
        ),
        if (trailing != null) ...[
          const SizedBox(width: Space.s2),
          BrandText(trailing!, TypeScale.caption, BrandGold.textSecondary),
        ],
      ],
    ),
  );
}

/// A thin gold progress line; [value] 0..1. Never a percentage, never red.
class TheatreGoldLine extends StatelessWidget {
  const TheatreGoldLine({required this.value, this.height = 3, super.key});

  final double value;
  final double height;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(height),
    child: SizedBox(
      height: height,
      child: Stack(
        fit: StackFit.expand,
        children: [
          const ColoredBox(color: BrandGold.cardEdge),
          FractionallySizedBox(
            alignment: Alignment.centerLeft,
            widthFactor: value.clamp(0.0, 1.0),
            child: const DecoratedBox(
              decoration: BoxDecoration(gradient: BrandGold.sheen),
            ),
          ),
        ],
      ),
    ),
  );
}

/// An editorial serif heading, ivory, optionally with a small gold kicker above it ("Before we begin").
class TheatreHeading extends StatelessWidget {
  const TheatreHeading(this.text, {this.kicker, this.align = TextAlign.start, super.key});

  final String text;
  final String? kicker;
  final TextAlign align;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: align == TextAlign.center ? CrossAxisAlignment.center : CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      if (kicker != null) ...[
        BrandText(
          kicker!.toUpperCase(),
          TypeScale.label.copyWith(letterSpacing: 1.4, fontWeight: FontWeight.w600),
          BrandGold.brightGold,
          align: align,
        ),
        const SizedBox(height: Space.s2),
      ],
      BrandText(
        text,
        TypeScale.displayL,
        BrandGold.headlineIvory,
        header: true,
        isDisplay: true,
        align: align,
      ),
    ],
  );
}

/// The small "18+" mark (Welcome, top right): a thin gold ring around the text.
class TheatreAdultsMark extends StatelessWidget {
  const TheatreAdultsMark({required this.label, super.key});

  /// Localized ("18+"); read to assistive technology as [semantics].
  final String label;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: Space.s2, vertical: Space.s1),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(999),
      border: Border.all(color: BrandGold.edge),
    ),
    child: BrandText(label, TypeScale.label, BrandGold.champagneSolid),
  );
}
