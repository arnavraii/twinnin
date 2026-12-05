/// date_propose_screen.dart — M9-A. DT-02 / DT-04 / DT-06 / DT-07: proposing an option.
///
/// **One screen rather than a four-step wizard.** M1 lists type, venue, time and review as
/// separate screens; collapsing them is a deliberate M9-A decision, recorded in the
/// checkpoint: with a fixed list of DEV venues there is nothing to search and nothing to
/// page through, so four screens would be four taps to express one sentence. When M9-B
/// brings real venue search, venue selection earns its own surface and this splits.
///
/// **No type is hidden because of the drinking age** (M3 §2.6, CR-010). Every approved type
/// is offered; a drinks option at a venue whose jurisdiction forbids it is proposed, and the
/// options list then says plainly that it cannot be confirmed and why. Silently removing it
/// would leave somebody wondering whether they imagined the option — and the gate is per
/// VENUE, so a type that is unavailable at one venue is available at the next.
library;

import 'package:flutter/widgets.dart';

import '../../app/dates_controller.dart';
import '../../design/components/back.dart';
import '../../design/components/pill.dart';
import '../../design/components/screen.dart';
import '../../design/components/text.dart';
import '../../design/components/text_area.dart';
import '../../design/surface.dart';
import '../../design/theme.dart';
import '../../design/tokens/space.dart';
import '../../domain/dates.dart';
import '../../l10n/app_localizations.dart';
import '../shared/choice_row.dart';

class DateProposeScreen extends StatefulWidget {
  const DateProposeScreen({
    required this.controller,
    required this.onBack,
    required this.onProposed,
    required this.onPickVenue,
    super.key,
  });

  final DatesController controller;
  final VoidCallback onBack;
  final VoidCallback onProposed;

  /// Opens the venue picker. Separate surface because venue SEARCH is its own
  /// job once areas and categories exist (M9-B).
  final VoidCallback onPickVenue;

  @override
  State<DateProposeScreen> createState() => DateProposeScreenState();
}

/// Public so the flow can hand back a venue chosen on the picker surface. The state is
/// the draft the person is composing; keeping it here means leaving for the picker and
/// coming back does not lose the time, the type or the note they already set.
class DateProposeScreenState extends State<DateProposeScreen> {
  /// THE CHOSEN VENUE ITSELF, not an id to look up again: the search list changes as the
  /// person changes category, and a choice must not vanish because the list moved on.
  VenueChoice? _venue;
  DateType _type = DateType.coffee;
  late DateTime _when = _defaultWhen();

  /// THE DECLARATION. Null means UNANSWERED, which is not the same as "no" — the
  /// control starts with neither option chosen, and the send stays disabled until
  /// the person answers. Defaulting it to false would be the bypass with a
  /// friendlier face.
  bool? _involvesAlcohol;
  final _note = TextEditingController();
  final _noteFocus = FocusNode();

  /// A SENSIBLE DEFAULT RATHER THAN AN EMPTY FIELD: the next whole hour, three
  /// days out, in the person's own timezone. A date in the past is refused by
  /// the server, so the default is never one.
  static DateTime _defaultWhen() {
    final now = DateTime.now().add(const Duration(days: 3));
    return DateTime(now.year, now.month, now.day, now.hour + 1);
  }

  @override
  void dispose() {
    _note.dispose();
    _noteFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);

