/// date_flow_test.dart — M9-B. The date surfaces, driven in SEQUENCE.
///
/// Every other date test renders one surface at a time, which is how two defects reached a
/// device: choosing a venue on the picker was silently dropped because the picker replaced
/// the proposal it was meant to hand the venue back to, and the production flow was built
/// with no link launcher at all. Each surface was correct alone; the flow between them was
/// not. These tests walk the flow.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twinnin/app/dates_controller.dart';
import 'package:twinnin/design/theme.dart';
import 'package:twinnin/domain/dates.dart';
import 'package:twinnin/domain/external_link.dart';
import 'package:twinnin/domain/result.dart';
import 'package:twinnin/features/dates/date_plan_flow.dart';
import 'package:twinnin/l10n/app_localizations.dart';

void main() {
  testWidgets('a venue chosen on the picker arrives back on the proposal', (
    tester,
  ) async {
    final controller = DatesController(client: _Fake())
      ..debugSeed(
        const DatePlan(
          id: 'p1',
          state: DatePlanState.open,
          selectedOptionId: null,
          options: [],
        ),
      )
      ..debugSeedVenues(_venues, const [
        SearchArea(id: 'a1', name: 'Montréal — Plateau', jurisdiction: 'CA-QC'),
      ]);
    await _pump(tester, DatePlanFlow(controller: controller, onBack: () {}));

    await tester.tap(find.text('Suggest somewhere'));
    await tester.pumpAndSettle();
    // THE PROPOSAL, before a venue is chosen.
    await tester.tap(find.text('Where to?').first);
    await tester.pumpAndSettle();
    // THE PICKER, on top of it.
    await tester.tap(find.text('Café Olimpico'));
    await tester.pumpAndSettle();

    // BACK ON THE PROPOSAL, WITH THE VENUE. Before the fix the proposal was rebuilt from
    // nothing and this read "Where to?" again.
    expect(find.text('Café Olimpico'), findsOneWidget);
    expect(
      find.text('124 R. Saint Viateur Ouest, Montréal, QC'),
      findsOneWidget,
    );
  });

  testWidgets('a link that cannot open says so on the options surface', (
    tester,
  ) async {
    final controller = DatesController(client: _Fake())
      ..debugSeed(_planWithPhoto)
      ..debugSeedDetails(
        'o1',
        VenueDetailsResult(VenueDetailsStatus.ok, _details),
      );
    await _pump(
      tester,
      DatePlanFlow(
        controller: controller,
        onBack: () {},
        launcher: _Refusing(),
      ),
    );
    await tester.tap(find.text('View this photo on Google Maps'));
    await tester.pumpAndSettle();
    // NEVER SILENT. A tap that did nothing must say that it did nothing.
    expect(find.text('That link could not be opened'), findsOneWidget);
  });
}

Future<void> _pump(WidgetTester tester, Widget child) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: TwinninTheme.of(Brightness.light),
      locale: const Locale('en', 'CA'),
      localizationsDelegates: L10n.localizationsDelegates,
      supportedLocales: L10n.supportedLocales,
      home: child,
    ),
  );
  await tester.pumpAndSettle();
}

const _venues = [
  VenueChoice(
    id: 'ChIJ_olimpico',
    source: VenueSource.googlePlaces,
    name: 'Café Olimpico',
    address: '124 R. Saint Viateur Ouest, Montréal, QC',
    hours: null,
    currency: 'CAD',
    jurisdiction: 'CA-QC',
    servesAlcohol: false,
    category: 'cafe',
    area: null,
    priceBand: null,
    websiteUrl: null,
    bookingUrl: null,
    photoRef: null,
  ),
];

final _planWithPhoto = DatePlan(
  id: 'p1',
  state: DatePlanState.open,
  selectedOptionId: null,
  options: [
    DateOption(
      id: 'o1',
      venue: const DateVenue(
        name: '',
        address: null,
        hours: null,
        currency: 'CAD',
        jurisdiction: 'CA-QC',
        source: VenueSource.googlePlaces,
      ),
      dateType: DateType.coffee,
      when: DateTime(2026, 12, 5, 11),
      note: null,
      proposedByMe: true,
      eligible: true,
      alcoholInvolved: false,
      alcoholSource: AlcoholSource.none,
      gateReason: GateReason.ok,
      minimumAge: null,
      requiresCrossBorder: false,
      iAcknowledged: false,
      theyAcknowledged: false,
      myVote: true,
      theirVote: true,
    ),
  ],
);

const _details = VenueDetails(
  name: 'Café Olimpico',
  address: '124 R. Saint Viateur Ouest, Montréal, QC',
  weekdayHours: null,
  priceBand: 1,
  currency: 'CAD',
  websiteUrl: null,
  googleMapsUri: null,
  photo: VenuePhoto(
    // A URL a test cannot fetch: the band collapses to its no-photo state,
    // and the source link — the control under test — is still there.
    uri: 'https://lh3.googleusercontent.com/p/unreachable-in-a-test',
    authors: [PhotoAuthor(name: 'A. Photographer', uri: null)],
    googleMapsUri: 'https://www.google.com/maps/photo',
  ),
);

class _Refusing implements LinkLauncher {
  @override
  Future<bool> open(ExternalLink link) async => false;
}

class _Fake implements DatesClient {
  @override
  Future<Result<VenueDetailsResult>> venueDetails({
    required String optionId,
    bool includePhoto = false,
  }) async => const Result.ok(VenueDetailsResult(VenueDetailsStatus.none));

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
