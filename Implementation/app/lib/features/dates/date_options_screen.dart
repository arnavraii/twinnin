/// date_options_screen.dart — M9-A. DT-10 / C7-DateOptions: the options and the voting.
///
/// **AN EDITORIAL LIST, NOT A STACK OF CARDS** (M3 §2.6, rule 33, AP-1). Three equally
/// weighted rounded containers holding different content is the exact pattern the design
/// system prohibits, and it was the first version of this surface in M3 before it was
/// rebuilt. Structure here comes from typography, whitespace and hairlines:
///
///   * the option both people have voted for carries the emphasis — it earns it by being
///     the decision, not by being first;
///   * every other option is a RULED ROW with no container at all;
///   * unselected options stay fully visible and votable. Emphasis does not remove them,
///     because a plan with one visible option is a plan nobody can change their mind about.
///
/// **An ineligible option is EXPLAINED, never silently absent** (M3 §2.6, CR-010). A drinks
/// option that cannot be confirmed because of the venue's drinking age stays on screen with
/// the reason stated. Removing it would leave somebody wondering whether they imagined
/// proposing it — and the explanation is about the RULE, never about which of the two of
/// them is too young.
///
/// **Nothing here decides anything** (rule 6). Eligibility, confirmation and whether a
/// notice is outstanding all arrive from the server.
library;

import 'package:flutter/widgets.dart';

import '../../app/dates_controller.dart';
import '../../design/components/back.dart';
import '../../design/components/pill.dart';
import '../../design/components/screen.dart';
import '../../design/components/text.dart';
import '../../design/surface.dart';
import '../../design/theme.dart';
import '../../design/tokens/colours.dart';
import '../../design/tokens/space.dart';
import '../../domain/dates.dart';
import '../../l10n/app_localizations.dart';
import '../shared/choice_row.dart';
import 'venue_display.dart';

class DateOptionsScreen extends StatelessWidget {
  const DateOptionsScreen({
    required this.controller,
    required this.onBack,
    required this.onPropose,
    this.onOpenLink,
    this.photoImage,
    this.linkFailure,
    super.key,
  });

  final DatesController controller;
  final VoidCallback onBack;
  final VoidCallback onPropose;

  /// Opens a validated external link — a photographer's profile, a source photo on Google
  /// Maps. Null in a fixture build, where nothing links out.
  final void Function(String url)? onOpenLink;

  /// Overrides the photo's image for a GOLDEN, which cannot reach the network.
  final ImageProvider? photoImage;

  /// Set when a link could not be opened. Said on THIS surface, under the title, so a tap
  /// that did nothing is never silent.
  final String? linkFailure;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      final l10n = L10n.of(context);
      final plan = controller.plan;

