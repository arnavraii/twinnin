/// SF — report a user (M8-A).
///
/// **Never paywalled, and never buried.** It is reached in one step from the
/// connection, and there is no entitlement anywhere on the path.
///
/// Three things this surface is careful about:
///
/// * **The reason is a key, not a label.** The row the person taps renders a
///   localised sentence; what is sent is the stable key behind it, so a
///   translation change can never alter what was reported (rule 35).
/// * **The narrative is optional.** A person in the middle of something
///   unpleasant should not have to compose prose before they can act. An empty
///   narrative is sent as absent, not as an empty string.
/// * **Blocking is offered, never assumed.** The toggle defaults to off and
///   says plainly what it does. A report that silently blocked would take a
///   decision away from the person making it.
///
/// It is an editorial list of ruled rows, not a form of boxed fields (rule 33,
/// rule 71).
library;

import 'package:flutter/widgets.dart';

import '../../design/components/back.dart';
import '../../design/components/pill.dart';
import '../../design/components/screen.dart';
import '../../design/components/text.dart';
import '../../design/components/text_area.dart';
import '../../design/surface.dart';
import '../../design/tokens/space.dart';
import '../../domain/connections.dart';
import '../../l10n/app_localizations.dart';
import '../shared/choice_row.dart';

class ReportScreen extends StatefulWidget {
  const ReportScreen({
    required this.displayName,
    required this.onBack,
    required this.onSubmit,
    this.busy = false,
    super.key,
  });

  final String displayName;
  final VoidCallback onBack;
  final void Function({
    required ReportReason reason,
    String? narrative,
    required bool alsoBlock,
  })
  onSubmit;
  final bool busy;

  @override
  State<ReportScreen> createState() => _ReportScreenState();
}

class _ReportScreenState extends State<ReportScreen> {
  final _narrative = TextEditingController();
  final _focus = FocusNode();
  ReportReason? _reason;
  bool _alsoBlock = false;

  @override
  void dispose() {
    _narrative.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final reason = _reason;

    return TwinninScreen(
      surfaceClass: SurfaceClass.workshop,
      chrome: BackChrome(onBack: widget.onBack),
      bottomAction: Pill(
        label: l10n.reportSubmit,
        // Disabled until a reason is chosen: a report with no reason is not a
        // report, and submitting one would put an unactionable row in a safety
        // queue.
        onPressed: reason == null || widget.busy
            ? null
            : () => widget.onSubmit(
                reason: reason,
                narrative: _narrative.text,
                alsoBlock: _alsoBlock,
              ),
        emphasis: PillEmphasis.filled,
      ),
      child: ListView(
        padding: const EdgeInsets.symmetric(
          horizontal: Layout.gutter,
          vertical: Space.s4,
        ),
        children: [
          TwinninText.displayL(l10n.reportTitle(widget.displayName)),
          const SizedBox(height: Space.s2),
          TwinninText.body(l10n.reportIntro, ink: InkLevel.mid),
          const SizedBox(height: Space.s5),
          for (final r in ReportReason.values)
            ChoiceRow(
              title: _reasonLabel(l10n, r),
              selected: _reason == r,
              onTap: widget.busy ? null : () => setState(() => _reason = r),
            ),
          const SizedBox(height: Space.s5),
          TwinninText.title(l10n.reportNarrativeLabel),
          const SizedBox(height: Space.s2),
          TwinninText.body(l10n.reportNarrativeHelp, ink: InkLevel.mid),
          const SizedBox(height: Space.s3),
          TextArea(
            controller: _narrative,
            focusNode: _focus,
            semanticLabel: l10n.reportNarrativeLabel,
          ),
          const SizedBox(height: Space.s5),
          ChoiceRow(
            title: l10n.reportAlsoBlock,
            detail: l10n.reportAlsoBlockDetail,
            selected: _alsoBlock,
            onTap: widget.busy
                ? null
                : () => setState(() => _alsoBlock = !_alsoBlock),
          ),
        ],
      ),
    );
  }

  static String _reasonLabel(L10n l10n, ReportReason reason) =>
      switch (reason) {
        ReportReason.harassment => l10n.reportReasonHarassment,
        ReportReason.inappropriateContent => l10n.reportReasonInappropriate,
        ReportReason.fakeOrImpersonation => l10n.reportReasonFake,
        ReportReason.underage => l10n.reportReasonUnderage,
        ReportReason.spamOrScam => l10n.reportReasonSpam,
        ReportReason.offPlatformPressure => l10n.reportReasonOffPlatform,
        ReportReason.safetyConcern => l10n.reportReasonSafety,
        ReportReason.other => l10n.reportReasonOther,
      };
}
