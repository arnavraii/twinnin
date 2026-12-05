/// MEMBERSHIP & CONNECT MINUTES (owner's unified profile redesign, 2026-12-05).
///
/// SHOWS, NEVER DECIDES (rule 6, M10-A). The plan comes from the server (`entitlements-view`): no entitlement is
/// "Free"; any entitlement is "Membership active" (keys are opaque — no SKU, package or price lives on the client). A
/// failed read says so; it never guesses a plan. Premium and Connect Minutes are NOT offered: the pricing/packaging gate
/// is not opened, so there is no price, no purchase button, no balance, no countdown and no Boost — they read
/// "Not available yet". What is included for everyone is what is true TODAY.
library;

import 'package:flutter/material.dart' show Icons, Material, MaterialType;
import 'package:flutter/widgets.dart';

import '../../design/components/brand_gold.dart';
import '../../design/surface.dart';
import '../../design/tokens/colours.dart';
import '../../design/tokens/shape.dart';
import '../../design/tokens/space.dart';
import '../../design/tokens/typography.dart';
import '../../domain/entitlements.dart';
import '../../domain/result.dart';
import '../../l10n/app_localizations.dart';

class MembershipScreen extends StatefulWidget {
  const MembershipScreen({required this.load, required this.onBack, super.key});

  /// The server's answer about the person's own entitlements.
  final Future<Result<List<Entitlement>>> Function() load;
  final VoidCallback onBack;

  @override
  State<MembershipScreen> createState() => _MembershipScreenState();
}

class _MembershipScreenState extends State<MembershipScreen> {
  late final Future<Result<List<Entitlement>>> _plan = widget.load();

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    return SurfaceScope(
      surface: Surface.resolve(
        surfaceClass: SurfaceClass.workshop,
        systemBrightness: Brightness.dark,
      ),
      child: Material(
        type: MaterialType.transparency,
        child: BrandFrame(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  Space.s2,
                  Space.s2,
                  Layout.gutter,
                  0,
                ),
                child: Row(
                  children: [
                    BrandBack(onBack: widget.onBack),
                    const SizedBox(width: Space.s2),
                    Expanded(
                      child: BrandTwoToneTitle(
                        l10n.membershipTitle,
                        goldWords: 2,
                        align: TextAlign.start,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(
                    Layout.gutter,
                    Space.s6,
                    Layout.gutter,
                    Space.s8,
                  ),
                  children: [
                    // THE PLAN: the server's answer, or an honest "couldn't load".
                    FutureBuilder<Result<List<Entitlement>>>(
                      future: _plan,
                      builder: (context, snap) {
                        final r = snap.data;
                        final String? plan = switch (r) {
                          Ok<List<Entitlement>>(:final value) =>
                            value.isEmpty
                                ? l10n.membershipFree
                                : l10n.membershipActive,
                          _ => null,
                        };
                        return _Panel(
                          gold: true,
                          children: [
                            BrandText(
                              l10n.membershipPlanLabel,
                              TypeScale.caption.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                              BrandGold.onGold,
                            ),
                            const SizedBox(height: Space.s1),
                            Semantics(
                              liveRegion: true,
                              child: BrandText(
                                r == null
                                    ? ' '
                                    : plan ?? l10n.membershipLoadFailed,
                                plan == null ? TypeScale.body : TypeScale.title,
                                BrandGold.onGold,
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: Space.s6),
                    BrandText(
                      l10n.membershipIncluded,
                      TypeScale.label.copyWith(fontWeight: FontWeight.w600),
                      BrandGold.light,
                      header: true,
                    ),
                    const SizedBox(height: Space.s2),
                    for (final (icon, text) in [
                      (Icons.extension_outlined, l10n.membershipGames),
                      (Icons.chat_bubble_outline, l10n.membershipChat),
                      (Icons.call_outlined, l10n.membershipCalls),
                    ])
                      _Included(icon: icon, text: text),
                    const SizedBox(height: Space.s6),
                    _Offer(
                      title: l10n.membershipPremium,
                      note: l10n.membershipPremiumNote,
                      icon: Icons.workspace_premium_outlined,
                    ),
                    const SizedBox(height: Space.s3),
                    _Offer(
                      title: l10n.membershipMinutes,
                      note: l10n.membershipMinutesNote,
                      icon: Icons.timer_outlined,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The plan panel: the one gold-filled element on the screen (rule 22's one-accent principle).
class _Panel extends StatelessWidget {
  const _Panel({required this.children, this.gold = false});

  final List<Widget> children;
  final bool gold;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    child: Container(
      padding: const EdgeInsets.all(Space.s5),
      decoration: BoxDecoration(
        gradient: gold ? BrandGold.sheen : null,
        color: gold ? null : BrandGold.black,
        borderRadius: BorderRadius.circular(Radii.object),
        border: gold ? null : Border.all(color: BrandGold.cardEdge),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      ),
    ),
  );
}

class _Included extends StatelessWidget {
  const _Included({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: Space.s2),
    child: Row(
      children: [
        ExcludeSemantics(child: Icon(icon, size: 22, color: BrandGold.light)),
        const SizedBox(width: Space.s3),
        Expanded(
          child: BrandText(text, TypeScale.bodyL, BrandGold.textPrimary),
        ),
      ],
    ),
  );
}

/// Premium / Connect Minutes: named, honestly "Not available yet" — no price, no button, no balance.
class _Offer extends StatelessWidget {
  const _Offer({required this.title, required this.note, required this.icon});

  final String title;
  final String note;
  final IconData icon;

  @override
  Widget build(BuildContext context) => _Panel(
    children: [
      Row(
        children: [
          ExcludeSemantics(child: Icon(icon, size: 22, color: BrandGold.light)),
          const SizedBox(width: Space.s2),
          Expanded(
            child: BrandText(title, TypeScale.title, BrandGold.textPrimary),
          ),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: Space.s2,
              vertical: 3,
            ),
            decoration: const ShapeDecoration(
              color: BrandGold.card,
              shape: StadiumBorder(side: BorderSide(color: BrandGold.cardEdge)),
            ),
            child: BrandText(
              L10n.of(context).membershipNotYet,
              TypeScale.caption,
              BrandGold.textSecondary,
            ),
          ),
        ],
      ),
      const SizedBox(height: Space.s2),
      BrandText(note, TypeScale.body, BrandGold.textSecondary),
    ],
  );
}
