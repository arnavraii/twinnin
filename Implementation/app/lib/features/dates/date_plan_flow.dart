/// date_plan_flow.dart — M9-A. Which date surface is showing, and why.
///
/// **THE SERVER DECIDES WHICH SCREEN THIS IS.** Confirmed plans show the confirmed surface;
/// open ones show the options. The flow reads `plan.state` and never infers it — a client
/// that decided "they both voted, so we are confirmed" would be asserting mutual agreement
/// from two local observations, which is the mistake rule 6 exists to prevent and the one
/// the branded-outcome rule names explicitly for the game (rule 75).
///
/// **A cancelled plan returns to the connection** rather than lingering on a dead surface.
library;

import 'package:flutter/widgets.dart';

import '../../app/dates_controller.dart';
import '../../design/components/screen.dart';
import '../../design/components/text.dart';
import '../../design/surface.dart';
import '../../design/theme.dart';
import '../../design/tokens/space.dart';
import '../../domain/dates.dart';
import '../../domain/external_link.dart';
import '../../domain/result.dart';
import '../../l10n/app_localizations.dart';
import '../../app/router.dart' show FailureView;
import 'date_confirmed_screen.dart';
import '../../app/date_safety_controller.dart';
import '../../domain/date_safety.dart';
import 'date_options_screen.dart';
import 'date_propose_screen.dart';
import 'date_safety_screens.dart';
import 'venue_picker.dart';

class DatePlanFlow extends StatefulWidget {
  const DatePlanFlow({
    required this.controller,
    required this.onBack,
    this.launcher,
    this.safety,
    this.onSafetyResources,
    super.key,
  });

  /// M9-D: opens the safety resources for this plan (adds the date's jurisdiction).
  final ValueChanged<String>? onSafetyResources;

  final DatesController controller;
  final VoidCallback onBack;

  /// M9-C: calendar, trusted-contact share, safety check-in and "How did it go?". Null in a
  /// test or fixture build that does not exercise them, where those rows are not offered.
  final DateSafetyController? safety;

  /// Opens external links. Null in a test or a fixture build, where the surface shows the
  /// fallback rather than silently appearing to have done something.
  final LinkLauncher? launcher;

  @override
  State<DatePlanFlow> createState() => _DatePlanFlowState();
}

enum _AfterCare { none, share, checkin, feedback }

class _DatePlanFlowState extends State<DatePlanFlow> {
  bool _proposing = false;
  bool _pickingVenue = false;

  /// Which M9-C surface is open over the confirmed date.
  _AfterCare _afterCare = _AfterCare.none;

  /// The plan the after-care state was loaded for, so it loads once per confirmed plan.
  String? _safetyLoadedFor;

  /// "Not now" on the check-in question, for this visit. The question returns on the next
  /// visit while the check-in is still waiting — a dismissal is not an answer.
  bool _askDismissed = false;

  /// Set when a link could not be opened, so the surface can say so.
  String? _linkFailure;

  /// Validates, then launches — and says so when it could not.
  ///
  /// THE VALIDATION RUNS HERE AS WELL AS AT THE EDGE because this is the last point
  /// before another application takes over. A URL that failed validation and a device
  /// with no browser produce the SAME visible outcome, deliberately: both mean "that did
  /// not open", and neither is the person's problem to diagnose.
  Future<void> _open(BuildContext context, String url) async {
    final l10n = L10n.of(context);
    final link = ExternalLink.parse(url);
    final launcher = widget.launcher;

    final opened = (link == null || launcher == null)
        ? false
        : await launcher.open(link);

    if (!opened && mounted) {
      setState(() => _linkFailure = l10n.dateLinkUnavailable);
    }
  }

