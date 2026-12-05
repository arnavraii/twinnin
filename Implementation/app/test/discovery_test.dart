/// M6 client rules.
///
/// The ones worth automating are the ones a reviewer has to remember: that no
/// distance ever reaches the UI, that a hidden band is indistinguishable from an
/// unknown one, that a match is never a connection, and that a refusal looks
/// like a decline.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twinnin/domain/discovery.dart';
import 'package:twinnin/domain/discovery_fixtures.dart';
import 'package:twinnin/domain/result.dart';
import 'package:twinnin/l10n/app_localizations.dart';
import 'package:twinnin/features/discovery/discover_screen.dart';
import 'package:twinnin/l10n/distance_band.dart';

void main() {
  group('location minimization reaches the client (rule 43)', () {
    test('a candidate carries a band, and has no field for a distance', () {
      final candidate = Candidate.fromJson({
        'id': 'f1000000-0000-4000-8000-000000000001',
        'display_name': 'Rae',
        'age': 29,
        'distance_band': 'distance.under_5km',
        'effective_ceiling': 'flirty',
      });

      expect(candidate.distanceBand, 'distance.under_5km');

      // The server does not send a birth date — only a server-computed age. A
      // birth date is a stronger identifier than the number anyone needs.
      expect(
        () => (candidate as dynamic).birthDate,
        throwsNoSuchMethodError,
        reason:
            'A birth date on the client would be a stronger identifier '
            'than the age it would be used to compute.',
      );
    });

    test('an unknown server payload cannot smuggle a distance in', () {
      // Extra keys are ignored rather than captured into a loose map, so a
      // server that started sending `distance_km` could not reach the UI
      // without someone deliberately adding a field here.
      final candidate = Candidate.fromJson({
        'id': 'x',
        'display_name': 'Rae',
        'age': 29,
        'distance_km': 2.4,
        'latitude': 43.65,
        'effective_ceiling': 'flirty',
      });
      expect(candidate.distanceBand, isNull);
    });
  });

  group('D-M5-10 — hiding distance is indistinguishable from unknown', () {
    testWidgets('both render identically', (tester) async {
      late L10n l10n;
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: L10n.localizationsDelegates,
          supportedLocales: L10n.supportedLocales,
          home: Builder(
            builder: (context) {
              l10n = L10n.of(context);
              return const SizedBox();
            },
          ),
        ),
      );

      // A hidden band and an unknown band both arrive as null, and both resolve
      // to the same copy. If they ever differed, the privacy control would
      // become a visible signal — which is worse than not having it.
      expect(l10n.distanceBand(null), l10n.distanceBand(null));
      expect(l10n.distanceBand(null), isEmpty);

      // An unrecognised key does not leak the raw key into the UI.
      expect(l10n.distanceBand('distance.made_up'), isEmpty);
      expect(l10n.distanceBand('distance.under_5km'), isNotEmpty);
    });
  });

  group('a match is not a connection (CN-03, FDD B3)', () {
    test('every M6 match reports connected = false', () async {
      final client = FixtureDiscoveryClient();
      final feed = await client.feed();
      final candidates = (feed as Ok<List<Candidate>>).value;

      // Noor reciprocates in the fixture.
      final noor = candidates.firstWhere((c) => c.displayName == 'Noor');
      final outcome = await client.decide(
        subjectId: noor.id,
        decision: DiscoveryDecision.like,
      );
      expect((outcome as Ok<DecisionOutcome>).value.matched, isTrue);

      final matches = await client.matches();
      for (final m in (matches as Ok<List<MatchSummary>>).value) {
        expect(
          m.connected,
          isFalse,
          reason: 'Connections are M8. A match grants play, not chat.',
        );
      }
    });

    test('a pass never matches', () async {
      final client = FixtureDiscoveryClient();
      final feed = await client.feed();
      final noor = (feed as Ok<List<Candidate>>).value.firstWhere(
        (c) => c.displayName == 'Noor',
      );

      final outcome = await client.decide(
        subjectId: noor.id,
        decision: DiscoveryDecision.pass,
      );
      expect((outcome as Ok<DecisionOutcome>).value.matched, isFalse);
    });
  });

  group('disclosure parity (TDD E2)', () {
    test('an unknown subject returns the same shape as a decline', () async {
      final client = FixtureDiscoveryClient();

      final unknown = await client.decide(
        subjectId: 'ffffffff-ffff-4fff-8fff-ffffffffffff',
        decision: DiscoveryDecision.like,
      );
      final declined = await client.decide(
        subjectId:
            'f1000000-0000-4000-8000-000000000001', // does not reciprocate
        decision: DiscoveryDecision.like,
      );

      final a = (unknown as Ok<DecisionOutcome>).value;
      final b = (declined as Ok<DecisionOutcome>).value;

      expect(a.matched, b.matched);
      expect(a.matchId, b.matchId);
      expect(a.effectiveCeiling, b.effectiveCeiling);
    });
  });

  group('the pair ceiling is never computed on the client (rule 11)', () {
    test('an unrecognised ceiling fails closed to Icebreaker', () {
      // Every new pairing starts at Icebreaker (rule 15), so an unknown value
      // must not resolve to something permissive.
      expect(IntensityLevel.parse('something_new'), IntensityLevel.icebreaker);
      expect(IntensityLevel.parse(null), IntensityLevel.icebreaker);
      expect(IntensityLevel.parse('chemistry'), IntensityLevel.chemistry);
    });
  });

  group('the age floor is refused, not clamped', () {
    test('a sub-18 preference fails', () async {
      final client = FixtureDiscoveryClient();
      final result = await client.updatePreferences(
        const DiscoveryPreferences(ageMin: 16),
      );
      expect(result, isA<Failure<DiscoveryPreferences>>());
      expect(
        (result as Failure<DiscoveryPreferences>).failure.code,
        'age_min_below_floor',
        reason: 'Silently clamping would tell the client it had succeeded.',
      );
    });
  });

  group('a widened candidate is labelled (CR-040)', () {
    Candidate candidateOf({required bool beyond, String? band}) =>
        Candidate.fromJson({
          'id': 'f1000000-0000-4000-8000-000000000009',
          'display_name': 'Wren',
          'age': 31,
          'distance_band': band,
          'effective_ceiling': 'flirty',
          'beyond_preference': beyond,
        });

    test("the flag is the SERVER's, never inferred from the band", () {
      // A band of "over 50 km" does not make somebody beyond the viewer's
      // preference, and a hidden band does not make them near. Only the server
      // knows what the viewer asked for.
      expect(
        candidateOf(beyond: false, band: 'distance.over_50km').beyondPreference,
        isFalse,
      );
      expect(candidateOf(beyond: true, band: null).beyondPreference, isTrue);
    });

    test('it defaults to false when the server does not say', () {
      // An older response, or a field the server omits, must not read as
      // "further away than you asked" — the honest default is the quiet one.
      final c = Candidate.fromJson({
        'id': 'f1000000-0000-4000-8000-000000000010',
        'display_name': 'Quin',
        'age': 28,
        'effective_ceiling': 'flirty',
      });
      expect(c.beyondPreference, isFalse);
    });

    testWidgets('the caption shows even when the band is hidden', (t) async {
      // THE CASE THAT MATTERS. Somebody who hides their distance has no band,
      // so without this caption a candidate the server reached across the
      // country would render exactly like one next door.
      await _pumpCard(t, candidateOf(beyond: true, band: null));
      expect(find.text('Further than your usual distance'), findsOneWidget);
    });

    testWidgets('and is absent for somebody inside the stated distance', (
      t,
    ) async {
      await _pumpCard(
        t,
        candidateOf(beyond: false, band: 'distance.under_5km'),
      );
      expect(find.text('Further than your usual distance'), findsNothing);
    });
  });
}

/// One candidate card, at a phone size, in English.
Future<void> _pumpCard(WidgetTester tester, Candidate candidate) async {
  tester.view.physicalSize = const Size(420, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MediaQuery(
      data: const MediaQueryData(size: Size(420, 900)),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Localizations(
          locale: const Locale('en'),
          delegates: L10n.localizationsDelegates,
          child: DiscoverScreen(candidate: candidate, onDecide: (_) {}),
        ),
      ),
    ),
  );
  await tester.pump();
}
