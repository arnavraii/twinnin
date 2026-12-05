/// date_safety_screens.dart — M9-C. DT-16 share, DT-17 check-in, DT-18 "How did it go?".
///
/// **Class C Workshop surfaces in daylight** (M3 luminance strategy: DT-16 "whitespace,
/// typography"). Ruled rows and type, no cards, no ember fill beyond the one action that
/// commits something.
///
/// **What none of these can carry is the other person.** The share text, the check-in and
/// the contact's message are built from the person's own choices and the date's time and
/// place; there is no field anywhere on these surfaces for the other participant's name,
/// photo or profile (D-M9-03, FDD 5.13).
library;

import 'package:flutter/material.dart' show Icons;
import 'package:flutter/widgets.dart';

import '../../app/date_safety_controller.dart';
import '../../design/components/back.dart';
import '../../design/components/interstitial.dart';
import '../../design/components/pill.dart';
import '../../design/components/screen.dart';
import '../../design/components/text.dart';
import '../../design/components/text_area.dart';
import '../../design/surface.dart';
import '../../design/theme.dart';
import '../../design/tokens/space.dart';
import '../../domain/date_safety.dart';
import '../../l10n/app_localizations.dart';
import '../shared/choice_row.dart';

/// THE SHARE TEXT, from the person's choices only. Pure, so a test can prove what it can
/// and cannot contain.
String composeShareText(
  L10n l10n, {
  required String? when,
  required String? place,
  required bool includeWhen,
  required bool includePlace,
}) {
  final lines = <String>[l10n.dateShareIntro];
  if (includeWhen && when != null) lines.add('${l10n.dateShareWhen}: $when');
  if (includePlace && place != null) {
    lines.add('${l10n.dateShareVenue}: $place');
  }
  return lines.join('\n');
}

// ============================================================================ DT-16
class TrustedShareScreen extends StatefulWidget {
  const TrustedShareScreen({
    required this.controller,
    required this.when,
    required this.place,
    required this.onBack,
    super.key,
  });

  final DateSafetyController controller;
  final String? when;
  final String? place;
  final VoidCallback onBack;

  @override
  State<TrustedShareScreen> createState() => _TrustedShareScreenState();
}

