/// picker_state_test.dart — M9-B.1. What the venue picker shows the person, in Google mode.
///
///   1. THE CHOICES ARE UNMISTAKABLE: the chosen area and kind of place carry a check glyph,
///      and the row's `selected` semantics say so to a screen reader.
///   2. THERE IS NO "ANYWHERE" in Google mode — a search needs an area name, and the product
///      will not fill one in from where the person is.
///   3. GOOGLE'S RESULTS ARE INTRODUCED AS GOOGLE'S: "Places", then "Google Maps", then the
///      results — attribution before the first result, at every text size.
///   4. WHAT IS SENT: a proposal of a Google venue carries the place ID and the AREA, never a
///      jurisdiction; and provider display does not outlive the surface that fetched it.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twinnin/app/dates_controller.dart';
import 'package:twinnin/design/theme.dart';
import 'package:twinnin/domain/api_transport.dart';
import 'package:twinnin/domain/dates.dart';
import 'package:twinnin/domain/dates_http.dart';
import 'package:twinnin/domain/result.dart';
import 'package:twinnin/features/dates/venue_picker.dart';
import 'package:twinnin/l10n/app_localizations.dart';

void main() {
  group('M9-B.1 — the picker in Google mode', () {
    testWidgets('the chosen area and kind of place are marked', (tester) async {
      await _pump(tester, _picker(area: 'a1', category: 'bar'));
      // EXACTLY TWO MARKS: one area, one kind of place.
      expect(find.byIcon(Icons.check), findsNWidgets(2));
      final marked = tester
          .widgetList<Icon>(find.byIcon(Icons.check))
          .map((i) => i.icon)
          .toList();
      expect(marked, everyElement(Icons.check));

      // THE MARKS ARE ON THE RIGHT ROWS.
      expect(
        find.descendant(
          of: find.ancestor(
            of: find.text('Toronto — Downtown'),
            matching: find.byType(Row),
          ),
          matching: find.byIcon(Icons.check),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.ancestor(of: find.text('Bars'), matching: find.byType(Row)),
          matching: find.byIcon(Icons.check),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.ancestor(of: find.text('Cafés'), matching: find.byType(Row)),
          matching: find.byIcon(Icons.check),
        ),
        findsNothing,
      );
    });

    testWidgets('selection is announced, not only drawn', (tester) async {
      final handle = tester.ensureSemantics();
      await _pump(tester, _picker(area: 'a1', category: 'bar'));
      expect(
        tester.getSemantics(find.text('Bars')),
        containsSemantics(isSelected: true, isButton: true, label: 'Bars'),
      );
      expect(
        tester.getSemantics(find.text('Cafés')),
        containsSemantics(isSelected: false, label: 'Cafés'),
      );
      handle.dispose();
    });

    testWidgets('there is no "Anywhere" in Google mode', (tester) async {
      await _pump(tester, _picker());
      expect(find.text('Anywhere'), findsNothing);
      expect(find.text('Choose an area and a kind of place'), findsOneWidget);
    });

    testWidgets('fixture mode keeps "Anywhere" and draws no marks', (
      tester,
    ) async {
      final controller = DatesController(client: _NoCalls())
        ..debugSeedVenues(const [], _areas);
      await _pump(tester, _pickerWith(controller));
      expect(find.text('Anywhere'), findsOneWidget);
      expect(find.byIcon(Icons.check), findsNothing);
    });

    for (final scale in [1.0, 1.8]) {
      testWidgets('attribution comes BEFORE the first result at ${scale}x', (
        tester,
      ) async {
        await _pump(
          tester,
          _picker(area: 'a1', category: 'bar', results: true),
          scale: scale,
        );
        await tester.scrollUntilVisible(find.text('Bar Raval'), 200);
        final heading = tester.getTopLeft(find.text('Places')).dy;
        final mark = tester.getTopLeft(find.text('Google Maps')).dy;
        final first = tester.getTopLeft(find.text('Bar Raval')).dy;
        expect(heading, lessThan(mark));
        expect(
          mark,
          lessThan(first),
          reason: 'Google is named before its content',
        );
        // STILL ONE LINE, still inside Google's 12–16sp bounds.
        final text = tester.widget<Text>(find.text('Google Maps'));
        final size = text.textScaler!.scale(text.style!.fontSize!);
        expect(size, inInclusiveRange(12, 16));
      });
    }
  });

  group('M9-B.1 — what is sent and what is kept', () {
    test(
      'a Google proposal sends the place ID and the AREA, never a jurisdiction',
      () async {
        final wire = _Wire();
        await HttpDatesClient(wire).propose(
          planId: 'p1',
          venueId: 'ChIJ_place',
          dateType: DateType.coffee,
          when: DateTime.utc(2026, 12, 1, 15),
          source: VenueSource.googlePlaces,
          areaId: 'area-1',
        );
        final body = wire.bodies.single;
        expect(body['place_id'], 'ChIJ_place');
        expect(body['area_id'], 'area-1');
        for (final key in body.keys) {
          expect(
            RegExp(
              r'(jurisdiction|currency|country|region|lat|lng|types|serves)',
            ).hasMatch(key),
            isFalse,
            reason: '$key is decided by the server, never sent',
          );
        }
      },
    );

    test('a search result carries the area it was found in', () async {
      final wire = _Wire(
        reply: {
          'venues': [
            {
              'id': 'ChIJ_x',
              'source': 'google_places',
              'name': 'X',
              'area_id': 'area-1',
            },
          ],
        },
      );
      final r = await HttpDatesClient(
        wire,
      ).venues(areaId: 'area-1', category: 'bar');
      expect((r as Ok<List<VenueChoice>>).value.single.areaId, 'area-1');
    });

    test(
      'provider display — photo URL included — does not outlive the surface',
      () async {
        final controller = DatesController(client: _DetailsOnly())
          ..debugSeedDetails(
            'o1',
            const VenueDetailsResult(
              VenueDetailsStatus.ok,
              VenueDetails(
                name: 'Monkey Bar',
                address: null,
                weekdayHours: null,
                priceBand: null,
                currency: 'USD',
                websiteUrl: null,
                googleMapsUri: null,
                photo: VenuePhoto(
                  uri: 'https://lh3.googleusercontent.com/p/short-lived',
                  authors: [PhotoAuthor(name: 'Monkey Bar', uri: null)],
                  googleMapsUri: 'https://www.google.com/maps/photo',
                ),
              ),
            ),
          );
        expect(controller.detailsFor('o1').details?.photo, isNotNull);
        // RE-ENTERING THE PLAN fetches afresh; nothing held over from the last visit.
        await controller.load('conv-1');
        expect(controller.detailsFor('o1').status, VenueDetailsStatus.none);
      },
    );
  });
}

