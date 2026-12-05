/// date_confirmed_screen.dart — M9-A. DT-12 / C8-DateConfirmed.
///
/// **TIME FIRST, at display scale** (M3 §2.7). What somebody checks when they glance at a
/// confirmed date is when it is, not where — so "Saturday, 11:00" leads, and the venue,
/// address and booking state follow as ruled rows.
///
/// **ZERO ember fills** (D-M3-12). A confirmed plan has no primary action: the decision is
/// made, and inventing a button to fill the space would be noise. Cancelling is available
/// as a quiet row, which is the only thing left to do here.
///
/// **BOOKING IS NOT THE PLAN** (FDD 5.12, FDD 7). The plan is confirmed; nothing has been
/// reserved. The row says so in plain words — "Not booked — walk in" — because a surface
/// that left booking state out would let somebody infer a reservation that does not exist.
/// M9-B adds real booking; until then the honest statement is that Twinnin reserved
/// nothing.
library;

import 'package:flutter/widgets.dart';

import '../../app/dates_controller.dart';
import '../../design/components/back.dart';
import '../../design/components/screen.dart';
import '../../design/components/text.dart';
import '../../design/surface.dart';
import '../../design/theme.dart';
import '../../design/tokens/space.dart';
import '../../domain/dates.dart';
import '../../l10n/app_localizations.dart';
import '../../app/date_safety_controller.dart';
import '../shared/choice_row.dart';
import 'venue_display.dart';

class DateConfirmedScreen extends StatelessWidget {
  const DateConfirmedScreen({
    required this.controller,
    required this.option,
    required this.onBack,
    required this.onOpenLink,
    this.linkFailure,
    this.safety,
    this.onAddToCalendar,
    this.onShare,
    this.onCheckin,
    this.onFeedback,
    this.onSafetyResources,
    super.key,
  });

  /// M9-D: help where the person lives and, if different, where the date is.
  final VoidCallback? onSafetyResources;

  /// M9-C (DT-14, DT-16, DT-17, DT-18). Null where the after-care surfaces are not offered.
  final DateSafetyController? safety;
  final VoidCallback? onAddToCalendar;
  final VoidCallback? onShare;
  final VoidCallback? onCheckin;
  final VoidCallback? onFeedback;

  final DatesController controller;
  final DateOption option;
  final VoidCallback onBack;

  /// Opens an external link, already validated. The surface never launches one itself.
  final void Function(String url) onOpenLink;

  /// Set when a link could not be opened. Shown beside the control that failed rather than
  /// as a dialog: the person is still on the surface they were using.
  final String? linkFailure;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final when = option.when;
    final details = controller.detailsFor(option.id);
    final lines = VenueLines.of(l10n, option, details);
    // A PROVIDER VENUE'S DISPLAY IS FETCHED NOW, never read from storage.
    if (option.venue.source == VenueSource.googlePlaces &&
        details.status == VenueDetailsStatus.none) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => controller.loadDetails(option),
      );
    }
    final mapsUri = details.details?.googleMapsUri;

    return TwinninScreen(
      surfaceClass: SurfaceClass.workshop,
      chrome: BackChrome(onBack: onBack),
      child: ContentColumn(
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: Space.s5),
              TwinninText.title(l10n.dateConfirmedTitle),
              const SizedBox(height: Space.s2),
              // THE TIME, at display scale, in each participant's own timezone.
              if (when != null) TwinninText.displayL(l10n.dateWhen(when, when)),
              const SizedBox(height: Space.s6),

              _Row(label: l10n.dateProposeVenue, value: lines.name),
              if (lines.address != null) _Row(label: '', value: lines.address!),
              if (lines.hours != null) _Row(label: '', value: lines.hours!),
              if (lines.price != null) _Row(label: '', value: lines.price!),
              // R-2: the plan both people agreed to still says the venue is a sample.
              if (lines.sample) const SampleVenueMark(),
              if (lines.fromProvider) ...[
                const GoogleMapsAttribution(),
                if (mapsUri != null) ...[
                  const SizedBox(height: Space.s2),
                  ChoiceRow(
                    title: l10n.dateOpenInMaps,
                    detail: l10n.dateLinkLeaving(
                      Uri.tryParse(mapsUri)?.host ?? mapsUri,
                    ),
                    onTap: () => onOpenLink(mapsUri),
                  ),
                ],
              ],
              if (lines.retryable)
                ChoiceRow(
                  title: l10n.dateVenueRetry,
                  onTap: () => controller.loadDetails(option, force: true),
                ),

              const SizedBox(height: Space.s5),
              // BOOKING, STATED RATHER THAN OMITTED — and read from the
              // SERVER's booking state, which lives in its own table. A
              // confirmed plan is two people agreeing and says nothing about
              // a venue holding a table (FDD 5.12, FDD 7).
              _Booking(
                controller: controller,
                onOpenLink: onOpenLink,
                // A PROVIDER VENUE'S SITE comes from the details fetched now; we keep
                // no copy of it to put on the booking row.
                providerWebsite: details.details?.websiteUrl,
              ),
              if (linkFailure != null) ...[
                const SizedBox(height: Space.s2),
                TwinninText.caption(linkFailure!),
              ],

              if (option.note != null) ...[
                const SizedBox(height: Space.s5),
                TwinninText.body(option.note!),
              ],

              // AFTER-CARE, as ruled rows (M1 DT-13). Every one is the person's own: what
              // they add, share, schedule or answer is never shown to the other person.
              if (safety case final s?) ...[
                const SizedBox(height: Space.s5),
                if (onAddToCalendar != null)
                  ChoiceRow(
                    title: l10n.dateAddToCalendar,
                    detail: l10n.dateAddToCalendarDetail,
                    onTap: onAddToCalendar,
                  ),
                ChoiceRow(
                  title: l10n.dateShareTrusted,
                  detail: l10n.dateShareTrustedDetail,
                  onTap: onShare,
                ),
                ChoiceRow(
                  title: l10n.dateCheckinRow,
                  detail: (s.checkin?.live ?? false)
                      ? l10n.dateCheckinRowOn(
                          l10n.dateWhen(s.checkin!.dueAt, s.checkin!.dueAt),
                        )
                      : l10n.dateCheckinRowOff,
                  onTap: onCheckin,
                ),
                if (s.feedback.eligible)
                  ChoiceRow(
                    title: l10n.dateFeedbackRow,
                    detail: l10n.dateFeedbackDetail,
                    onTap: onFeedback,
                  ),
                if (onSafetyResources != null)
                  ChoiceRow(
                    title: l10n.dateSafetyResources,
                    detail: l10n.dateSafetyResourcesDetail,
                    onTap: onSafetyResources,
                  ),
                if (s.actionUnavailable) ...[
                  const SizedBox(height: Space.s2),
                  TwinninText.caption(l10n.dateActionUnavailable),
                ],
              ],

              const SizedBox(height: Space.s6),
              ChoiceRow(
                title: l10n.dateCancelPlan,
                detail: l10n.dateCancelPlanDetail,
                onTap: controller.busy ? null : controller.cancel,
              ),
              const SizedBox(height: Space.s6),
            ],
          ),
        ),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: Space.s2),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (label.isNotEmpty) ...[
          TwinninText.caption(label),
          const SizedBox(height: Space.s1),
        ],
        TwinninText.body(value),
      ],
    ),
  );
}