class _TrustedShareScreenState extends State<TrustedShareScreen> {
  // OFF UNTIL CHOSEN. Opt-in means the person adds each detail, not that they remove one.
  bool _when = false;
  bool _place = false;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final text = composeShareText(
      l10n,
      when: widget.when,
      place: widget.place,
      includeWhen: _when,
      includePlace: _place,
    );
    final nothing = !_when && !(_place && widget.place != null);

    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) => TwinninScreen(
        surfaceClass: SurfaceClass.workshop,
        chrome: BackChrome(onBack: widget.onBack),
        child: ContentColumn(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: Space.s4),
                TwinninText.displayL(l10n.dateShareTrusted),
                const SizedBox(height: Space.s2),
                TwinninText.body(l10n.dateShareTrustedDetail),
                const SizedBox(height: Space.s5),
                TwinninText.title(l10n.dateShareTitle),
                const SizedBox(height: Space.s2),
                ChoiceRow(
                  title: l10n.dateShareWhen,
                  detail: widget.when,
                  selected: _when,
                  showMark: true,
                  onTap: () => setState(() => _when = !_when),
                ),
                if (widget.place != null)
                  ChoiceRow(
                    title: l10n.dateShareVenue,
                    detail: widget.place,
                    selected: _place,
                    showMark: true,
                    onTap: () => setState(() => _place = !_place),
                  ),
                const SizedBox(height: Space.s3),
                TwinninText.caption(l10n.dateShareNever),
                const SizedBox(height: Space.s5),
                TwinninText.title(l10n.dateSharePreview),
                const SizedBox(height: Space.s2),
                TwinninText.body(nothing ? l10n.dateShareChooseOne : text),
                const SizedBox(height: Space.s5),
                Pill(
                  label: l10n.dateShareSend,
                  emphasis: PillEmphasis.filled,
                  onPressed: nothing
                      ? null
                      : () => widget.controller.share(text),
                ),
                if (widget.controller.actionUnavailable) ...[
                  const SizedBox(height: Space.s2),
                  TwinninText.caption(l10n.dateActionUnavailable),
                ],
                const SizedBox(height: Space.s6),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ============================================================================ DT-17
class CheckinScreen extends StatefulWidget {
  const CheckinScreen({
    required this.controller,
    required this.planId,
    required this.dateAt,
    required this.onBack,
    required this.timeLabel,
    this.defaultLocale = 'en-CA',
    super.key,
  });

  final DateSafetyController controller;
  final String planId;
  final DateTime dateAt;
  final VoidCallback onBack;

  /// Renders a time in the person's own zone and locale.
  final String Function(DateTime) timeLabel;

  /// The contact's language by default: the person's own.
  final String defaultLocale;

  @override
  State<CheckinScreen> createState() => _CheckinScreenState();
}

class _CheckinScreenState extends State<CheckinScreen> {
  // FROM SERVER POLICY (0072), set the first time the form is built with settings in hand.
  // Never a compiled-in default: those were a second copy of policy.
  DateTime? _due;
  int? _grace;

  @override
  void initState() {
    super.initState();
    // RE-READ ON EVERY OPEN (M9-D, found on the device). The contact's agreement happens
    // OUTSIDE the app, on their own phone; a state loaded when the plan opened would keep
    // saying "hasn't agreed" after they had — or "is told" after they withdrew. The server's
    // answer is the only one (rule 6).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.controller.load(widget.planId);
    });
  }

  ContactChannel _channel = ContactChannel.sms;
  late String _locale = widget.defaultLocale;
  bool _shareTime = false;
  bool _shareVenue = false;

  final _you = TextEditingController();
  final _them = TextEditingController();
  final _address = TextEditingController();
  final _youFocus = FocusNode();
  final _themFocus = FocusNode();
  final _addressFocus = FocusNode();

  @override
  void dispose() {
    for (final c in [_you, _them, _address]) {
      c.dispose();
    }
    for (final f in [_youFocus, _themFocus, _addressFocus]) {
      f.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.controller,
    builder: (context, _) {
      final l10n = L10n.of(context);
      final c = widget.controller.checkin;
      return TwinninScreen(
        surfaceClass: SurfaceClass.workshop,
        chrome: BackChrome(onBack: widget.onBack),
        child: ContentColumn(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: Space.s4),
                TwinninText.displayL(l10n.dateCheckinRow),
                const SizedBox(height: Space.s2),
                TwinninText.body(l10n.dateCheckinExplain),
                const SizedBox(height: Space.s5),
                if (c != null && c.live)
                  ..._status(l10n, c)
                else
                  ..._form(l10n, c),
                const SizedBox(height: Space.s6),
              ],
            ),
          ),
        ),
      );
    },
  );

  List<Widget> _status(L10n l10n, DateCheckin c) {
    final name = c.contactName ?? '';
    return [
      TwinninText.title(l10n.dateCheckinRowOn(widget.timeLabel(c.dueAt))),
      const SizedBox(height: Space.s2),
      if (c.state == CheckinState.notified)
        TwinninText.body(l10n.dateCheckinNotified(name))
      // M9-D. NEVER "Sam is told" for a contact who has not agreed: that would promise a
      // safety net that is not there.
      else if (c.contactState == ContactState.pending)
        TwinninText.body(l10n.dateCheckinContactPending(name))
      else if (c.contactState == ContactState.declined ||
          c.contactState == ContactState.expired ||
          c.contactState == ContactState.revoked)
        TwinninText.body(l10n.dateCheckinContactNo)
      else
        TwinninText.body(
          l10n.dateCheckinAlertAt(widget.timeLabel(c.alertAt), name),
        ),
      if (c.contactHint != null) ...[
        const SizedBox(height: Space.s1),
        TwinninText.caption(c.contactHint!),
      ],
      // SAID PLAINLY, NOT DISCOVERED: quiet hours hold the reminder, or push is off.
      if (c.reminderAt == null) ...[
        const SizedBox(height: Space.s2),
        TwinninText.caption(l10n.dateCheckinPushOff),
      ] else if (c.reminderAt!.isAfter(c.dueAt)) ...[
        const SizedBox(height: Space.s2),
        TwinninText.caption(
          l10n.dateCheckinHeld(widget.timeLabel(c.reminderAt!)),
        ),
      ],
      const SizedBox(height: Space.s5),
      Pill(
        label: l10n.dateCheckinOk,
        emphasis: PillEmphasis.filled,
        onPressed: widget.controller.busy
            ? null
            : () => widget.controller.resolve(),
      ),
      if (c.state != CheckinState.notified) ...[
        const SizedBox(height: Space.s3),
        ChoiceRow(
          title: l10n.dateCheckinTurnOff,
          onTap: widget.controller.busy
              ? null
              : () => widget.controller.resolve(cancel: true),
        ),
      ],
    ];
  }

  List<Widget> _form(L10n l10n, DateCheckin? previous) {
    final failure = _failureCopy(l10n, widget.controller.checkinFailure);
    final settings = widget.controller.settings;
    // NO SETTINGS, NO FORM — rather than numbers of the client's own.
    if (settings == null) return [TwinninText.body(l10n.errorUnavailableBody)];
    final due = _due ??= widget.dateAt.add(settings.dueDefaultAfterDate);
    final grace = _grace ??= settings.graceDefault;
    return [
      if (previous != null) ...[
        TwinninText.body(
          previous.state == CheckinState.cancelled
              ? l10n.dateCheckinOff
              : l10n.dateCheckinDone,
        ),
        if (previous.resolutionPending)
          TwinninText.caption(l10n.dateCheckinDoneTold),
        const SizedBox(height: Space.s5),
      ],
      TwinninText.title(l10n.dateCheckinBy),
      const SizedBox(height: Space.s2),
      // IN THIS PERSON'S OWN ZONE, sent as UTC (FDD A7).
      TwinninText.body(widget.timeLabel(due)),
      const SizedBox(height: Space.s2),
      Row(
        children: [
          Pill(
            label: l10n.dateCheckinEarlier,
            // A PICKER STEP, not policy: the server's window decides what is accepted.
            onPressed: () => setState(
              () => _due = due.subtract(const Duration(minutes: 30)),
            ),
          ),
          const SizedBox(width: Space.s2),
          Pill(
            label: l10n.dateCheckinLater,
            onPressed: () =>
                setState(() => _due = due.add(const Duration(minutes: 30))),
          ),
        ],
      ),
      const SizedBox(height: Space.s5),
      TwinninText.title(l10n.dateCheckinGrace),
      const SizedBox(height: Space.s2),
      for (final m in settings.graceChoices)
        ChoiceRow(
          title: l10n.dateCheckinMinutes(m),
          selected: grace == m,
          showMark: true,
          onTap: () => setState(() => _grace = m),
        ),
      const SizedBox(height: Space.s5),
      TwinninText.title(l10n.dateCheckinYourName),
      const SizedBox(height: Space.s2),
      TextArea(
        controller: _you,
        focusNode: _youFocus,
        semanticLabel: l10n.dateCheckinYourName,
        minHeight: 56,
        maxLines: 1,
        keyboardType: TextInputType.name,
      ),
      const SizedBox(height: Space.s4),
      TwinninText.title(l10n.dateCheckinTheirName),
      const SizedBox(height: Space.s2),
      TextArea(
        controller: _them,
        focusNode: _themFocus,
        semanticLabel: l10n.dateCheckinTheirName,
        minHeight: 56,
        maxLines: 1,
        keyboardType: TextInputType.name,
      ),
      const SizedBox(height: Space.s4),
      TwinninText.title(l10n.dateCheckinHow),
      const SizedBox(height: Space.s2),
      ChoiceRow(
        title: l10n.dateCheckinByText,
        selected: _channel == ContactChannel.sms,
        showMark: true,
        onTap: () => setState(() => _channel = ContactChannel.sms),
      ),
      ChoiceRow(
        title: l10n.dateCheckinByEmail,
        selected: _channel == ContactChannel.email,
        showMark: true,
        onTap: () => setState(() => _channel = ContactChannel.email),
      ),
      const SizedBox(height: Space.s2),
      TextArea(
        controller: _address,
        focusNode: _addressFocus,
        semanticLabel: _channel == ContactChannel.sms
            ? l10n.dateCheckinPhone
            : l10n.dateCheckinEmailAddress,
        minHeight: 56,
        maxLines: 1,
        keyboardType: _channel == ContactChannel.sms
            ? TextInputType.phone
            : TextInputType.emailAddress,
      ),
      const SizedBox(height: Space.s1),
      TwinninText.caption(
        _channel == ContactChannel.sms
            ? l10n.dateCheckinPhone
            : l10n.dateCheckinEmailAddress,
      ),
      const SizedBox(height: Space.s4),
      TwinninText.title(l10n.dateCheckinLanguage),
      const SizedBox(height: Space.s2),
      // Each language in its OWN name, so either reader can find theirs.
      ChoiceRow(
        title: 'English',
        selected: _locale.startsWith('en'),
        showMark: true,
        onTap: () => setState(
          () => _locale = widget.defaultLocale.startsWith('en')
              ? widget.defaultLocale
              : 'en-CA',
        ),
      ),
      ChoiceRow(
        title: 'Français',
        selected: _locale == 'fr-CA',
        showMark: true,
        onTap: () => setState(() => _locale = 'fr-CA'),
      ),
      const SizedBox(height: Space.s4),
      ChoiceRow(
        title: l10n.dateCheckinIncludeTime,
        selected: _shareTime,
        showMark: true,
        onTap: () => setState(() => _shareTime = !_shareTime),
      ),
      ChoiceRow(
        title: l10n.dateCheckinIncludeVenue,
        selected: _shareVenue,
        showMark: true,
        onTap: () => setState(() => _shareVenue = !_shareVenue),
      ),
      const SizedBox(height: Space.s2),
      TwinninText.caption(l10n.dateCheckinNeverIncluded),
      const SizedBox(height: Space.s1),
      // M9-D: said BEFORE the person turns it on, not discovered afterwards.
      TwinninText.caption(l10n.dateCheckinConsentNote),
      if (failure != null) ...[
        const SizedBox(height: Space.s3),
        TwinninText.caption(failure),
      ],
      const SizedBox(height: Space.s5),
      Pill(
        label: l10n.dateCheckinStart,
        emphasis: PillEmphasis.filled,
        onPressed: widget.controller.busy
            ? null
            : () => widget.controller.schedule(
                CheckinRequest(
                  planId: widget.planId,
                  dueAt: due,
                  graceMinutes: grace,
                  senderName: _you.text,
                  contactName: _them.text,
                  channel: _channel,
                  address: _address.text,
                  contactLocale: _locale,
                  shareTime: _shareTime,
                  shareVenue: _shareVenue,
                ),
              ),
      ),
    ];
  }

  /// THE RULE THAT APPLIED, in words — never an error code on screen.
  String? _failureCopy(L10n l10n, String? code) => switch (code) {
    null => null,
    'due_outside_window' => l10n.dateCheckinRefusedWindow,
    'due_in_past' => l10n.dateCheckinRefusedPast,
    'checkin_limit' => l10n.dateCheckinRefusedLimit,
    'contact_invalid' => l10n.dateCheckinRefusedContact,
    'checkin_exists' => l10n.dateCheckinRefusedExists,
    'contact_request_limit' => l10n.dateCheckinRefusedContactLimit,
    _ => l10n.dateCheckinRefusedOther,
  };
}

