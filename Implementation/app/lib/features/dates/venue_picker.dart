/// venue_picker.dart — M9-B. DT-04 / DT-05: choosing where.
///
/// **THE AREA IS CHOSEN, NEVER DETECTED.** There is no "near me", no permission prompt and
/// no coordinate anywhere in this file or the call it makes. The person picks an area by
/// name, the way somebody says "somewhere downtown" — and the default is **anywhere**,
/// which is honest rather than a fallback, because the product genuinely does not know
/// where they are (rules 43, 54).
///
/// **The search is transient.** Nothing about it is stored, here or on the server. What
/// somebody looked for and when is a movement profile assembled one row at a time.
///
/// **THE M3 §2.6 MEDIA BAND, decided here.** The approved design gives the emphasised
/// option a full-width media band with a scrim. That needs venue photography, and the only
/// source would be a provider whose terms restrict copying and caching images. So:
///
///   * the architecture is in place — a venue carries `photoRef`, a PROVIDER REFERENCE
///     rather than bytes, so media can be fetched at render time under the provider's own
///     terms without us storing anything;
///   * with no provider approved, `photoRef` is null everywhere and the surface renders
///     its **typographic** treatment, which is complete and shippable as it stands;
///   * **no placeholder photography is invented to satisfy the visual clause.** A stock
///     image of a café that is not the café would be a picture of somewhere the person is
///     not going. The media band is therefore carried as an explicit dependency on the
///     provider decision, not quietly marked done.
library;

import 'package:flutter/widgets.dart';

import '../../app/dates_controller.dart';
import '../../design/components/back.dart';
import '../../design/components/pill.dart';
import '../../design/components/screen.dart';
import '../../design/components/text.dart';
import '../../design/surface.dart';
import '../../design/theme.dart';
import '../../design/tokens/space.dart';
import '../../domain/dates.dart';
import '../../l10n/app_localizations.dart';
import '../shared/choice_row.dart';
import 'venue_display.dart';

class VenuePicker extends StatelessWidget {
  const VenuePicker({
    required this.controller,
    required this.dateType,
    required this.onChosen,
    required this.onBack,
    super.key,
  });

  final DatesController controller;
  final DateType dateType;
  final void Function(VenueChoice) onChosen;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      final l10n = L10n.of(context);

