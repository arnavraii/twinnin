/// provider_venues_test.dart — M9-B. A real venue provider, from the client side.
///
/// FOUR PROPERTIES THESE DEFEND:
///
///   1. NOTHING ABOUT WHERE THE PERSON IS LEAVES THE DEVICE. A search carries an area id and
///      a category; a selection carries a place ID and nothing the server will decide with.
///   2. NOTHING IS SEARCHED UNTIL THE PERSON HAS SAID WHERE AND WHAT. With a real provider
///      there is no "anywhere" to fill in.
///   3. DISPLAY IS FETCHED AT RENDER TIME, ONCE, and only for provider venues — and only the
///      emphasised option asks for a photograph.
///   4. GOOGLE'S CONTENT CARRIES GOOGLE'S NAME, untranslated and inside the policy's size
///      bounds at every text scale, and a photograph carries its photographer.
library;

import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twinnin/app/dates_controller.dart';
import 'package:twinnin/design/surface.dart';
import 'package:twinnin/domain/api_transport.dart';
import 'package:twinnin/domain/dates.dart';
import 'package:twinnin/domain/dates_http.dart';
import 'package:twinnin/domain/result.dart';
import 'package:twinnin/features/dates/venue_display.dart';
import 'package:twinnin/l10n/app_localizations.dart';