      return TwinninScreen(
        // CLASS C UTILITY, in daylight. A date plan is coordination, not
        // theatre — `ground.0` is exclusive to Class A (rule 21), and this
        // surface is evaluated for brighter treatment first (rule 22).
        surfaceClass: SurfaceClass.workshop,
        chrome: BackChrome(onBack: onBack),
        child: ContentColumn(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: Space.s4),
                TwinninText.displayL(l10n.dateOptionsTitle),
                if (linkFailure != null) ...[
                  const SizedBox(height: Space.s2),
                  TwinninText.caption(linkFailure!),
                ],
                const SizedBox(height: Space.s4),
                if (plan == null || plan.options.isEmpty)
                  _Empty(onPropose: onPropose)
                else
                  ..._options(context, plan, l10n),
                const SizedBox(height: Space.s6),
                // A QUIET TEXT ACTION, not a bordered button (M3 §2.6).
                if (plan != null && plan.state == DatePlanState.open)
                  Pill(
                    label: l10n.dateSuggestAnother,
                    onPressed: controller.busy ? null : onPropose,
                  ),
                if (plan != null && plan.state == DatePlanState.open) ...[
                  const SizedBox(height: Space.s3),
                  ChoiceRow(
                    title: l10n.dateCancelPlan,
                    detail: l10n.dateCancelPlanDetail,
                    onTap: controller.busy ? null : controller.cancel,
                  ),
                ],
                const SizedBox(height: Space.s6),
              ],
            ),
          ),
        ),
      );
    },
  );

  List<Widget> _options(BuildContext context, DatePlan plan, L10n l10n) {
    final rows = <Widget>[];
    for (final option in plan.options) {
      final emphasised = option.bothVoted || option.id == plan.selectedOptionId;
      final details = controller.detailsFor(option.id);
      // FETCHED AT RENDER TIME, once per surface, and only for provider venues. The
      // emphasised option also asks for its photograph; no other row does.
      if (option.venue.source == VenueSource.googlePlaces &&
          details.status == VenueDetailsStatus.none) {
        WidgetsBinding.instance.addPostFrameCallback(
          (_) => controller.loadDetails(option, includePhoto: emphasised),
        );
      }
      rows.add(
        _OptionRow(
          option: option,
          details: details,
          onRetryDetails: () => controller.loadDetails(
            option,
            includePhoto: emphasised,
            force: true,
          ),
          onOpenLink: onOpenLink,
          photoImage: photoImage,
          emphasised: emphasised,
          pending: controller.pendingOptionId == option.id,
          planClosed: plan.state != DatePlanState.open,
          onVote: () => controller.vote(option.id, withdraw: option.myVote),
          onAcknowledge: () => controller.acknowledge(option.id),
        ),
      );
    }
    return rows;
  }
}

class _Empty extends StatelessWidget {
  const _Empty({required this.onPropose});

  final VoidCallback onPropose;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TwinninText.displayM(l10n.dateEmptyTitle),
        const SizedBox(height: Space.s3),
        TwinninText.body(l10n.dateEmptyBody),
        const SizedBox(height: Space.s5),
        Pill(
          label: l10n.dateProposeFirst,
          emphasis: PillEmphasis.filled,
          onPressed: onPropose,
        ),
      ],
    );
  }
}

class _OptionRow extends StatelessWidget {
  const _OptionRow({
    required this.option,
    required this.details,
    required this.onRetryDetails,
    required this.onOpenLink,
    required this.photoImage,
    required this.emphasised,
    required this.pending,
    required this.planClosed,
    required this.onVote,
    required this.onAcknowledge,
  });

  final DateOption option;
  final VenueDetailsResult details;
  final VoidCallback onRetryDetails;
  final void Function(String url)? onOpenLink;
  final ImageProvider? photoImage;
  final bool emphasised;
  final bool pending;
  final bool planClosed;
  final VoidCallback onVote;
  final VoidCallback onAcknowledge;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final brightness = MediaQuery.platformBrightnessOf(context);
    final when = option.when;
    final lines = VenueLines.of(l10n, option, details);
    final photo = details.details?.photo;

