/// discover_story_test.dart — the Discover profile story (owner, 2026-12-04).
///
///   * the name, age and band sit UNDER the hero photo, never over it;
///   * interests are compact tags; one the viewer shares says so to assistive technology — a fact, never a score;
///   * REAL FIELDS ONLY: no verification badge, no percentage, no compatibility or activity indicator;
///   * every like control is the existing profile-level Like; the game passage is the existing Invite to play;
///     nothing opens a chat;
///   * Filters opens the existing preferences; the controller prefetches the NEXT person's photos and hands them over
///     without fetching again;
///   * English and French lay out at 320 dp and 200 % text without overflow.
library;

import 'package:flutter/material.dart' show MaterialApp;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twinnin/app/discovery_controller.dart';
import 'package:twinnin/domain/discovery.dart';
import 'package:twinnin/domain/profile.dart';
import 'package:twinnin/domain/result.dart';
import 'package:twinnin/features/discovery/discover_screen.dart';
import 'package:twinnin/l10n/app_localizations.dart';
import 'package:twinnin/observability/analytics.dart';

const _rae = Candidate(
  id: 'c1',
  displayName: 'Rae',
  age: 29,
  bio: 'Maps the city by its coffee.',
  distanceBand: 'distance.under_5km',
  effectiveCeiling: IntensityLevel.icebreaker,
  interests: [
    CandidateInterest(code: 'hiking', label: 'Hiking', shared: true),
    CandidateInterest(code: 'cooking', label: 'Cooking'),
  ],
);

Future<void> _pump(
  WidgetTester t,
  Widget child, {
  double width = 412,
  Locale locale = const Locale('en'),
}) async {
  t.view.physicalSize = Size(width, 915);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(
      locale: locale,
      localizationsDelegates: L10n.localizationsDelegates,
      supportedLocales: L10n.supportedLocales,
      home: child,
    ),
  );
  await t.pumpAndSettle();
  // Rule 58, CR-076 (Chemistry Theatre, owner 2026-12-05): Discover now opens on a person's COVER; "Open Story"
  // shows the story these tests read. The story itself is unchanged, so every assertion below stands as written.
  final open = find.byKey(const ValueKey('discover-open-story'));
  if (open.evaluate().isNotEmpty) {
    await t.tap(open.first);
    await t.pumpAndSettle();
  }
}