const _areas = [
  SearchArea(id: 'a1', name: 'Toronto — Downtown', jurisdiction: 'CA-ON'),
  SearchArea(id: 'a2', name: 'New York — Manhattan', jurisdiction: 'US-NY'),
];

const _categories = [
  'restaurant',
  'cafe',
  'bar',
  'cinema',
  'activity',
  'outdoors',
];

Widget _picker({String? area, String? category, bool results = false}) =>
    _pickerWith(
      DatesController(client: _NoCalls())..debugSeedVenues(
        results
            ? const [
                VenueChoice(
                  id: 'ChIJ_raval',
                  source: VenueSource.googlePlaces,
                  areaId: 'a1',
                  name: 'Bar Raval',
                  address: '505 College St, Toronto, ON',
                  hours: null,
                  currency: 'CAD',
                  jurisdiction: 'CA-ON',
                  servesAlcohol: true,
                  category: 'bar',
                  area: null,
                  priceBand: null,
                  websiteUrl: null,
                  bookingUrl: null,
                  photoRef: null,
                ),
              ]
            : const [],
        _areas,
        requiresArea: true,
        categories: _categories,
        areaId: area,
        category: category,
      ),
    );

Widget _pickerWith(DatesController controller) => VenuePicker(
  controller: controller,
  dateType: DateType.custom,
  onChosen: (_) {},
  onBack: () {},
);

Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  double scale = 1.0,
}) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: TwinninTheme.of(Brightness.light),
      locale: const Locale('en', 'CA'),
      localizationsDelegates: L10n.localizationsDelegates,
      supportedLocales: L10n.supportedLocales,
      builder: (context, c) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(scale)),
        child: c!,
      ),
      home: child,
    ),
  );
  await tester.pumpAndSettle();
}

class _Wire implements ApiTransport {
  _Wire({this.reply = const {'option_id': 'o1'}});

  final Map<String, dynamic> reply;
  final bodies = <Map<String, dynamic>>[];

  @override
  Future<Result<Map<String, dynamic>>> callFunction(
    String name, {
    Map<String, dynamic>? body,
    bool authenticated = true,
  }) async {
    bodies.add(body ?? const {});
    return Result.ok(reply);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _NoCalls implements DatesClient {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _DetailsOnly implements DatesClient {
  @override
  Future<Result<DatePlan?>> current({required String conversationId}) async =>
      const Result.ok(null);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
