/// ON-08 / ON-13 — "Let's confirm you're over 18". M3 board `C3-AgeCheck`,
/// **repurposed by CR-027** (UX amendment §2.2).
///
/// Was: a preamble explaining the forthcoming scan.
/// Now: **the date-of-birth entry screen itself.**
///
/// It states the 18+ requirement plainly and asks for a date. **No mention of a
/// scan, a camera or a face** — those left the standard path entirely, which is
/// both the largest friction reduction in the amendment and the largest privacy
/// improvement, since most users will never be asked for camera access at all.
///
/// The three claims are a hairline-ruled list, not cards (§2.2) — the pattern for
/// every "here is what happens" surface in the product. One of them carries the
/// progressive-onboarding promise in **body copy rather than fine print**, made
/// where the user is deciding whether to continue.
library;

import 'package:flutter/material.dart' show Icons;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../design/components/back.dart';
import '../../design/components/pill.dart';
import '../../design/components/ruled_list.dart';
import '../../design/components/screen.dart';
import '../../design/components/text.dart';
import '../../design/surface.dart';
import '../../design/theme.dart';
import '../../design/tokens/shape.dart';
import '../../design/tokens/space.dart';
import '../../design/tokens/typography.dart';
import '../../domain/eligibility.dart';
import '../../l10n/app_localizations.dart';
import '../../platform/age_signal.dart';

class DateOfBirthScreen extends StatefulWidget {
  const DateOfBirthScreen({
    required this.onSubmit,
    this.onBack,
    this.busy = false,
    super.key,
  });

  /// Back to the welcome screen. Present because going back here is a real
  /// route: nothing has been submitted and no state has been established.
  final VoidCallback? onBack;

  /// Hands the server a declared date **and** whatever the platform reported.
  /// The screen never decides eligibility — it cannot, and the signature makes
  /// that structural rather than a convention.
  final void Function(DateTime dob, PlatformAgeSignal signal) onSubmit;

  final bool busy;

  @override
  State<DateOfBirthScreen> createState() => _DateOfBirthScreenState();
}

class _DateOfBirthScreenState extends State<DateOfBirthScreen> {
  final _day = TextEditingController();
  final _month = TextEditingController();
  final _year = TextEditingController();

  @override
  void initState() {
    super.initState();
    for (final c in [_day, _month, _year]) {
      c.addListener(() => setState(() {}));
    }
  }

  @override
  void dispose() {
    for (final c in [_day, _month, _year]) {
      c.dispose();
    }
    super.dispose();
  }

  DateTime? get _date {
    final d = int.tryParse(_day.text);
    final m = int.tryParse(_month.text);
    final y = int.tryParse(_year.text);
    if (d == null || m == null || y == null) return null;
    if (m < 1 || m > 12 || d < 1 || d > 31 || y < 1900) return null;
    final parsed = DateTime(y, m, d);
    // Rejects 31 February and friends, which DateTime would otherwise roll over.
    if (parsed.day != d || parsed.month != m) return null;
    return parsed;
  }

  Future<void> _submit() async {
    final date = _date;
    if (date == null) return;

    // Ask the platform, then report what it said. The client reports; the server
    // decides, and trust is derived server-side (rule 66). An unavailable signal
    // is **not** a negative signal — it is simply absent, and the server
    // continues through the configured policy.
    final signal = await PlatformAgeSignals.read();
    if (!mounted) return;
    widget.onSubmit(date, signal);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final complete = _date != null;

    return TwinninScreen(
      surfaceClass: SurfaceClass.workshop,
      chrome: widget.onBack == null ? null : BackChrome(onBack: widget.onBack),
      child: PillAccentScope(
        screenName: 'ON-08 Date of birth',
        child: ContentColumn(
          child: ListView(
            children: [
              const SizedBox(height: Space.s6),
              TwinninText.displayL(l10n.dobHeadline),
              const SizedBox(height: Space.s4),
              TwinninText.bodyL(l10n.dobBody, ink: InkLevel.mid),

              const SizedBox(height: Space.s8),
              _DateField(day: _day, month: _month, year: _year),

              const SizedBox(height: Space.s8),
              RuledList(
                claims: [
                  RuledClaim(
                    icon: Icons.visibility_off_outlined,
                    claim: l10n.dobPrivacyClaim,
                    detail: l10n.dobPrivacyDetail,
                  ),
                  RuledClaim(
                    icon: Icons.event_outlined,
                    claim: l10n.dobKeptClaim,
                    detail: l10n.dobKeptDetail,
                  ),
                  RuledClaim(
                    icon: Icons.verified_user_outlined,
                    claim: l10n.dobCheckedClaim,
                    detail: l10n.dobCheckedDetail,
                  ),
                ],
              ),

              const SizedBox(height: Space.s14),
              Pill(
                label: l10n.dobContinue,
                // Disabled until the date is complete. The pill dims rather than
                // disappearing, so the route stays visible.
                onPressed: complete && !widget.busy ? _submit : null,
                emphasis: PillEmphasis.filled,
                expand: true,
              ),
              if (!complete) ...[
                const SizedBox(height: Space.s3),
                TwinninText.caption(
                  l10n.dobIncomplete,
                  align: TextAlign.center,
                ),
              ],
              const SizedBox(height: Space.s10),
            ],
          ),
        ),
      ),
    );
  }
}

