/// DISCOVER (CR-078, owner's brief 2026-12-06; AMENDED by the owner 2026-12-09: the cover is retired and Discover
/// opens ON the person's story — one screen, no extra tap).
///
/// Rule 58: the cover's own checks (the card that opened the story, its trail beside the card, Pass/Spark under the
/// card) went with the cover. What still holds is tested here:
///   * Discover opens on the story — the reading line is there at once and no "open story" control exists;
///   * the header is the editorial title and Filters, and Filters opens the existing preferences;
///   * Pass is labelled "Pass on this profile" and records the existing pass; Spark opens the existing confirmation and
///     never records a like on its own — nothing here opens a chat (rules 16, 78);
///   * no verification badge (rule 64);
///   * a failed photo shows the silhouette, never a grey block;
///   * loading keeps the trail and the skeleton card, announced as one sentence;
///   * no overflow at 320 dp with 200 % text, in English and French.
library;

import 'package:flutter/material.dart' show Icons, MaterialApp;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twinnin/domain/discovery.dart';
import 'package:twinnin/features/discovery/discover_screen.dart';
import 'package:twinnin/l10n/app_localizations.dart';

const _rae = Candidate(
  id: 'c1',
  displayName: 'Rae',
  age: 29,
  distanceBand: 'distance.under_5km',
  effectiveCeiling: IntensityLevel.icebreaker,
  interests: [
    CandidateInterest(code: 'hiking', label: 'Hiking', shared: true),
    CandidateInterest(code: 'cooking', label: 'Cooking'),
    CandidateInterest(code: 'jazz', label: 'Jazz'),
    CandidateInterest(code: 'chess', label: 'Chess'),
    CandidateInterest(code: 'film', label: 'Film'),
  ],
);

Future<void> _pump(
  WidgetTester t,
  Widget child, {
  Size size = const Size(412, 915),
  double textScale = 1,
  Locale locale = const Locale('en'),
}) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(
      locale: locale,
      localizationsDelegates: L10n.localizationsDelegates,
      supportedLocales: L10n.supportedLocales,
      builder: (context, w) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(textScale)),
        child: w!,
      ),
      home: child,
    ),
  );
  await t.pumpAndSettle();
}

Widget _landing({
  void Function(DiscoveryDecision)? onDecide,
  VoidCallback? onFilters,
  List<String>? photos = const ['https://example.invalid/1'],
}) => DiscoverScreen(
  candidate: _rae,
  photos: photos,
  onDecide: onDecide ?? (_) {},
  onFilters: onFilters ?? () {},
);

