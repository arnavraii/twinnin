/// The ruled list — M3-Screen-Designs §2.2.
///
/// `C3-AgeCheck` establishes this as **the pattern for every "here is what
/// happens" surface in the product**: hairline-ruled rows, each with an icon, a
/// bold line and a plain line. No boxes.
///
/// The hairlines are legitimate under AP-2 because the rules are **real edges
/// between list items** — which is the one permitted use. A hairline drawn around
/// a group to contain it would not be.
library;

import 'package:flutter/widgets.dart';

import '../surface.dart';
import '../tokens/shape.dart';
import '../tokens/space.dart';
import 'text.dart';

class RuledClaim {
  const RuledClaim({
    required this.icon,
    required this.claim,
    required this.detail,
  });

  final IconData icon;

  /// The bold line — what happens.
  final String claim;

  /// The plain line — the consequence, in body copy rather than fine print.
  final String detail;
}

class RuledList extends StatelessWidget {
  const RuledList({required this.claims, super.key});

  final List<RuledClaim> claims;

  @override
  Widget build(BuildContext context) {
    final surface = SurfaceScope.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < claims.length; i++) ...[
          if (i > 0) Container(height: 1, color: surface.hairline),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: Space.s5),
            child: _Row(claim: claims[i]),
          ),
        ],
      ],
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.claim});

  final RuledClaim claim;

  @override
  Widget build(BuildContext context) {
    final surface = SurfaceScope.of(context);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(claim.icon, size: IconSpec.standard, color: surface.inkMid),
        const SizedBox(width: Space.s4),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TwinninText.label(claim.claim),
              const SizedBox(height: Space.s1),
              TwinninText.body(claim.detail, ink: InkLevel.mid),
            ],
          ),
        ),
      ],
    );
  }
}

/// The label/value table — M3-Screen-Designs §2.3.
///
/// `C4-Consent` presents purpose, captured, kept-for and never as a four-row
/// table with small uppercase labels. **Deliberately dry: it reads like a
/// disclosure because it is one.**
///
/// A row may carry a [note] beneath its value — which is how the retention row
/// shows a policy placeholder with "rendered from policy, never hardcoded"
/// beneath it. The placeholder *is* the design, because M0 C16 has not set the
/// period, and rule 45 forbids compiling one in.
class LabelValueRow {
  const LabelValueRow({required this.label, required this.value, this.note});

  final String label;
  final String value;
  final String? note;
}

class LabelValueTable extends StatelessWidget {
  const LabelValueTable({required this.rows, super.key});

  final List<LabelValueRow> rows;

  @override
  Widget build(BuildContext context) {
    final surface = SurfaceScope.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < rows.length; i++) ...[
          if (i > 0) Container(height: 1, color: surface.hairline),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: Space.s4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Small uppercase labels. Uppercasing is presentational, so it
                // happens here and not in the .arb strings — a localised string
                // that is already uppercase cannot be rendered any other way, and
                // fr-CA capitalisation conventions differ.
                TwinninText.caption(
                  rows[i].label.toUpperCase(),
                  ink: InkLevel.lo,
                ),
                const SizedBox(height: Space.s2),
                TwinninText.bodyL(rows[i].value),
                if (rows[i].note != null) ...[
                  const SizedBox(height: Space.s1),
                  TwinninText.caption(rows[i].note!, ink: InkLevel.lo),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}