void main() {
  group('M9-B — what leaves the device', () {
    test(
      'a provider selection sends the place ID and nothing else about the venue',
      () async {
        final wire = _Wire();
        await HttpDatesClient(wire).propose(
          planId: 'p1',
          venueId: 'ChIJ_place',
          dateType: DateType.dinner,
          when: DateTime.utc(2026, 12, 1, 19),
          source: VenueSource.googlePlaces,
        );
        final body = wire.bodies.single;
        expect(body['place_id'], 'ChIJ_place');
        expect(body.containsKey('venue_id'), isFalse);
        // WHERE IT IS AND WHAT IT IS are the server's to read from the provider. A client
        // that could say "this bar is in Alberta" could choose its own drinking age.
        for (final forbidden in [
          'jurisdiction',
          'currency',
          'serves_alcohol',
          'primary_type',
        ]) {
          expect(body.containsKey(forbidden), isFalse, reason: forbidden);
        }
      },
    );

    test('a fixture selection still sends the venue id', () async {
      final wire = _Wire();
      await HttpDatesClient(wire).propose(
        planId: 'p1',
        venueId: 'uuid-1',
        dateType: DateType.coffee,
        when: DateTime.utc(2026, 12, 1, 9),
      );
      expect(wire.bodies.single['venue_id'], 'uuid-1');
      expect(wire.bodies.single.containsKey('place_id'), isFalse);
    });

    test(
      'a search carries an area and a category — never a location',
      () async {
        final wire = _Wire();
        await HttpDatesClient(wire).venues(areaId: 'a1', category: 'bar');
        final body = wire.bodies.single;
        expect(body.keys.toSet(), {'area_id', 'category'});
        for (final key in body.keys) {
          expect(
            RegExp(
              r'(lat|lon|lng|geo|coord|location|radius|near)',
            ).hasMatch(key),
            isFalse,
            reason: key,
          );
        }
      },
    );

    test('details are asked for by OPTION, never by place ID', () async {
      final wire = _Wire();
      await HttpDatesClient(
        wire,
      ).venueDetails(optionId: 'o1', includePhoto: true);
      expect(wire.names.single, 'dates-venue-details');
      expect(wire.bodies.single, {'option_id': 'o1', 'include_photo': true});
    });

    test(
      'a provider timeout is a retryable state, not a failed plan',
      () async {
        final wire = _Wire(failWith: 'venue_provider_timeout');
        final r = await HttpDatesClient(wire).venueDetails(optionId: 'o1');
        expect(
          (r as Ok<VenueDetailsResult>).value.status,
          VenueDetailsStatus.timeout,
        );
      },
    );
  });

  group('M9-B — no search until the person says where and what', () {
    test(
      'with a real provider, choosing an area alone searches nothing',
      () async {
        final client = _Fake(requiresArea: true);
        final controller = DatesController(client: client);
        await controller.load('conv-1');

        expect(controller.requiresArea, isTrue);
        expect(client.searches, isEmpty, reason: 'nothing chosen yet');

        await controller.searchVenues(areaId: 'a1');
        expect(
          client.searches,
          isEmpty,
          reason: 'an area without a kind of place',
        );

        await controller.chooseCategory('cafe');
        expect(client.searches.single, ('a1', 'cafe'));
      },
    );

    test('fixtures keep their "anywhere" default', () async {
      final client = _Fake(requiresArea: false);
      final controller = DatesController(client: client);
      await controller.load('conv-1');
      expect(client.searches, isNotEmpty);
    });
  });

  group('M9-B — display at render time', () {
    test('a fixture option never asks the provider for anything', () async {
      final client = _Fake();
      final controller = DatesController(client: client);
      await controller.loadDetails(_option(VenueSource.devFixture));
      expect(client.detailCalls, isEmpty);
    });

    test(
      'a provider option is fetched once, however often it renders',
      () async {
        final client = _Fake();
        final controller = DatesController(client: client);
        final option = _option(VenueSource.googlePlaces);
        await controller.loadDetails(option);
        await controller.loadDetails(option);
        expect(client.detailCalls, [('o1', false)]);
        expect(controller.detailsFor('o1').status, VenueDetailsStatus.ok);
      },
    );

    test(
      'the photograph is asked for once, when the option becomes the emphasised one',
      () async {
        final client = _Fake();
        final controller = DatesController(client: client);
        final option = _option(VenueSource.googlePlaces);
        await controller.loadDetails(option);
        await controller.loadDetails(option, includePhoto: true);
        await controller.loadDetails(option, includePhoto: true);
        expect(client.detailCalls, [('o1', false), ('o1', true)]);
      },
    );

    test(
      'a stale venue is not asked again; a timeout is, on request',
      () async {
        final client = _Fake(detailStatus: VenueDetailsStatus.stale);
        final controller = DatesController(client: client);
        final option = _option(VenueSource.googlePlaces);
        await controller.loadDetails(option);
        await controller.loadDetails(option);
        expect(client.detailCalls.length, 1);

        final timing = _Fake(detailStatus: VenueDetailsStatus.timeout);
        final c2 = DatesController(client: timing);
        await c2.loadDetails(option);
        await c2.loadDetails(option, force: true);
        expect(timing.detailCalls.length, 2);
      },
    );
  });

  group('M9-B — what an option reads', () {
    late L10n l10n;
    setUpAll(() async => l10n = await L10n.delegate.load(const Locale('en')));

    test('provider details read the weekday of the date, in the venue'
        's own words', () {
      final lines = VenueLines.of(
        l10n,
        _option(VenueSource.googlePlaces), // a Tuesday
        VenueDetailsResult(VenueDetailsStatus.ok, _details()),
      );
      expect(lines.name, 'Bar Raval');
      expect(lines.hours, 'Tuesday: 4:00 PM – 2:00 AM');
      // THE BAND WITH ITS CURRENCY, which is ours and never converted.
      expect(lines.price, r'$$ in CAD');
      expect(lines.fromProvider, isTrue);
    });

    test('a venue that publishes no hours says so', () {
      final lines = VenueLines.of(
        l10n,
        _option(VenueSource.googlePlaces),
        VenueDetailsResult(VenueDetailsStatus.ok, _details(hours: null)),
      );
      expect(lines.hours, l10n.dateHoursUnknown);
    });

    test(
      'stale, unavailable and loading are each said in words, never blank',
      () {
        final option = _option(VenueSource.googlePlaces);
        final stale = VenueLines.of(
          l10n,
          option,
          const VenueDetailsResult(VenueDetailsStatus.stale),
        );
        expect(stale.name, l10n.dateVenueDetailsStale);
        expect(
          stale.fromProvider,
          isFalse,
          reason: 'nothing of Google\'s is shown',
        );

        final failed = VenueLines.of(
          l10n,
          option,
          const VenueDetailsResult(VenueDetailsStatus.timeout),
        );
        expect(failed.name, l10n.dateVenueDetailsUnavailable);
        expect(failed.retryable, isTrue);

        final loading = VenueLines.of(
          l10n,
          option,
          const VenueDetailsResult(VenueDetailsStatus.loading),
        );
        expect(loading.name, l10n.dateVenueDetailsLoading);
      },
    );
  });

  group('M9-B — attribution', () {
    testWidgets('"Google Maps" is never translated', (tester) async {
      await tester.pumpWidget(
        _host(const GoogleMapsAttribution(), locale: const Locale('fr', 'CA')),
      );
      expect(find.text('Google Maps'), findsOneWidget);
    });

    testWidgets('it stays between 12 and 16sp at 180% text', (tester) async {
      await tester.pumpWidget(_host(const GoogleMapsAttribution(), scale: 1.8));
      final text = tester.widget<Text>(find.text('Google Maps'));
      final effective = text.textScaler!.scale(text.style!.fontSize!);
      expect(effective, lessThanOrEqualTo(16));
      expect(effective, greaterThanOrEqualTo(12));
      expect(text.maxLines, 1, reason: 'the policy forbids wrapping it');
    });

    testWidgets(
      'a photograph carries its photographer and a route to the source',
      (tester) async {
        final opened = <String>[];
        await tester.pumpWidget(
          _host(
            VenueMediaBand(
              photo: const VenuePhoto(
                uri: 'https://lh3.googleusercontent.com/p/x',
                authors: [
                  PhotoAuthor(
                    name: 'A. Photographer',
                    uri: 'https://maps.google.com/maps/contrib/1',
                  ),
                ],
                googleMapsUri: 'https://www.google.com/maps/photo',
              ),
              image: MemoryImage(_png),
              onOpenLink: opened.add,
            ),
          ),
        );
        expect(find.text('Photo: A. Photographer'), findsOneWidget);
        await tester.tap(find.text('Photo: A. Photographer'));
        await tester.tap(find.text('View this photo on Google Maps'));
        expect(opened, [
          'https://maps.google.com/maps/contrib/1',
          'https://www.google.com/maps/photo',
        ]);
      },
    );
  });
}