/// DT-17's due state: the informational member of the blocking-interstitial family
/// (D-UX-09, M2 §5 lists "DT-17 safety check-in" at severity 1). Neutral words, one tap.
class CheckinAsk extends StatelessWidget {
  const CheckinAsk({required this.onOk, required this.onLater, super.key});

  final VoidCallback onOk;
  final VoidCallback onLater;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    return TwinninScreen(
      surfaceClass: SurfaceClass.workshop,
      child: BlockingInterstitial(
        severity: Severity.informational,
        glyph: Icons.verified_user_outlined,
        headline: l10n.dateCheckinAsk,
        body: l10n.dateCheckinAskBody,
        routes: [
          InterstitialRoute(label: l10n.dateCheckinOk, onSelected: onOk),
          InterstitialRoute(label: l10n.dateCheckinNotNow, onSelected: onLater),
        ],
      ),
    );
  }
}

// ============================================================================ DT-18
class DateFeedbackScreen extends StatelessWidget {
  const DateFeedbackScreen({
    required this.controller,
    required this.onBack,
    required this.onToConnection,
    super.key,
  });

  final DateSafetyController controller;
  final VoidCallback onBack;

  /// Where Report and Block are — one tap from "something felt wrong".
  final VoidCallback onToConnection;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      final l10n = L10n.of(context);
      final given = controller.feedback.intent;
      return TwinninScreen(
        surfaceClass: SurfaceClass.workshop,
        chrome: BackChrome(onBack: onBack),
        child: ContentColumn(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: Space.s4),
                TwinninText.displayL(l10n.dateFeedbackRow),
                const SizedBox(height: Space.s2),
                TwinninText.body(l10n.dateFeedbackDetail),
                const SizedBox(height: Space.s5),
                TwinninText.title(l10n.dateFeedbackQuestion),
                const SizedBox(height: Space.s2),
                for (final (intent, label) in [
                  (SecondDateIntent.again, l10n.dateFeedbackAgain),
                  (SecondDateIntent.notAgain, l10n.dateFeedbackNotAgain),
                  (SecondDateIntent.unsure, l10n.dateFeedbackUnsure),
                ])
                  ChoiceRow(
                    title: label,
                    selected: given == intent,
                    showMark: true,
                    // FINAL ONCE GIVEN: the rows stop being controls.
                    onTap: given == null
                        ? () => controller.recordFeedback(intent)
                        : null,
                  ),
                if (given != null) ...[
                  const SizedBox(height: Space.s3),
                  TwinninText.caption(l10n.dateFeedbackThanks),
                ],
                const SizedBox(height: Space.s6),
                TwinninText.body(l10n.dateFeedbackSafety),
                const SizedBox(height: Space.s2),
                ChoiceRow(
                  title: l10n.dateFeedbackToConnection,
                  onTap: onToConnection,
                ),
                const SizedBox(height: Space.s6),
              ],
            ),
          ),
        ),
      );
    },
  );
}

/// A semantic shortcut for tests and the flow: is there anything to ask right now?
bool checkinNeedsAnswer(DateSafetyController c, DateTime now) =>
    c.checkin != null && c.checkin!.askNow(now);