    return TwinninScreen(
      surfaceClass: SurfaceClass.workshop,
      chrome: BackChrome(onBack: widget.onBack),
      child: ContentColumn(
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: Space.s4),
              TwinninText.displayL(l10n.dateProposeTitle),
              const SizedBox(height: Space.s5),

              TwinninText.title(l10n.dateProposeVenue),
              const SizedBox(height: Space.s2),
              // THE PICKER OWNS SEARCH. This row shows what was chosen and
              // opens it; the areas and categories live there, where choosing
              // an area is the only way the product ever narrows a search.
              ChoiceRow(
                title: _chosenVenue()?.name ?? l10n.dateVenueSearchTitle,
                detail: _chosenVenueDetail(l10n),
                selected: _venue != null,
                onTap: widget.onPickVenue,
              ),

              const SizedBox(height: Space.s5),
              TwinninText.title(l10n.dateProposeType),
              const SizedBox(height: Space.s2),
              for (final t in DateType.values)
                ChoiceRow(
                  title: _typeLabel(l10n, t),
                  selected: t == _type,
                  onTap: () => setState(() => _type = t),
                ),

              // ASKED ONLY WHERE THE SERVER CANNOT CLASSIFY THE TYPE ITSELF.
              // For `drinks` the answer is already yes and no control appears,
              // because offering one would imply it could be answered no.
              if (dateTypeNeedsAlcoholDeclaration(_type)) ...[
                const SizedBox(height: Space.s5),
                TwinninText.title(l10n.dateAlcoholQuestion),
                const SizedBox(height: Space.s1),
                TwinninText.caption(l10n.dateAlcoholDetail),
                const SizedBox(height: Space.s2),
                ChoiceRow(
                  title: l10n.dateAlcoholYes,
                  selected: _involvesAlcohol == true,
                  onTap: () => setState(() => _involvesAlcohol = true),
                ),
                ChoiceRow(
                  title: l10n.dateAlcoholNo,
                  selected: _involvesAlcohol == false,
                  onTap: () => setState(() => _involvesAlcohol = false),
                ),
                // THE VENUE MAY OVERRIDE THE ANSWER, and the surface says so
                // BEFORE the person answers rather than letting a refusal
                // arrive later with no explanation.
                if (_venueServesAlcohol()) ...[
                  const SizedBox(height: Space.s2),
                  TwinninText.caption(l10n.dateAlcoholVenueOverride),
                ],
              ],

              const SizedBox(height: Space.s5),
              TwinninText.title(l10n.dateProposeWhen),
              const SizedBox(height: Space.s2),
              // RENDERED IN THIS PERSON'S OWN TIMEZONE, and sent as UTC.
              TwinninText.body(l10n.dateWhen(_when, _when)),
              const SizedBox(height: Space.s2),
              Row(
                children: [
                  Pill(
                    label: '-1',
                    onPressed: () => setState(
                      () => _when = _when.subtract(const Duration(days: 1)),
                    ),
                  ),
                  const SizedBox(width: Space.s2),
                  Pill(
                    label: '+1',
                    onPressed: () => setState(
                      () => _when = _when.add(const Duration(days: 1)),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: Space.s5),
              TwinninText.title(l10n.dateProposeNote),
              const SizedBox(height: Space.s2),
              TextArea(
                controller: _note,
                focusNode: _noteFocus,
                semanticLabel: l10n.dateProposeNote,
              ),

              if (_venueFailure(l10n) case final message?) ...[
                const SizedBox(height: Space.s3),
                TwinninText.caption(message),
              ],
              const SizedBox(height: Space.s6),
              Pill(
                label: l10n.dateProposeSend,
                emphasis: PillEmphasis.filled,
                onPressed:
                    (_venue == null || widget.controller.busy || _unanswered())
                    ? null
                    : () async {
                        await widget.controller.propose(
                          venueId: _venue!.id,
                          source: _venue!.source,
                          areaId: _venue!.areaId,
                          dateType: _type,
                          when: _when,
                          note: _note.text,
                          involvesAlcohol: _involvesAlcohol,
                        );
                        // A VENUE PROBLEM KEEPS THE PERSON HERE, with the reason,
                        // so they can choose another rather than wonder why
                        // nothing was added.
                        if (_venueFailure(l10n) != null) {
                          if (context.mounted) setState(() {});
                          return;
                        }
                        if (context.mounted) widget.onProposed();
                      },
              ),
              const SizedBox(height: Space.s6),
            ],
          ),
        ),
      ),
    );
  }

  VenueChoice? _chosenVenue() => _venue;

  /// What went wrong with the VENUE on the last proposal, said as the rule rather than as
  /// an error code. A venue outside every configured jurisdiction cannot be gated, so it
  /// cannot be chosen — the product fails closed and says so.
  String? _venueFailure(L10n l10n) => switch (widget.controller.failureCode) {
    'venue_jurisdiction_unsupported' => l10n.dateVenueUnsupported,
    'venue_outside_area' => l10n.dateVenueOutsideArea,
    'venue_not_found' => l10n.dateVenueDetailsStale,
    'venue_provider_timeout' => l10n.dateVenueTimeoutBody,
    'venue_provider_unavailable' => l10n.dateVenueFailedBody,
    _ => null,
  };

  String? _chosenVenueDetail(L10n l10n) {
    final v = _chosenVenue();
    if (v == null) return null;
    // A provider result is its address; its hours arrive with the option.
    if (v.source == VenueSource.googlePlaces) return v.address;
    // Hours and area, with the honest absence of hours where there are none.
    return [v.hours ?? l10n.dateHoursUnknown, ?v.area].join(' · ');
  }

  /// Sets the venue chosen in the picker.
  void chooseVenue(VenueChoice venue) => setState(() => _venue = venue);

  /// The send is disabled until a required declaration is answered, so the
  /// refusal never has to happen at all.
  bool _unanswered() =>
      dateTypeNeedsAlcoholDeclaration(_type) && _involvesAlcohol == null;

  /// Whether the chosen venue is one the server already knows serves alcohol.
  /// Used ONLY to explain, never to classify — the server decides, and this
  /// client would be wrong the moment venue data changes under it.
  bool _venueServesAlcohol() => _venue?.servesAlcohol ?? false;

  String _typeLabel(L10n l10n, DateType t) => switch (t) {
    DateType.dinner => l10n.dateTypeDinner,
    DateType.coffee => l10n.dateTypeCoffee,
    DateType.drinks => l10n.dateTypeDrinks,
    DateType.movie => l10n.dateTypeMovie,
    DateType.activity => l10n.dateTypeActivity,
    DateType.outdoors => l10n.dateTypeOutdoors,
    DateType.custom => l10n.dateTypeCustom,
  };
}
