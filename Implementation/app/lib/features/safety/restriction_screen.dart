/// SF-09 — account restricted (M11-A, CR-047), and the in-app appeal.
///
/// **The blocking-interstitial family at severity 3** (D-UX-09): no implicit dismiss and no
/// system back — only the STATED routes. There are two, because the approved matrix keeps a
/// restricted person's history, safety tools and data rights available: **Appeal**, and
/// **Continue (read only)**. Neither is a way around anything — every refusal is the server's.
///
/// **What it says:** the scope (what is paused), the end date if there is one, the category in
/// plain words, what still works, and the appeal route. **What it never says:** the internal
/// rationale, who decided, who reported, or how many reports there were — none of it reaches the
/// client. No red, no shame: it states a fact and a route (rules 24, 36's tone).
library;

import 'package:flutter/material.dart' show Icons;
import 'package:flutter/widgets.dart';

import '../../design/components/back.dart';
import '../../design/components/chemistry_background.dart';
import '../../design/components/interstitial.dart';
import '../../design/components/pill.dart';
import '../../design/components/screen.dart';
import '../../design/components/text.dart';
import '../../design/components/text_area.dart';
import '../../design/surface.dart';
import '../../design/tokens/space.dart';
import '../../domain/restriction.dart';
import '../../domain/result.dart';
import '../../l10n/app_localizations.dart';

/// Marks a surface SF-09 must never interrupt (M11-A follow-up): Help, the notice and appeal,
/// safety resources — and data rights, when that screen exists. While any is mounted, an
/// `account_restricted` refusal does not push SF-09 over it.
class ProtectedSurface extends StatefulWidget {
  const ProtectedSurface({required this.child, super.key});

  final Widget child;

  static int _mounted = 0;

  /// True while a protected surface is on screen.
  static bool get isActive => _mounted > 0;

  @override
  State<ProtectedSurface> createState() => _ProtectedSurfaceState();
}

class _ProtectedSurfaceState extends State<ProtectedSurface> {
  @override
  void initState() {
    super.initState();
    ProtectedSurface._mounted++;
  }

  @override
  void dispose() {
    ProtectedSurface._mounted--;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

String restrictionCategoryLabel(L10n l10n, String key) => switch (key) {
  'harassment' => l10n.restrictionCategoryHarassment,
  'inappropriate_content' => l10n.restrictionCategoryInappropriate,
  'fake_or_impersonation' => l10n.restrictionCategoryFake,
  'spam_or_scam' => l10n.restrictionCategorySpam,
  'safety' => l10n.restrictionCategorySafety,
  'age_requirement' => l10n.restrictionCategoryAge,
  _ => l10n.restrictionCategoryOther,
};

class RestrictionScreen extends StatelessWidget {
  const RestrictionScreen({
    required this.restriction,
    required this.onAppeal,
    required this.onContinue,
    super.key,
  });

  final Restriction restriction;
  final VoidCallback onAppeal;
  final VoidCallback onContinue;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final r = restriction;
    final scope = r.until == null
        ? l10n.restrictionScopePermanent
        : l10n.restrictionScopeUntil(r.until!);
    return ProtectedSurface(
      child: BlockingInterstitial(
        severity: Severity.blocking,
        glyph: Icons.pause_circle_outline,
        headline: l10n.restrictionHeadline,
        body: [
          scope,
          l10n.restrictionReason(restrictionCategoryLabel(l10n, r.category)),
          l10n.restrictionStillAvailable,
        ].join('\n\n'),
        routes: [
          if (r.appeal != AppealState.open)
            InterstitialRoute(
              label: l10n.restrictionAppeal,
              onSelected: onAppeal,
            ),
          InterstitialRoute(
            label: l10n.restrictionContinue,
            onSelected: onContinue,
          ),
        ],
        footnote: switch (r.appeal) {
          AppealState.open => l10n.restrictionAppealOpen,
          AppealState.decided => l10n.restrictionAppealDecided,
          AppealState.none => null,
        },
      ),
    );
  }
}

/// The appeal: the person's own words, read by a safety lead who was not involved.
class RestrictionAppealScreen extends StatefulWidget {
  const RestrictionAppealScreen({
    required this.client,
    required this.onBack,
    required this.onSent,
    super.key,
  });

  final RestrictionClient client;
  final VoidCallback onBack;
  final VoidCallback onSent;

  @override
  State<RestrictionAppealScreen> createState() =>
      _RestrictionAppealScreenState();
}

class _RestrictionAppealScreenState extends State<RestrictionAppealScreen> {
  final _body = TextEditingController();
  final _focus = FocusNode();
  bool _busy = false;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _body.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _body.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    setState(() {
      _busy = true;
      _failed = false;
    });
    final r = await widget.client.appeal(_body.text.trim());
    if (!mounted) return;
    setState(() => _busy = false);
    if (r is Ok) {
      widget.onSent();
    } else {
      setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    return ProtectedSurface(
      child: TwinninScreen(
        background: const TwinninChemistryBackground(
          variant: ChemistryVariant.safety,
        ),
        surfaceClass: SurfaceClass.workshop,
        chrome: BackChrome(onBack: widget.onBack),
        bottomAction: Pill(
          label: l10n.restrictionAppealSend,
          onPressed: _body.text.trim().isEmpty || _busy ? null : _send,
          emphasis: PillEmphasis.filled,
        ),
        child: ListView(
          padding: const EdgeInsets.symmetric(
            horizontal: Layout.gutter,
            vertical: Space.s4,
          ),
          children: [
            TwinninText.displayL(l10n.restrictionAppealTitle),
            const SizedBox(height: Space.s2),
            TwinninText.body(l10n.restrictionAppealHelp, ink: InkLevel.mid),
            const SizedBox(height: Space.s4),
            TextArea(
              controller: _body,
              focusNode: _focus,
              semanticLabel: l10n.restrictionAppealTitle,
            ),
            if (_failed) ...[
              const SizedBox(height: Space.s3),
              TwinninText.caption(l10n.helpSendFailed),
            ],
          ],
        ),
      ),
    );
  }
}