void main() {
  testWidgets('the identity sits UNDER the hero photo, never over it', (
    t,
  ) async {
    await _pump(
      t,
      DiscoverScreen(
        candidate: _rae,
        photos: const ['https://example.invalid/1'],
        onDecide: (_) {},
      ),
    );
    final hero = t.getRect(find.bySemanticsLabel('Photo 1 of 1'));
    final name = t.getRect(find.textContaining('Rae, 29'));
    expect(name.top, greaterThanOrEqualTo(hero.bottom));
    expect(find.text('Nearby'), findsOneWidget);
  });

  testWidgets(
    'interests are tags; a shared one is announced as in common; no score, badge or activity',
    (t) async {
      await _pump(t, DiscoverScreen(candidate: _rae, onDecide: (_) {}));
      expect(find.text('Hiking'), findsOneWidget);
      expect(find.text('Cooking'), findsOneWidget);
      expect(find.bySemanticsLabel('Hiking, in common'), findsOneWidget);
      for (final word in [
        'verified',
        'Verified',
        '%',
        'match score',
        'Active',
        'online',
        'Online',
      ]) {
        expect(find.textContaining(word), findsNothing, reason: word);
      }
    },
  );

  testWidgets(
    'every like is the profile-level Like; the game passage is Invite to play; Pass passes; no chat',
    (t) async {
      final chose = <DiscoveryDecision>[];
      await _pump(
        t,
        DiscoverScreen(
          candidate: _rae,
          photos: const [
            'https://example.invalid/1',
            'https://example.invalid/2',
          ],
          onDecide: chose.add,
        ),
      );
      // The story is a LAZY list: the passage is built only once it scrolls near.
      await t.scrollUntilVisible(
        find.text('Spark and invite to play'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await t.ensureVisible(find.text('Spark and invite to play'));
      await t.pumpAndSettle();
      await t.tap(find.text('Spark and invite to play'));
      // Rule 58 (2026-12-04): Chemistry Stories renamed the controls — the invitation is "Spark and invite to play"
      // and every like is a SPARK; both are still the existing decisions this test asserts.
      final likes = find.bySemanticsLabel('Send Rae a Spark');
      await t.ensureVisible(likes.first);
      await t.pumpAndSettle();
      await t.tap(likes.first);
      // Rule 58, CR-076: a Spark is confirmed on the "Send a Spark?" sheet; only "Send Spark" sends the same Like.
      await t.pumpAndSettle();
      await t.tap(find.text('Send Spark'));
      await t.pumpAndSettle();
      // Rule 58, CR-078 (owner, 2026-12-09): the Pass control's accessible label is now "Pass on this profile" —
      // the same control and the same pass decision.
      await t.tap(find.bySemanticsLabel('Pass on this profile'));
      expect(chose, [
        DiscoveryDecision.inviteToPlay,
        DiscoveryDecision.like,
        DiscoveryDecision.pass,
      ]);
      // NO CHAT ACTION: no control on this screen opens a conversation. (The game passage EXPLAINS when chat opens —
      // that sentence is copy, not a control — so the check is on buttons, not on words.)
      final buttons = find.byWidgetPredicate(
        (w) => w is Semantics && w.properties.button == true,
      );
      for (final e in buttons.evaluate()) {
        final label =
            (e.widget as Semantics).properties.label?.toLowerCase() ?? '';
        expect(
          label.contains('chat') || label.contains('message'),
          isFalse,
          reason: label,
        );
      }
    },
  );

  testWidgets('no band renders nothing; beyond your distance is still said', (
    t,
  ) async {
    await _pump(
      t,
      DiscoverScreen(
        candidate: const Candidate(
          id: 'c2',
          displayName: 'Quin',
          age: 31,
          beyondPreference: true,
          effectiveCeiling: IntensityLevel.icebreaker,
        ),
        onDecide: (_) {},
      ),
    );
    expect(find.textContaining('km'), findsNothing);
    expect(find.text('Further than your usual distance'), findsOneWidget);
  });

  testWidgets('Filters opens the preferences it is given', (t) async {
    var opened = 0;
    await _pump(
      t,
      DiscoverScreen(
        candidate: _rae,
        onDecide: (_) {},
        onFilters: () => opened++,
      ),
    );
    await t.tap(find.text('Filters'));
    expect(opened, 1);
  });

  for (final locale in const [Locale('en'), Locale('fr')]) {
    testWidgets(
      '${locale.languageCode} at 320 dp and 200 % text: nothing overflows',
      (t) async {
        t.platformDispatcher.textScaleFactorTestValue = 2;
        addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
        await _pump(
          t,
          DiscoverScreen(
            candidate: _rae,
            photos: const [
              'https://example.invalid/1',
              'https://example.invalid/2',
            ],
            onDecide: (_) {},
            onFilters: () {},
          ),
          width: 320,
          locale: locale,
        );
        await t.drag(find.byType(Scrollable).first, const Offset(0, -2000));
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
      },
    );
  }

  group('the controller prefetches the NEXT person', () {
    test(
      'the next person\'s photos are fetched ahead and handed over without fetching again',
      () async {
        final fetched = <String>[];
        final c = DiscoveryController(
          client: _Feed(),
          analytics: const _NoAnalytics(),
          photos: (id) async {
            fetched.add(id);
            return Result.ok([
              ProfilePhoto(
                id: 'p-$id',
                slot: 0,
                url: 'https://example.invalid/$id',
              ),
            ]);
          },
        );
        await c.load();
        await pumpEventQueue();
        expect(fetched, [
          'a',
          'b',
        ], reason: 'the current person, then the next one');
        expect(c.photosOf('b'), isNotNull, reason: 'held ahead, in memory');
        expect(c.photosOf('c'), isNull, reason: 'never further ahead');
        await c.decide(DiscoveryDecision.pass);
        await pumpEventQueue();
        expect(c.current?.id, 'b');
        expect(c.photosOf('b')?.single.url, 'https://example.invalid/b');
        expect(fetched, [
          'a',
          'b',
          'c',
        ], reason: 'b was not fetched twice; c is now the one ahead');
      },
    );
  });
}

class _Feed implements DiscoveryClient {
  @override
  Future<Result<List<Candidate>>> feed({int limit = 20}) async =>
      const Result.ok([
        Candidate(
          id: 'a',
          displayName: 'A',
          age: 30,
          effectiveCeiling: IntensityLevel.icebreaker,
        ),
        Candidate(
          id: 'b',
          displayName: 'B',
          age: 30,
          effectiveCeiling: IntensityLevel.icebreaker,
        ),
        Candidate(
          id: 'c',
          displayName: 'C',
          age: 30,
          effectiveCeiling: IntensityLevel.icebreaker,
        ),
      ]);

  @override
  Future<Result<DecisionOutcome>> decide({
    required String subjectId,
    required DiscoveryDecision decision,
  }) async => const Result.ok(DecisionOutcome(matched: false));

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnsupportedError('not used here');
}

class _NoAnalytics implements Analytics {
  const _NoAnalytics();

  @override
  void record(AnalyticsEvent event, {String? jurisdiction, String? locale}) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}