    return Padding(
      padding: const EdgeInsets.only(bottom: Space.s4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // THE M3 §2.6 MEDIA BAND — only on the emphasised option, only with
          // the venue's own photograph. No photograph is the typographic
          // treatment below, never a stand-in image.
          if (emphasised && photo != null) ...[
            VenueMediaBand(
              photo: photo,
              image: photoImage,
              onOpenLink: onOpenLink ?? (_) {},
            ),
            const SizedBox(height: Space.s3),
          ],
          // TIME FIRST, in the display face. It is what somebody checks when
          // they glance at a plan (M3 §2.7).
          if (when != null)
            emphasised
                ? TwinninText.displayM(l10n.dateWhen(when, when))
                : TwinninText.bodyL(l10n.dateWhen(when, when)),
          const SizedBox(height: Space.s1),
          TwinninText.body(lines.name),
          if (lines.address != null) ...[
            const SizedBox(height: Space.s1),
            TwinninText.caption(lines.address!),
          ],
          // NULL HOURS ARE A REAL ANSWER. The row says the venue publishes
          // none rather than rendering an empty line or inventing some.
          if (lines.hours != null) ...[
            const SizedBox(height: Space.s1),
            TwinninText.caption(lines.hours!),
          ],
          if (lines.price != null) ...[
            const SizedBox(height: Space.s1),
            TwinninText.caption(lines.price!),
          ],
          // R-2: a sample venue says so, in the same container as the venue.
          if (lines.sample) ...[
            const SizedBox(height: Space.s1),
            const SampleVenueMark(),
          ],
          // GOOGLE'S CONTENT CARRIES GOOGLE'S NAME, in the same container and
          // directly beneath what it attributes.
          if (lines.fromProvider) ...[
            const SizedBox(height: Space.s2),
            const GoogleMapsAttribution(),
          ],
          if (lines.retryable) ...[
            const SizedBox(height: Space.s2),
            Pill(label: l10n.dateVenueRetry, onPressed: onRetryDetails),
          ],
          if (option.note != null) ...[
            const SizedBox(height: Space.s2),
            TwinninText.body(option.note!),
          ],

          // THE GATE, EXPLAINED rather than silently absent.
          if (!option.eligible) ...[
            const SizedBox(height: Space.s2),
            TwinninText.caption(_gateCopy(l10n, option), ink: InkLevel.lo),
          ],

          // THE NOTICE. Blocking before confirmation, and acknowledged by each
          // person separately — one cannot accept it for the other (FDD A5).
          if (option.requiresCrossBorder) ...[
            const SizedBox(height: Space.s2),
            TwinninText.caption(l10n.dateCrossBorderNotice),
            if (option.awaitingMyAcknowledgement && !planClosed) ...[
              const SizedBox(height: Space.s2),
              Pill(
                label: l10n.dateAcknowledgeTravel,
                onPressed: pending ? null : onAcknowledge,
              ),
            ] else if (option.awaitingTheirAcknowledgement) ...[
              const SizedBox(height: Space.s1),
              TwinninText.caption(
                l10n.dateAwaitingTheirNotice,
                ink: InkLevel.lo,
              ),
            ],
          ],

          const SizedBox(height: Space.s2),
          // VOTES ARE VISIBLE TO BOTH, by design (FDD B4): this is
          // coordination, not a private consent decision, and deliberately
          // unlike Keep Talking.
          TwinninText.caption(_voteCopy(l10n, option)),
          if (!planClosed) ...[
            const SizedBox(height: Space.s2),
            Pill(
              label: option.myVote ? l10n.dateUnvote : l10n.dateVote,
              // AN INELIGIBLE OPTION CANNOT BE VOTED FOR. The server would
              // refuse to confirm it anyway; disabling the control here says
              // so before the tap rather than after it.
              onPressed: (pending || !option.eligible) ? null : onVote,
            ),
          ],
          const SizedBox(height: Space.s3),
          Container(
            height: 0.5,
            color: Inks.faint.of(brightness).withValues(alpha: 0.28),
          ),
        ],
      ),
    );
  }

  /// WHY IT CANNOT BE CONFIRMED — the rule, never the person.
  ///
  /// `under_minimum_age` deliberately does not say which of the two is too
  /// young: the surface is shown to both, and naming one would disclose their
  /// age to the other.
  String _gateCopy(L10n l10n, DateOption option) => switch (option.gateReason) {
    GateReason.underMinimumAge => l10n.dateGateUnderAge(option.minimumAge ?? 0),
    GateReason.noPolicy => l10n.dateGateNoPolicy,
    _ => l10n.dateGateUnavailable,
  };

  String _voteCopy(L10n l10n, DateOption option) {
    if (option.myVote && option.theirVote) return l10n.dateVotedBoth;
    if (option.myVote) return l10n.dateVotedMine;
    if (option.theirVote) return l10n.dateVotedTheirs;
    return l10n.dateVotedNeither;
  }
}