// ------------------------------------------------------------------ fixtures
final _png = Uint8List.fromList(const [
  0x89,
  0x50,
  0x4E,
  0x47,
  0x0D,
  0x0A,
  0x1A,
  0x0A,
  0x00,
  0x00,
  0x00,
  0x0D,
  0x49,
  0x48,
  0x44,
  0x52,
  0x00,
  0x00,
  0x00,
  0x01,
  0x00,
  0x00,
  0x00,
  0x01,
  0x08,
  0x06,
  0x00,
  0x00,
  0x00,
  0x1F,
  0x15,
  0xC4,
  0x89,
  0x00,
  0x00,
  0x00,
  0x0D,
  0x49,
  0x44,
  0x41,
  0x54,
  0x78,
  0x9C,
  0x63,
  0xF8,
  0xCF,
  0xC0,
  0xF0,
  0x1F,
  0x00,
  0x05,
  0x00,
  0x01,
  0xFF,
  0x89,
  0x99,
  0x3D,
  0x1D,
  0x00,
  0x00,
  0x00,
  0x00,
  0x49,
  0x45,
  0x4E,
  0x44,
  0xAE,
  0x42,
  0x60,
  0x82,
]);

Widget _host(
  Widget child, {
  Locale locale = const Locale('en'),
  double scale = 1.0,
}) => Localizations(
  locale: locale,
  delegates: const [
    L10n.delegate,
    GlobalWidgetsLocalizations.delegate,
    GlobalMaterialLocalizations.delegate,
  ],
  child: MediaQuery(
    data: MediaQueryData(textScaler: TextScaler.linear(scale)),
    child: Directionality(
      textDirection: TextDirection.ltr,
      // Every surface declares its class; the text components refuse to
      // render without one. Workshop, as the date surfaces are.
      child: SurfaceScope(
        surface: Surface.resolve(
          surfaceClass: SurfaceClass.workshop,
          systemBrightness: Brightness.light,
        ),
        child: Center(child: SizedBox(width: 360, child: child)),
      ),
    ),
  ),
);

