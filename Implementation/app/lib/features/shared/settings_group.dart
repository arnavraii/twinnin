/// A titled group of rows in one charcoal, gold-edged panel — TWINNIN UI redesign §3.4 / §3.5 (2026-12-01).
///
/// Shared by the You tab and the Safety Centre so both read as one system. Each row is a gold glyph in a dark circle,
/// a title, an optional detail line and a chevron; 64 dp minimum; one semantic button per row. A row with no
/// `onTap` is an INFORMATION row: no chevron, not a button, never a control that does nothing.
library;

import 'package:flutter/material.dart' show Icons;
import 'package:flutter/widgets.dart';

import '../../design/components/brand_gold.dart';
import '../../design/tokens/colours.dart';
import '../../design/tokens/shape.dart';
import '../../design/tokens/space.dart';
import '../../design/tokens/typography.dart';

/// One entry in a grouped section.
class GroupItem {
  const GroupItem(this.icon, this.title, this.detail, this.onTap);

  final IconData icon;
  final String title;
  final String? detail;

  /// Null makes this an information row.
  final VoidCallback? onTap;
}

class SettingsGroup extends StatelessWidget {
  const SettingsGroup({required this.title, required this.items, super.key});

  final String? title;
  final List<GroupItem> items;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: Space.s5),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (title != null)
          Padding(
            padding: const EdgeInsets.only(left: Space.s1, bottom: Space.s2),
            child: Semantics(
              header: true,
              child: BrandText(
                title!.toUpperCase(),
                TypeScale.label,
                BrandGold.textSecondary,
              ),
            ),
          ),
        Container(
          decoration: BoxDecoration(
            color: BrandGold.card,
            borderRadius: BorderRadius.circular(Radii.object),
            border: Border.all(color: BrandGold.cardEdge),
          ),
          child: Column(
            children: [
              for (var i = 0; i < items.length; i++) ...[
                if (i > 0)
                  Container(
                    height: 0.5,
                    margin: const EdgeInsets.only(left: 64),
                    color: BrandGold.cardEdge,
                  ),
                _GroupRow(
                  item: items[i],
                  first: i == 0,
                  last: i == items.length - 1,
                ),
              ],
            ],
          ),
        ),
      ],
    ),
  );
}

class _GroupRow extends StatelessWidget {
  const _GroupRow({
    required this.item,
    required this.first,
    required this.last,
  });

  final GroupItem item;
  final bool first;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final onTap = item.onTap;
    final row = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 64),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: Space.s4,
          vertical: Space.s3,
        ),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: BrandGold.black,
                border: Border.all(color: BrandGold.cardEdge),
              ),
              // CHEMISTRY THEATRE (page 22): muted champagne icons — gold is an accent, never the default.
              child: Icon(item.icon, size: 20, color: BrandGold.champagneSolid),
            ),
            const SizedBox(width: Space.s4),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  BrandText(item.title, TypeScale.bodyL, BrandGold.textPrimary),
                  if (item.detail != null)
                    BrandText(
                      item.detail!,
                      TypeScale.caption,
                      BrandGold.textSecondary,
                    ),
                ],
              ),
            ),
            if (onTap != null) ...[
              const SizedBox(width: Space.s2),
              const Icon(Icons.chevron_right, color: BrandGold.mid),
            ],
          ],
        ),
      ),
    );
    final label = item.detail == null
        ? item.title
        : '${item.title}. ${item.detail}';
    if (onTap == null) {
      // Its own node: an information row is read as one sentence, never merged into whatever surrounds it.
      return Semantics(
        container: true,
        label: label,
        excludeSemantics: true,
        child: row,
      );
    }
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: BrandTap(
        radius: BorderRadius.vertical(
          top: first ? const Radius.circular(Radii.object) : Radius.zero,
          bottom: last ? const Radius.circular(Radii.object) : Radius.zero,
        ),
        onTap: onTap,
        child: row,
      ),
    );
  }
}