  /// WHICH CATEGORIES THE PICKER OFFERS. `custom` so every category is available: the
  /// person has not chosen a type yet when they go looking for somewhere, and narrowing
  /// the venues first would make the type decide the place rather than the other way
  /// round.
  final DateType _pickerType = DateType.custom;
  final _proposeKey = GlobalKey<DateProposeScreenState>();

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.controller,
    builder: (context, _) {
      final controller = widget.controller;

      if (controller.phase == DatesPhase.loading ||
          controller.phase == DatesPhase.idle) {
        return const _Waiting();
      }

      if (controller.phase == DatesPhase.failed) {
        // THE SHARED FAILURE SURFACE, which picks its own copy from the
        // failure kind — offline reads differently from unavailable, and a
        // date plan has no reason to say it differently from anywhere else.
        return FailureView(
          failure: DomainFailure(
            kind: FailureKind.unavailable,
            code: controller.failureCode ?? 'unknown',
          ),
          onRetry: widget.onBack,
        );
      }

      final plan = controller.plan;

      // NO PLAN YET. Opening one is the person's decision, not a side effect of
      // arriving — the other participant can see a plan the moment it exists.
      if (plan == null) {
        return _StartPlan(onStart: controller.startPlan, onBack: widget.onBack);
      }

      if (plan.state == DatePlanState.cancelled) {
        // Nothing to manage on a cancelled plan; the connection is where the
        // person came from and where the next thing happens.
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) widget.onBack();
        });
        return const _Waiting();
      }

      if (_proposing) {
        // THE PROPOSAL STAYS MOUNTED WHILE THE PICKER IS OPEN. The picker used to REPLACE
        // it, so the proposal's state — and the venue handed back through its key — went
        // with it: choosing a venue did nothing at all. Found on the device in M9-B; no
        // widget test drove the two surfaces in sequence.
        return Stack(
          children: [
            Offstage(
              offstage: _pickingVenue,
              child: DateProposeScreen(
                key: _proposeKey,
                controller: controller,
                onBack: () => setState(() => _proposing = false),
                onProposed: () => setState(() => _proposing = false),
                onPickVenue: () => setState(() => _pickingVenue = true),
              ),
            ),
            if (_pickingVenue)
              VenuePicker(
                controller: controller,
                dateType: _pickerType,
                onBack: () => setState(() => _pickingVenue = false),
                onChosen: (venue) {
                  _proposeKey.currentState?.chooseVenue(venue);
                  setState(() => _pickingVenue = false);
                },
              ),
          ],
        );
      }

      final selected = plan.selected;
      if (plan.state == DatePlanState.confirmed && selected != null) {
        final safety = widget.safety;
        if (safety != null && _safetyLoadedFor != plan.id) {
          _safetyLoadedFor = plan.id;
          WidgetsBinding.instance.addPostFrameCallback(
            (_) => safety.load(plan.id),
          );
        }
        return _confirmed(context, controller, plan, selected, safety);
      }

      return DateOptionsScreen(
        controller: controller,
        onBack: widget.onBack,
        onPropose: () => setState(() => _proposing = true),
        onOpenLink: (url) => _open(context, url),
        linkFailure: _linkFailure,
      );
    },
  );

  /// The confirmed date, and the M9-C surfaces that hang off it (M1 DT-13).
  Widget _confirmed(
    BuildContext context,
    DatesController controller,
    DatePlan plan,
    DateOption selected,
    DateSafetyController? safety,
  ) {
    final l10n = L10n.of(context);
    final when = selected.when;
    // ONLY A REAL NAME AND ADDRESS. While a Google venue loads or is stale, its display lines
    // are status copy ("Loading venue details"), which must never become a calendar title or
    // a shared place.
    final details = controller.detailsFor(selected.id).details;
    final fixture = selected.venue.source != VenueSource.googlePlaces;
    final venueName = fixture ? selected.venue.name : details?.name;
    final venueAddress = fixture ? selected.venue.address : details?.address;
    final place = [
      venueName,
      venueAddress,
    ].whereType<String>().where((s) => s.isNotEmpty).join(', ');
    String label(DateTime t) => l10n.dateWhen(t, t);

    if (safety != null) {
      return ListenableBuilder(
        listenable: safety,
        builder: (context, _) {
          // DT-17 DUE: the informational interstitial, until answered or set aside.
          if (!_askDismissed && checkinNeedsAnswer(safety, DateTime.now())) {
            return CheckinAsk(
              onOk: () => safety.resolve(),
              onLater: () => setState(() => _askDismissed = true),
            );
          }
          switch (_afterCare) {
            case _AfterCare.share:
              return TrustedShareScreen(
                controller: safety,
                when: when == null ? null : label(when),
                place: place.isEmpty ? null : place,
                onBack: () => setState(() => _afterCare = _AfterCare.none),
              );
            case _AfterCare.checkin when when != null:
              return CheckinScreen(
                controller: safety,
                planId: plan.id,
                dateAt: when,
                timeLabel: label,
                defaultLocale: Localizations.localeOf(context).toLanguageTag(),
                onBack: () => setState(() => _afterCare = _AfterCare.none),
              );
            case _AfterCare.feedback:
              return DateFeedbackScreen(
                controller: safety,
                onBack: () => setState(() => _afterCare = _AfterCare.none),
                onToConnection: widget.onBack,
              );
            default:
              break;
          }
          return DateConfirmedScreen(
            controller: controller,
            option: selected,
            onBack: widget.onBack,
            onOpenLink: (url) => _open(context, url),
            linkFailure: _linkFailure,
            safety: safety,
            onAddToCalendar: when == null
                ? null
                : () => safety.addToCalendar(
                    CalendarEntry(
                      // THE PLACE, NEVER THE PERSON: calendars sync to third parties.
                      title: (venueName == null || venueName.isEmpty)
                          ? l10n.dateCalendarTitlePlain
                          : l10n.dateCalendarTitle(venueName),
                      begin: when,
                      // An editable default length; the person changes it in their calendar.
                      end: when.add(const Duration(hours: 2)),
                      location: venueAddress ?? '',
                    ),
                  ),
            onShare: () => setState(() => _afterCare = _AfterCare.share),
            onCheckin: () => setState(() => _afterCare = _AfterCare.checkin),
            onFeedback: () => setState(() => _afterCare = _AfterCare.feedback),
            onSafetyResources: widget.onSafetyResources == null
                ? null
                : () => widget.onSafetyResources!(plan.id),
          );
        },
      );
    }

    return DateConfirmedScreen(
      controller: controller,
      option: selected,
      onBack: widget.onBack,
      onOpenLink: (url) => _open(context, url),
      linkFailure: _linkFailure,
    );
  }
}

class _Waiting extends StatelessWidget {
  const _Waiting();

  @override
  Widget build(BuildContext context) => const TwinninScreen(
    surfaceClass: SurfaceClass.workshop,
    // NO PROGRESS INDICATOR (rule 29). A bar that stalls is worse than none.
    child: SizedBox.shrink(),
  );
}

class _StartPlan extends StatelessWidget {
  const _StartPlan({required this.onStart, required this.onBack});

  final VoidCallback onStart;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    return TwinninScreen(
      surfaceClass: SurfaceClass.workshop,
      child: ContentColumn(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: Space.s6),
            TwinninText.displayL(l10n.dateOptionsTitle),
            const SizedBox(height: Space.s3),
            TwinninText.body(l10n.dateEmptyBody),
            const SizedBox(height: Space.s5),
            _StartButton(onStart: onStart),
          ],
        ),
      ),
    );
  }
}

class _StartButton extends StatelessWidget {
  const _StartButton({required this.onStart});

  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    return GestureDetector(
      onTap: onStart,
      behavior: HitTestBehavior.opaque,
      child: Semantics(
        button: true,
        label: l10n.dateProposeFirst,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: Space.s3),
          child: TwinninText.title(l10n.dateProposeFirst),
        ),
      ),
    );
  }
}