      return TwinninScreen(
        surfaceClass: SurfaceClass.workshop,
        chrome: BackChrome(onBack: onBack),
        child: ContentColumn(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: Space.s4),
                TwinninText.displayL(l10n.dateVenueSearchTitle),

                const SizedBox(height: Space.s5),
                TwinninText.title(l10n.dateVenueArea),
                const SizedBox(height: Space.s2),
                // ANYWHERE IS THE DEFAULT AND THE FIRST ROW — for fixtures. With
                // a real provider there is no "anywhere" to send, and the product
                // will not fill one in from where the person is (rule 43).
                if (!controller.requiresArea)
                  ChoiceRow(
                    title: l10n.dateVenueAnyArea,
                    selected: controller.selectedAreaId == null,
                    onTap: () => controller.searchVenues(dateType: dateType),
                  ),
                for (final area in controller.areas)
                  ChoiceRow(
                    title: area.name,
                    selected: controller.selectedAreaId == area.id,
                    // THE CHOICE IS MARKED in Google mode, where it decides the
                    // jurisdiction (M9-B.1).
                    showMark: controller.requiresArea,
                    onTap: () => controller.searchVenues(
                      areaId: area.id,
                      dateType: dateType,
                    ),
                  ),

                // THE KIND OF PLACE, in provider mode. One search per area and
                // category the person chose — a filter, never a decision.
                if (controller.requiresArea &&
                    controller.categories.isNotEmpty) ...[
                  const SizedBox(height: Space.s5),
                  TwinninText.title(l10n.dateVenueKind),
                  const SizedBox(height: Space.s2),
                  for (final category in controller.categories)
                    ChoiceRow(
                      title: l10n.dateVenueCategory(category),
                      selected: controller.selectedCategory == category,
                      showMark: true,
                      onTap: () => controller.chooseCategory(category),
                    ),
                ],

                const SizedBox(height: Space.s5),
                if (controller.venuesUnavailable)
                  // A TIMEOUT IS WORTH RETRYING and says so; anything else —
                  // offline included — reads as unavailable. Neither fails the plan.
                  controller.venueFailureCode == 'venue_provider_timeout'
                      ? _Message(
                          title: l10n.dateVenueTimeout,
                          body: l10n.dateVenueTimeoutBody,
                          onRetry: () => controller.searchVenues(
                            areaId: controller.selectedAreaId,
                            dateType: dateType,
                          ),
                        )
                      : _Message(
                          title: l10n.dateVenueFailed,
                          body: l10n.dateVenueFailedBody,
                          onRetry: controller.requiresArea
                              ? () => controller.searchVenues(
                                  areaId: controller.selectedAreaId,
                                  dateType: dateType,
                                )
                              : null,
                        )
                else if (controller.requiresArea &&
                    (controller.selectedAreaId == null ||
                        controller.selectedCategory == null))
                  // NOT SEARCHED YET, which is different from "nothing there".
                  _Message(
                    title: l10n.dateVenueChooseFirst,
                    body: l10n.dateVenueChooseFirstBody,
                  )
                else if (controller.venues.isEmpty)
                  // AN EMPTY RESULT IS A REAL ANSWER, not an error — low local
                  // density is normal outside big cities.
                  _Message(
                    title: l10n.dateVenueEmpty,
                    body: l10n.dateVenueEmptyBody,
                  )
                else ...[
                  // GOOGLE'S RESULTS ARE INTRODUCED AS GOOGLE'S, above the list —
                  // seen before the first result rather than after the last one,
                  // and kept in the same column as the content it attributes
                  // (M9-B.1).
                  if (controller.venues.any(
                    (v) => v.source == VenueSource.googlePlaces,
                  )) ...[
                    TwinninText.title(l10n.dateVenueResults),
                    const SizedBox(height: Space.s1),
                    const GoogleMapsAttribution(),
                    const SizedBox(height: Space.s2),
                  ],
                  for (final venue in controller.venues)
                    _VenueRow(venue: venue, onTap: () => onChosen(venue)),
                ],

                const SizedBox(height: Space.s6),
              ],
            ),
          ),
        ),
      );
    },
  );
}

class _Message extends StatelessWidget {
  const _Message({required this.title, required this.body, this.onRetry});

  final String title;
  final String body;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      TwinninText.title(title),
      const SizedBox(height: Space.s2),
      TwinninText.body(body),
      if (onRetry != null) ...[
        const SizedBox(height: Space.s3),
        Pill(label: L10n.of(context).dateVenueRetry, onPressed: onRetry),
      ],
    ],
  );
}

class _VenueRow extends StatelessWidget {
  const _VenueRow({required this.venue, required this.onTap});

  final VenueChoice venue;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);

    // THE PRICE BAND TRAVELS WITH ITS CURRENCY, always. An amount or a band with
    // no currency beside it is how somebody reads a US price as a Canadian one,
    // and no conversion is offered anywhere (FDD A5).
    final band = venue.priceBand;
    final currency = venue.currency;
    final price = (band == null || currency == null)
        ? null
        : l10n.dateVenuePriceIn(l10n.dateVenuePrice(band.toString()), currency);

    // A PROVIDER RESULT SHOWS WHAT THE SEARCH ASKED FOR: its address. Hours and price
    // are fetched once an option exists — asking for them here would bill every search
    // at a dearer tier for lines nobody has chosen yet.
    final detail = venue.source == VenueSource.googlePlaces
        ? venue.address
        : [
            // R-2: A SAMPLE VENUE SAYS SO FIRST, before anything that reads like a real listing.
            l10n.dateSampleVenue,
            // NULL HOURS ARE A REAL ANSWER, said rather than left blank.
            venue.hours ?? l10n.dateHoursUnknown,
            ?price,
            ?venue.area,
          ].join(' · ');

    return ChoiceRow(
      // A LONG NAME MUST SURVIVE. ChoiceRow wraps rather than truncating, which
      // is why a deliberately unreasonable name is one of the DEV fixtures.
      title: venue.name,
      detail: detail,
      onTap: onTap,
    );
  }
}