/// Three fields on one line, each under its own small label.
///
/// Not a Material `TextField` and not a date picker: a picker is a mouse-and-wheel
/// affordance that makes a user scroll back thirty years, and the Material
/// underline with a floating label is a generic form layout (rule 71). Each field
/// is a lit plane with a hairline baseline — a real edge, which is the permitted
/// use.
class _DateField extends StatelessWidget {
  const _DateField({
    required this.day,
    required this.month,
    required this.year,
  });

  final TextEditingController day;
  final TextEditingController month;
  final TextEditingController year;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TwinninText.caption(l10n.dobLabel.toUpperCase(), ink: InkLevel.lo),
        const SizedBox(height: Space.s2),
        Row(
          children: [
            Expanded(
              child: _Cell(
                controller: day,
                hint: l10n.dobHintDay,
                semanticLabel: l10n.dobFieldDay,
                length: 2,
              ),
            ),
            const SizedBox(width: Space.s2),
            Expanded(
              child: _Cell(
                controller: month,
                hint: l10n.dobHintMonth,
                semanticLabel: l10n.dobFieldMonth,
                length: 2,
              ),
            ),
            const SizedBox(width: Space.s2),
            Expanded(
              flex: 2,
              child: _Cell(
                controller: year,
                hint: l10n.dobHintYear,
                semanticLabel: l10n.dobFieldYear,
                length: 4,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _Cell extends StatefulWidget {
  const _Cell({
    required this.controller,
    required this.hint,
    required this.semanticLabel,
    required this.length,
  });

  final TextEditingController controller;
  final String hint;

  /// What this cell is, announced. The visible hint is "DD", which is a format
  /// and not a name: three unlabelled edit boxes in a row is exactly the case
  /// where a screen reader leaves somebody guessing, on the one screen where
  /// guessing wrong blocks the account.
  final String semanticLabel;

  final int length;

  @override
  State<_Cell> createState() => _CellState();
}

class _CellState extends State<_Cell> {
  final _focus = FocusNode();

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final surface = SurfaceScope.of(context);

    // Tabular numerals so the digits do not jitter as they are typed (§3.1).
    final style = TypeScale.bodyL.copyWith(
      color: surface.inkHi,
      fontFeatures: const [FontFeature.tabularFigures()],
    );

    return Semantics(
      textField: true,
      label: widget.semanticLabel,
      child: GestureDetector(
        onTap: _focus.requestFocus,
        child: Container(
          // CR-031, as for the contact field: an input plane is its own hit
          // target and its semantic node is the editable, so there is nothing to
          // enlarge around it. The plane grows, 44 -> 48.
          height: Layout.hitTarget,
          decoration: BoxDecoration(
            color: surface.raised,
            borderRadius: Shapes.mediaInset,
            // A real edge beneath an editable region — the permitted hairline.
            border: Border(bottom: BorderSide(color: surface.hairline)),
          ),
          alignment: Alignment.center,
          child: Stack(
            alignment: Alignment.center,
            children: [
              // The hint sits *behind* the editable rather than inside it, so it
              // can never be submitted as a value. `ink.lo` is the text floor.
              if (widget.controller.text.isEmpty)
                Text(widget.hint, style: style.copyWith(color: surface.inkLo)),
              EditableText(
                controller: widget.controller,
                focusNode: _focus,
                style: style,
                cursorColor: surface.action,
                backgroundCursorColor: surface.hairline,
                textAlign: TextAlign.center,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(widget.length),
                ],
                selectionColor: surface.action.withValues(alpha: 0.3),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