void main() {
  testWidgets('Discover opens ON the story: no cover, no open-story control', (
    t,
  ) async {
    final handle = t.ensureSemantics();
    await _pump(t, _landing());
    expect(find.bySemanticsLabel('Story progress'), findsOneWidget);
    expect(find.byKey(const ValueKey('discover-open-story')), findsNothing);
    // Positive control: the story itself is on screen — the person's interests are there.
    expect(find.text('Hiking'), findsOneWidget);
    handle.dispose();
  });

  testWidgets(
    'the header: the title and Filters, which opens the existing preferences',
    (t) async {
      var opened = 0;
      await _pump(t, _landing(onFilters: () => opened++));
      expect(find.text('Discover'), findsOneWidget);
      await t.tap(find.bySemanticsLabel('Filters'));
      await t.pumpAndSettle();
      expect(opened, 1);
    },
  );

  testWidgets('Pass records the existing pass', (t) async {
    final decisions = <DiscoveryDecision>[];
    await _pump(t, _landing(onDecide: decisions.add));
    await t.tap(find.bySemanticsLabel('Pass on this profile'));
    await t.pumpAndSettle();
    expect(decisions, [DiscoveryDecision.pass]);
  });

  testWidgets('Spark confirms first; the tap alone records nothing', (t) async {
    final decisions = <DiscoveryDecision>[];
    await _pump(t, _landing(onDecide: decisions.add));
    await t.tap(find.bySemanticsLabel('Send Rae a Spark').last);
    await t.pumpAndSettle();
    expect(decisions, isEmpty, reason: 'the tap alone never sends');
    expect(find.byType(SparkSheet), findsOneWidget);
  });

  testWidgets('never a verification badge', (t) async {
    await _pump(t, _landing());
    expect(
      find.text('Rae, 29'),
      findsWidgets,
    ); // positive control: the identity is rendered
    expect(find.byIcon(Icons.verified), findsNothing);
    expect(find.byIcon(Icons.verified_outlined), findsNothing);
  });

  testWidgets('a failed photo shows the silhouette, never a grey block', (
    t,
  ) async {
    await _pump(t, _landing());
    // Test images cannot load: the link fails, and the silhouette stands in.
    expect(find.byKey(const ValueKey('photo-unavailable')), findsWidgets);
  });

  // Rule 58 (owner, 2026-12-09): chapters are section labels and are never numbered, so the heading is announced as
  // its name alone ("First Impression"), not "chapter 1 of 3".
  testWidgets(
    'loading names the first chapter as a heading and shows the skeleton card',
    (t) async {
      final handle = t.ensureSemantics();
      await _pump(t, const DiscoverLoading());
      expect(find.bySemanticsLabel('First Impression'), findsOneWidget);
      expect(find.byKey(const ValueKey('photo-skeleton')), findsOneWidget);
      handle.dispose();
    },
  );

  // Rule 58 (owner, 2026-12-09): the chapter trail of dots (and the arrows between chapters) is removed — a chapter is
  // its NAME alone. Loading shows the first chapter's name, never the dots.
  testWidgets('loading names the first chapter; no trail of dots', (t) async {
    await _pump(t, const DiscoverLoading());
    expect(find.text('FIRST IMPRESSION'), findsOneWidget);
    expect(find.textContaining('BEYOND THE PHOTO'), findsNothing);
    expect(find.textContaining('02 / 03'), findsNothing);
    await _pump(t, const DiscoverLoading(), size: const Size(360, 640));
    expect(find.text('FIRST IMPRESSION'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  // THE STORY PROGRESS BAR (owner, 2026-12-09).
  double fill(WidgetTester t) {
    final line = find.bySemanticsLabel('Story progress');
    final bar = find.descendant(
      of: line,
      matching: find.byWidgetPredicate(
        (w) =>
            w is Container &&
            w.decoration is BoxDecoration &&
            (w.decoration! as BoxDecoration).gradient is LinearGradient,
      ),
    );
    // Measured against the TRACK (the bar's own width, inside the side gutters).
    final track = find.descendant(
      of: line,
      matching: find.byWidgetPredicate(
        (w) =>
            w is Container &&
            w.decoration is BoxDecoration &&
            (w.decoration! as BoxDecoration).color != null,
      ),
    );
    return t.getSize(bar).width / t.getSize(track).width;
  }

  final longStory = Candidate(
    id: 'c2',
    displayName: 'Eli',
    age: 31,
    effectiveCeiling: IntensityLevel.icebreaker,
    interests: const [],
    prompts: [
      for (var i = 0; i < 3; i++)
        CandidatePrompt(question: 'Question $i', answer: 'Answer $i ' * 30),
    ],
  );

  testWidgets(
    'progress follows the scroll: empty at the top, full at the end, never a diamond or step marker',
    (t) async {
      await _pump(
        t,
        DiscoverScreen(
          candidate: longStory,
          photos: const [
            'https://x.invalid/1',
            'https://x.invalid/2',
            'https://x.invalid/3',
          ],
          onDecide: (_) {},
          onFilters: () {},
        ),
      );
      final top = fill(t);
      expect(top, lessThan(0.1));
      await t.drag(find.byType(Scrollable).first, const Offset(0, -500));
      await t.pumpAndSettle();
      final middle = fill(t);
      expect(middle, greaterThan(top), reason: 'it grows with the reading');
      await t.drag(find.byType(Scrollable).first, const Offset(0, -20000));
      await t.pumpAndSettle();
      expect(fill(t), closeTo(1, 0.02), reason: 'full at the end of the story');
      // No marker of any kind: no rotated diamond, no "01 / 03".
      expect(
        find.descendant(
          of: find.bySemanticsLabel('Story progress'),
          matching: find.byType(Transform),
        ),
        findsNothing,
      );
      expect(find.textContaining('/ 03'), findsNothing);
    },
  );

  testWidgets(
    'progress resets for the next person (positive control: it had moved)',
    (t) async {
      Widget story(Candidate c) => DiscoverScreen(
        candidate: c,
        photos: const ['https://x.invalid/1', 'https://x.invalid/2'],
        onDecide: (_) {},
      );
      await _pump(t, story(longStory));
      await t.drag(find.byType(Scrollable).first, const Offset(0, -600));
      await t.pumpAndSettle();
      expect(fill(t), greaterThan(0.1));
      await t.pumpWidget(
        MaterialApp(
          localizationsDelegates: L10n.localizationsDelegates,
          supportedLocales: L10n.supportedLocales,
          home: story(_rae),
        ),
      );
      await t.pumpAndSettle();
      expect(fill(t), lessThan(0.1));
    },
  );

  testWidgets('chapters are dashed section labels, never numbered', (t) async {
    await _pump(t, _landing());
    expect(find.text('FIRST IMPRESSION'), findsOneWidget);
    expect(find.textContaining('01 /'), findsNothing);
  });

  testWidgets('at most five key interests', (t) async {
    await _pump(
      t,
      DiscoverScreen(
        candidate: Candidate(
          id: 'c3',
          displayName: 'Ana',
          age: 27,
          effectiveCeiling: IntensityLevel.icebreaker,
          interests: [
            for (final n in ['A1', 'A2', 'A3', 'A4', 'A5', 'A6', 'A7'])
              CandidateInterest(code: n, label: n),
          ],
        ),
        photos: const ['https://x.invalid/1'],
        onDecide: (_) {},
      ),
    );
    expect(find.text('A5'), findsOneWidget);
    expect(find.text('A6'), findsNothing);
  });

  for (final locale in const [Locale('en'), Locale('fr', 'CA')]) {
    testWidgets('no overflow at 320 dp and 200 % text — $locale', (t) async {
      await _pump(
        t,
        _landing(),
        size: const Size(320, 640),
        textScale: 2,
        locale: locale,
      );
      expect(t.takeException(), isNull);
      await _pump(
        t,
        const DiscoverLoading(),
        size: const Size(320, 640),
        textScale: 2,
        locale: locale,
      );
      expect(t.takeException(), isNull);
    });
  }
}