DateOption _option(VenueSource source) => DateOption(
  id: 'o1',
  venue: DateVenue(
    name: '',
    address: null,
    hours: null,
    currency: 'CAD',
    jurisdiction: 'CA-ON',
    source: source,
  ),
  dateType: DateType.dinner,
  when: DateTime(2026, 12, 1, 19), // a Tuesday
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
  myVote: false,
  theirVote: false,
);

VenueDetails _details({List<String>? hours = _week}) => VenueDetails(
  name: 'Bar Raval',
  address: '505 College St, Toronto, ON',
  weekdayHours: hours,
  priceBand: 2,
  currency: 'CAD',
  websiteUrl: 'https://barraval.com',
  googleMapsUri: 'https://maps.google.com/?cid=1',
  photo: null,
);

const _week = [
  'Monday: Closed',
  'Tuesday: 4:00 PM – 2:00 AM',
  'Wednesday: 4:00 PM – 2:00 AM',
  'Thursday: 4:00 PM – 2:00 AM',
  'Friday: 4:00 PM – 2:00 AM',
  'Saturday: 11:00 AM – 2:00 AM',
  'Sunday: 11:00 AM – 2:00 AM',
];

class _Wire implements ApiTransport {
  _Wire({this.failWith});

  final String? failWith;
  final names = <String>[];
  final bodies = <Map<String, dynamic>>[];

  @override
  Future<Result<Map<String, dynamic>>> callFunction(
    String name, {
    Map<String, dynamic>? body,
    bool authenticated = true,
  }) async {
    names.add(name);
    bodies.add(body ?? const {});
    if (failWith != null) {
      return Result.failure(
        DomainFailure(kind: FailureKind.unavailable, code: failWith!),
      );
    }
    return const Result.ok({'option_id': 'o1', 'venues': [], 'areas': []});
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Fake implements DatesClient {
  _Fake({this.requiresArea = false, this.detailStatus = VenueDetailsStatus.ok});

  final bool requiresArea;
  final VenueDetailsStatus detailStatus;
  final searches = <(String?, String?)>[];
  final detailCalls = <(String, bool)>[];

  static const _held = DatePlan(
    id: 'p1',
    state: DatePlanState.open,
    selectedOptionId: null,
    options: [],
  );

  // A PLAN EXISTS, because venues are only searched for a plan somebody is
  // adding to.
  @override
  Future<Result<DatePlan?>> current({required String conversationId}) async =>
      const Result.ok(_held);

  @override
  Future<Result<DatePlan>> view({required String planId}) async =>
      const Result.ok(_held);

  @override
  Future<Result<VenueAreas>> areas() async => Result.ok(
    VenueAreas(
      areas: const [
        SearchArea(id: 'a1', name: 'Toronto — Downtown', jurisdiction: 'CA-ON'),
      ],
      requiresArea: requiresArea,
      categories: requiresArea ? const ['restaurant', 'cafe', 'bar'] : const [],
    ),
  );

  @override
  Future<Result<List<VenueChoice>>> venues({
    String? areaId,
    DateType? dateType,
    String? category,
  }) async {
    searches.add((areaId, category));
    return const Result.ok([]);
  }

  @override
  Future<Result<VenueDetailsResult>> venueDetails({
    required String optionId,
    bool includePhoto = false,
  }) async {
    detailCalls.add((optionId, includePhoto));
    return Result.ok(
      detailStatus == VenueDetailsStatus.ok
          ? VenueDetailsResult(VenueDetailsStatus.ok, _details())
          : VenueDetailsResult(detailStatus),
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
