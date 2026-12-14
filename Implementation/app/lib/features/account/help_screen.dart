/// Help & support — M1 AC-13 (M10-D).
///
/// **Reachable by everyone, gated on nothing.** No eligibility, entitlement or restriction
/// check sits on this path: a person who can use nothing else can still ask a human
/// (`account.support` is a protected capability; CR-047 row 14).
///
/// **Support is not an emergency service**, and the screen says so before anything else, with
/// the way to SF-07's per-jurisdiction resources one row below. Choosing the safety category
/// repeats it next to the form and names the faster in-product routes (report, block).
///
/// Class C Workshop, like the other account surfaces: an editorial list of ruled rows (rule
/// 22), one accent fill per screen — the action that screen exists for (rule 22). The person's
/// own words and support's replies render as text, exactly as written (rule 9: never
/// translated). Support's replies are signed "Twinnin support", never with a name.
library;

import 'package:flutter/widgets.dart';

import '../../app/support_controller.dart';
import '../../design/components/back.dart';
import '../../design/components/chemistry_background.dart';
import '../../design/components/pill.dart';
import '../../design/components/screen.dart';
import '../../design/components/text.dart';
import '../../design/components/text_area.dart';
import '../../design/surface.dart';
import '../../design/theme.dart';
import '../../design/tokens/space.dart';
import '../../domain/result.dart';
import '../../domain/support.dart';
import '../../l10n/app_localizations.dart';
import '../safety/restriction_screen.dart' show ProtectedSurface;
import '../shared/choice_row.dart';

String supportCategoryLabel(L10n l10n, SupportCategory? c) => switch (c) {
  SupportCategory.accountAccess => l10n.helpCategoryAccountAccess,
  SupportCategory.dataRights => l10n.helpCategoryDataRights,
  SupportCategory.technical => l10n.helpCategoryTechnical,
  SupportCategory.safety => l10n.helpCategorySafety,
  SupportCategory.other || null => l10n.helpCategoryOther,
};

String supportStatusLabel(L10n l10n, SupportStatus s) => switch (s) {
  SupportStatus.inProgress => l10n.helpStatusInProgress,
  SupportStatus.needsReply => l10n.helpStatusNeedsReply,
  SupportStatus.resolved => l10n.helpStatusResolved,
};

String _sendFailureCopy(L10n l10n, String? code) => switch (code) {
  'too_many_open_cases' => l10n.helpTooManyOpen,
  'too_many_new_cases' => l10n.helpTooManyToday,
  _ => l10n.helpSendFailed,
};

PageRouteBuilder<T> _route<T>(Widget Function(BuildContext) build) =>
    PageRouteBuilder<T>(pageBuilder: (context, _, _) => build(context));

/// AC-13: the person's requests, newest first, and the way to ask a new one.
class HelpScreen extends StatelessWidget {
  const HelpScreen({
    required this.controller,
    required this.onBack,
    this.onSafetyResources,
    super.key,
  });

  final SupportController controller;
  final VoidCallback onBack;

  /// SF-07. Absent only in a build with no resources client.
  final VoidCallback? onSafetyResources;

  void _compose(BuildContext context) => Navigator.of(context).push(
    _route<void>(
      (routeContext) => HelpComposeScreen(
        controller: controller,
        onBack: () => Navigator.of(routeContext).maybePop(),
        onSafetyResources: onSafetyResources,
        onSent: () => Navigator.of(routeContext).maybePop(),
      ),
    ),
  );