/// The booking section.
///
/// **"Reserved" renders on ONE condition**: the server reports `confirmed` AND a provider
/// reference exists. `BookingStatus.isReserved` requires both, so a state set optimistically
/// without evidence cannot produce the sentence — and with no partner contracts (M0 S5) it
/// is unreachable today, which is the honest state rather than a gap.
///
/// Every other state says what is actually true: not booked, or that we know somebody left
/// and nothing more.
class _Booking extends StatelessWidget {
  const _Booking({
    required this.controller,
    required this.onOpenLink,
    this.providerWebsite,
  });

  final DatesController controller;
  final void Function(String url) onOpenLink;
  final String? providerWebsite;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final booking = controller.booking;
    final option = controller.plan?.selected;

    final (title, detail) = switch (booking?.state) {
      // THE ONLY CLAIM OF A HELD TABLE, and it needs the provider's own
      // reference beside the state.
      BookingState.confirmed when booking!.isReserved => (
        l10n.dateBookingReserved(booking.provider ?? ''),
        null,
      ),
      BookingState.handoffStarted => (
        l10n.dateBookingHandoffStarted,
        l10n.dateBookingHandoffDetail,
      ),
      BookingState.failed => (
        l10n.dateBookingFailed,
        l10n.dateBookingFailedDetail,
      ),
      BookingState.unavailable => (
        l10n.dateBookingUnavailable,
        l10n.dateBookingUnavailableDetail,
      ),
      // INCLUDING `confirmed` WITHOUT A REFERENCE, which falls here
      // deliberately: a state with no evidence behind it is not a reservation.
      _ => (l10n.dateBookingNotBooked, l10n.dateBookingNotBookedDetail),
    };

    final bookingUrl = booking?.bookingUrl;
    final websiteUrl = booking?.websiteUrl ?? providerWebsite;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TwinninText.body(title),
        if (detail != null) ...[
          const SizedBox(height: Space.s1),
          TwinninText.caption(detail),
        ],
        if (option != null && bookingUrl != null) ...[
          const SizedBox(height: Space.s3),
          ChoiceRow(
            title: l10n.dateOpenBookingPage,
            detail: l10n.dateLinkLeaving(_host(bookingUrl)),
            onTap: () {
              // THE HANDOFF IS RECORDED BEFORE LEAVING, because once the person
              // is in a browser we may never hear from them again. It records
              // that they left — never that anything came of it.
              controller.startHandoff(option.id);
              onOpenLink(bookingUrl);
            },
          ),
        ],
        if (websiteUrl != null)
          ChoiceRow(
            title: l10n.dateOpenVenueSite,
            // NAMES THE HOST BEFORE LEAVING. The product says where it is
            // sending somebody rather than judging the destination for them.
            detail: l10n.dateLinkLeaving(_host(websiteUrl)),
            onTap: () => onOpenLink(websiteUrl),
          ),
      ],
    );
  }

  String _host(String url) => Uri.tryParse(url)?.host ?? url;
}
