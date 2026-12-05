/// One tappable row in an editorial list.
///
/// **Ruled rows, never cards** (rule 33, M3). A list of places, interests or
/// options is an editorial list: hairline-separated rows with the weight in the
/// type, not a stack of bordered containers. There is no general-purpose card in
/// this product (rule 22), and this is the shared primitive that keeps three
/// screens from each inventing one.
///
/// It implements the design system without flattening distinct compositions
/// (rule 71): it is a row, and a row is the same everywhere it appears.
library;

import 'package:flutter/material.dart' show Icons;
import 'package:flutter/widgets.dart';

import '../../design/tokens/colours.dart';
import '../../design/tokens/space.dart';
import '../../design/tokens/typography.dart';

class ChoiceRow extends StatelessWidget {
  const ChoiceRow({
    required this.title,
    required this.onTap,
    this.detail,
    this.selected = false,
    this.showMark = false,
    super.key,
  });

  final String title;
  final String? detail;
  final VoidCallback? onTap;

  /// Selection is carried by the SAME row, brighter — not by a tick, a badge or
  /// a second control. Chosen and unchosen are the one thing that differs.
  final bool selected;

  /// A CHECK GLYPH beside a selected row, for lists where WHICH row is chosen must be
  /// unmistakable rather than inferred from brightness — the venue picker's area and kind
  /// of place (M9-B.1). Off by default, so every other list keeps its composition. A glyph
  /// from the icon font, never an emoji (rule 29); the row's `selected` semantics are
  /// what a screen reader announces.
  final bool showMark;

  @override
  Widget build(BuildContext context) {
    final brightness = MediaQuery.platformBrightnessOf(context);
    final detailText = detail;
    // CR-065 app-wide: on dark, a SELECTED row is gold (its check mark too); the mark and the brighter weight keep it
    // from being colour alone.
    final selectedInk = brightness == Brightness.dark
        ? BrandGold.light
        : Inks.hi.of(brightness);
    final markSize = MediaQuery.textScalerOf(
      context,
    ).scale(20).clamp(20.0, 32.0);
    return Semantics(
      button: onTap != null,
      selected: selected,
      label: detailText == null ? title : '$title. $detailText',
      // THE LABEL IS THE WHOLE ANNOUNCEMENT — title and detail already. Without this the
      // visible text added them again and a screen reader read every row twice (M9-B.1).
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Container(
          constraints: const BoxConstraints(minHeight: 56),
          padding: const EdgeInsets.symmetric(vertical: Space.s3),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                // A hairline only where a real edge exists (rule 22).
                color: Inks.faint.of(brightness).withValues(alpha: 0.28),
                width: 0.5,
              ),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (showMark)
                    // A FIXED SLOT, so marked and unmarked rows keep one left edge.
                    // SCALED WITH THE TEXT it marks (to 32dp), so at 180% the mark
                    // is not a small afterthought beside large type.
                    SizedBox(
                      width: 8 + markSize,
                      child: selected
                          ? Icon(
                              Icons.check,
                              size: markSize,
                              color: selectedInk,
                            )
                          : null,
                    ),
                  Expanded(
                    child: Text(
                      title,
                      style: TypeScale.bodyL.copyWith(
                        color: selected ? selectedInk : Inks.mid.of(brightness),
                      ),
                    ),
                  ),
                ],
              ),
              if (detailText != null) ...[
                const SizedBox(height: 2),
                Padding(
                  // THE DETAIL SHARES THE TITLE'S LEFT EDGE, mark slot or not (M9-C was the
                  // first marked list with details, and showed them out of line).
                  padding: EdgeInsets.only(left: showMark ? 8 + markSize : 0),
                  child: Text(
                    detailText,
                    style: TypeScale.caption.copyWith(
                      color: Inks.lo.of(brightness),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