  void _thread(BuildContext context, String caseId) {
    controller.openThread(caseId);
    Navigator.of(context).push(
      _route<void>(
        (routeContext) => HelpThreadScreen(
          caseId: caseId,
          controller: controller,
          onBack: () {
            controller.load();
            Navigator.of(routeContext).maybePop();
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      final l10n = L10n.of(context);
      final cases = controller.cases;
      return ProtectedSurface(
        child: TwinninScreen(
          background: const TwinninChemistryBackground(
            variant: ChemistryVariant.safety,
          ),
          surfaceClass: SurfaceClass.workshop,
          chrome: BackChrome(onBack: onBack),
          bottomAction: Pill(
            label: l10n.helpNewRequest,
            onPressed: () => _compose(context),
            emphasis: PillEmphasis.filled,
          ),
          child: ContentColumn(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: Space.s4),
                  TwinninText.displayL(l10n.helpTitle),
                  const SizedBox(height: Space.s2),
                  TwinninText.body(l10n.helpIntro, ink: InkLevel.mid),
                  const SizedBox(height: Space.s5),
                  // FIRST, before any list or form.
                  TwinninText.body(l10n.helpNotEmergency),
                  if (onSafetyResources != null)
                    ChoiceRow(
                      title: l10n.helpResourcesRow,
                      onTap: onSafetyResources,
                    ),
                  const SizedBox(height: Space.s6),
                  TwinninText.title(l10n.helpYourRequests),
                  const SizedBox(height: Space.s2),
                  ...switch (cases) {
                    AsyncLoading() => [TwinninText.caption(l10n.helpLoading)],
                    AsyncError() => [
                      TwinninText.body(l10n.helpUnavailable),
                      const SizedBox(height: Space.s3),
                      Pill(label: l10n.errorRetry, onPressed: controller.load),
                    ],
                    AsyncData(:final value) when value.isEmpty => [
                      TwinninText.body(l10n.helpNone, ink: InkLevel.mid),
                    ],
                    AsyncData(:final value) => [
                      for (final c in value)
                        ChoiceRow(
                          title: supportCategoryLabel(l10n, c.category),
                          detail: l10n.helpRowDetail(
                            supportStatusLabel(l10n, c.status),
                            c.updatedAt,
                          ),
                          onTap: () => _thread(context, c.id),
                        ),
                    ],
                  },
                  const SizedBox(height: Space.s10),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}

/// AC-13: a new request. The category is a KEY; the words are the person's own.
class HelpComposeScreen extends StatefulWidget {
  const HelpComposeScreen({
    required this.controller,
    required this.onBack,
    required this.onSent,
    this.onSafetyResources,
    this.initialCategory,
    this.initialBody,
    super.key,
  });

  final SupportController controller;
  final VoidCallback onBack;
  final VoidCallback onSent;
  final VoidCallback? onSafetyResources;

  /// AC-08 / AC-14 open a data-rights REQUEST here, preselected and with an editable first line.
  /// The person still reads it and presses send: nothing is sent on their behalf.
  final SupportCategory? initialCategory;
  final String? initialBody;

  @override
  State<HelpComposeScreen> createState() => _HelpComposeScreenState();
}

class _HelpComposeScreenState extends State<HelpComposeScreen> {
  final _body = TextEditingController();
  final _focus = FocusNode();
  late SupportCategory? _category = widget.initialCategory;

  @override
  void initState() {
    super.initState();
    _body.text = widget.initialBody ?? '';
    _body.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _body.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final id = await widget.controller.open(_category!, _body.text);
    if (id != null && mounted) widget.onSent();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.controller,
    builder: (context, _) {
      final l10n = L10n.of(context);
      final busy = widget.controller.busy;
      final ready = _category != null && _body.text.trim().isNotEmpty && !busy;
      return ProtectedSurface(
        child: TwinninScreen(
          background: const TwinninChemistryBackground(
            variant: ChemistryVariant.safety,
          ),
          surfaceClass: SurfaceClass.workshop,
          chrome: BackChrome(onBack: widget.onBack),
          bottomAction: Pill(
            label: l10n.helpSend,
            onPressed: ready ? _send : null,
            emphasis: PillEmphasis.filled,
          ),
          child: ListView(
            padding: const EdgeInsets.symmetric(
              horizontal: Layout.gutter,
              vertical: Space.s4,
            ),
            children: [
              TwinninText.displayL(l10n.helpComposeTitle),
              const SizedBox(height: Space.s5),
              for (final c in SupportCategory.values)
                ChoiceRow(
                  title: supportCategoryLabel(l10n, c),
                  selected: _category == c,
                  onTap: busy ? null : () => setState(() => _category = c),
                ),
              if (_category == SupportCategory.safety) ...[
                const SizedBox(height: Space.s4),
                TwinninText.body(l10n.helpComposeSafety),
                if (widget.onSafetyResources != null)
                  ChoiceRow(
                    title: l10n.helpResourcesRow,
                    onTap: widget.onSafetyResources,
                  ),
              ],
              const SizedBox(height: Space.s5),
              TwinninText.title(l10n.helpComposeBodyLabel),
              const SizedBox(height: Space.s2),
              TwinninText.body(l10n.helpComposeBodyHelp, ink: InkLevel.mid),
              const SizedBox(height: Space.s3),
              TextArea(
                controller: _body,
                focusNode: _focus,
                semanticLabel: l10n.helpComposeBodyLabel,
              ),
              if (widget.controller.sendFailure != null) ...[
                const SizedBox(height: Space.s3),
                TwinninText.caption(
                  _sendFailureCopy(l10n, widget.controller.sendFailure),
                ),
              ],
            ],
          ),
        ),
      );
    },
  );
}

/// AC-13: one request — the person's words and support's replies, and a reply field.
class HelpThreadScreen extends StatefulWidget {
  const HelpThreadScreen({
    required this.caseId,
    required this.controller,
    required this.onBack,
    super.key,
  });

  final String caseId;
  final SupportController controller;
  final VoidCallback onBack;

  @override
  State<HelpThreadScreen> createState() => _HelpThreadScreenState();
}

class _HelpThreadScreenState extends State<HelpThreadScreen> {
  final _reply = TextEditingController();
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _reply.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _reply.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (await widget.controller.reply(widget.caseId, _reply.text)) {
      _reply.clear();
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.controller,
    builder: (context, _) {
      final l10n = L10n.of(context);
      final t = widget.controller.thread;
      final busy = widget.controller.busy;
      return ProtectedSurface(
        child: TwinninScreen(
          background: const TwinninChemistryBackground(
            variant: ChemistryVariant.safety,
          ),
          surfaceClass: SurfaceClass.workshop,
          chrome: BackChrome(onBack: widget.onBack),
          bottomAction: Pill(
            label: l10n.helpReplySend,
            onPressed:
                _reply.text.trim().isEmpty ||
                    busy ||
                    t is! AsyncData<SupportThread>
                ? null
                : _send,
            emphasis: PillEmphasis.filled,
          ),
          child: ListView(
            padding: const EdgeInsets.symmetric(
              horizontal: Layout.gutter,
              vertical: Space.s4,
            ),
            children: [
              ...switch (t) {
                null ||
                AsyncLoading() => [TwinninText.caption(l10n.helpLoading)],
                AsyncError() => [
                  TwinninText.body(l10n.helpUnavailable),
                  const SizedBox(height: Space.s3),
                  Pill(
                    label: l10n.errorRetry,
                    onPressed: () =>
                        widget.controller.openThread(widget.caseId),
                  ),
                ],
                AsyncData(:final value) => [
                  TwinninText.displayL(
                    supportCategoryLabel(l10n, value.category),
                  ),
                  const SizedBox(height: Space.s2),
                  TwinninText.caption(supportStatusLabel(l10n, value.status)),
                  if (value.status == SupportStatus.resolved) ...[
                    const SizedBox(height: Space.s2),
                    TwinninText.caption(l10n.helpResolvedNote),
                  ],
                  for (final m in value.messages) ...[
                    const SizedBox(height: Space.s5),
                    TwinninText.title(
                      m.fromSupport
                          ? l10n.helpThreadSupport
                          : l10n.helpThreadYou,
                    ),
                    TwinninText.caption(l10n.helpMessageAt(m.at)),
                    const SizedBox(height: Space.s2),
                    // EXACTLY AS WRITTEN — the person's words and support's, never translated.
                    TwinninText.body(m.body),
                  ],
                ],
              },
              const SizedBox(height: Space.s6),
              TwinninText.title(l10n.helpReplyLabel),
              const SizedBox(height: Space.s3),
              TextArea(
                controller: _reply,
                focusNode: _focus,
                semanticLabel: l10n.helpReplyLabel,
              ),
              if (widget.controller.sendFailure != null) ...[
                const SizedBox(height: Space.s3),
                TwinninText.caption(
                  _sendFailureCopy(l10n, widget.controller.sendFailure),
                ),
              ],
            ],
          ),
        ),
      );
    },
  );
}
