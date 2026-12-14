/// chemistry_stories_test.dart — TWINNIN_CHEMISTRY_STORIES_README §3, §5 (owner, 2026-12-04).
///
///   * Discover renders the CANONICAL order: Photo 1 → Q1 → Photo 2 → Q2 → Q3 → Photo 3 → Photo 4 → invitation, with
///     the three chapter markers; missing items are skipped (no stand-in);
///   * SPARK is the existing Like; the invitation is the existing invite-to-play; nothing opens a chat;
///   * the Secret Spark teaser shows NO image of any kind; the preview hides every action;
///   * the connection screen offers Secret Spark ONLY where chat is unlocked, SHARE only for an approved image, VIEW
///     only when the server says it was shared with me — and a refused view says one neutral sentence.
library;

import 'package:flutter/material.dart' show MaterialApp;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twinnin/domain/connections.dart';
import 'package:twinnin/domain/discovery.dart';
import 'package:twinnin/features/connections/connection_screen.dart';
import 'package:twinnin/features/connections/secret_spark_viewer.dart';
import 'package:twinnin/features/discovery/discover_screen.dart';
import 'package:twinnin/l10n/app_localizations.dart';

const _rae = Candidate(
  id: 'c1',
  displayName: 'Rae',
  age: 29,
  effectiveCeiling: IntensityLevel.icebreaker,
  prompts: [
    CandidatePrompt(question: 'Question one', answer: 'Answer one'),
    CandidatePrompt(question: 'Question two', answer: 'Answer two'),
    CandidatePrompt(question: 'Question three', answer: 'Answer three'),
  ],
  secretSpark: true,
);

Future<void> _pump(
  WidgetTester t,
  Widget child, {
  double height = 20000,
}) async {
  // A very tall window: the whole lazy story is built at once, so positions can be compared.
  t.view.physicalSize = Size(412, height);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(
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

double _top(WidgetTester t, Finder f) => t.getTopLeft(f).dy;

void main() {
  // Rule 58 (owner, 2026-12-09, the six-photo composition): P1 · name · interests · shared cue · In their words ·
  // Q1 · P2 · Q2 · Photos 3+4 SIDE BY SIDE · Q3 · Photos 5+6 SIDE BY SIDE · Let's Connect · Secret Spark · invitation.
  // A pair shares one top with the left photo first; every other item is strictly below the one before it.
  testWidgets('the six-photo composition, with the three chapters', (t) async {
    await _pump(
      t,
      DiscoverScreen(
        candidate: const Candidate(
          id: 'c1',
          displayName: 'Rae',
          age: 29,
          bio: 'Her own words.',
          effectiveCeiling: IntensityLevel.icebreaker,
          interests: [
            CandidateInterest(code: 'hiking', label: 'Hiking', shared: true),
            CandidateInterest(code: 'coffee', label: 'Coffee'),
          ],
          prompts: [
            CandidatePrompt(question: 'Question one', answer: 'Answer one'),
            CandidatePrompt(question: 'Question two', answer: 'Answer two'),
            CandidatePrompt(question: 'Question three', answer: 'Answer three'),
          ],
          secretSpark: true,
        ),
        photos: const [
          'https://x.invalid/1',
          'https://x.invalid/2',
          'https://x.invalid/3',
          'https://x.invalid/4',
          'https://x.invalid/5',
          'https://x.invalid/6',
        ],
        onDecide: (_) {},
      ),
    );
    Finder photo(int n) => find.bySemanticsLabel('Photo $n of 6');
    final order = <Object>[
      find.textContaining('FIRST IMPRESSION'),
      photo(1),
      find.text('Rae, 29'),
      find.text('Coffee'),
      find.text('You both enjoy Hiking'),
      find.text('IN THEIR WORDS'),
      find.text('Answer one'),
      find.textContaining('BEYOND THE PHOTO'),
      photo(2),
      find.text('Answer two'),
      (photo(3), photo(4)),
      find.text('Answer three'),
      (photo(5), photo(6)),
      find.textContaining("LET'S CONNECT"),
      find.text('Secret Spark'),
      find.text('You both Spark'),
      find.text('Spark and invite to play'),
    ];
    double topOf(Object o) =>
        _top(t, o is (Finder, Finder) ? o.$1 : o as Finder);
    for (var i = 1; i < order.length; i++) {
      expect(
        topOf(order[i - 1]) < topOf(order[i]),
        isTrue,
        reason: 'item $i out of order',
      );
    }
    for (final (left, right) in [(photo(3), photo(4)), (photo(5), photo(6))]) {
      expect(_top(t, left), _top(t, right), reason: 'a pair shares one top');
      expect(t.getTopLeft(left).dx < t.getTopLeft(right).dx, isTrue);
    }
  });

  testWidgets(
    'the shared-interest cue appears ONLY when the server marks one shared',
    (t) async {
      await _pump(
        t,
        DiscoverScreen(
          candidate: const Candidate(
            id: 'c9',
            displayName: 'Rae',
            age: 29,
            effectiveCeiling: IntensityLevel.icebreaker,
            interests: [CandidateInterest(code: 'coffee', label: 'Coffee')],
          ),
          photos: const ['https://x.invalid/1'],
          onDecide: (_) {},
        ),
      );
      expect(
        find.text('Coffee'),
        findsOneWidget,
      ); // positive control: the interests are shown
      expect(find.textContaining('You both enjoy'), findsNothing);
    },
  );

  testWidgets('missing items are skipped: two photos and one answer', (
    t,
  ) async {
    await _pump(
      t,
      DiscoverScreen(
        candidate: const Candidate(
          id: 'c2',
          displayName: 'Quin',
          age: 31,
          effectiveCeiling: IntensityLevel.icebreaker,
          prompts: [CandidatePrompt(question: 'Q', answer: 'Only answer')],
        ),
        photos: const ['https://x.invalid/1', 'https://x.invalid/2'],
        onDecide: (_) {},
      ),
    );
    expect(
      _top(t, find.bySemanticsLabel('Photo 1 of 2')) <
          _top(t, find.text('Only answer')),
      isTrue,
    );
    expect(
      _top(t, find.text('Only answer')) <
          _top(t, find.bySemanticsLabel('Photo 2 of 2')),
      isTrue,
    );
    expect(find.bySemanticsLabel(RegExp(r'^Photo 3')), findsNothing);
    expect(
      find.text('Secret Spark'),
      findsNothing,
      reason: 'no teaser without an approved one',
    );
  });

  testWidgets('the teaser shows NO image: a lock and words only', (t) async {
    await _pump(
      t,
      DiscoverScreen(candidate: _rae, photos: const [], onDecide: (_) {}),
    );
    final teaser = find
        .ancestor(
          of: find.text('Secret Spark'),
          matching: find.byType(Container),
        )
        .first;
    expect(
      find.descendant(of: teaser, matching: find.byType(Image)),
      findsNothing,
    );
    expect(
      find.descendant(of: teaser, matching: find.byType(RawImage)),
      findsNothing,
    );
  });

  testWidgets('Spark is the Like; the invitation is invite-to-play; Pass passes', (
    t,
  ) async {
    final chose = <DiscoveryDecision>[];
    await _pump(
      t,
      DiscoverScreen(
        candidate: _rae,
        photos: const ['https://x.invalid/1', 'https://x.invalid/2'],
        onDecide: chose.add,
      ),
    );
    await t.tap(find.bySemanticsLabel('Send Rae a Spark').first);
    // Rule 58, CR-076: a Spark is confirmed on the "Send a Spark?" sheet; only "Send Spark" sends the same Like.
    await t.pumpAndSettle();
    await t.tap(find.text('Send Spark'));
    await t.pumpAndSettle();
    await t.tap(find.text('Spark and invite to play'));
    // Rule 58, CR-078 (owner, 2026-12-09): the Pass control's accessible label is now "Pass on this profile" —
    // the same control and the same pass decision.
    await t.tap(find.bySemanticsLabel('Pass on this profile'));
    expect(chose, [
      DiscoveryDecision.like,
      DiscoveryDecision.inviteToPlay,
      DiscoveryDecision.pass,
    ]);
  });

  testWidgets('the PREVIEW hides every action and marks a waiting photo', (
    t,
  ) async {
    await _pump(
      t,
      DiscoverScreen(
        candidate: _rae,
        photos: const ['https://x.invalid/1', 'https://x.invalid/2'],
        pendingPhotos: const {1},
        preview: true,
        onDecide: (_) => fail('nothing can be decided in a preview'),
        onBack: () {},
      ),
    );
    expect(find.bySemanticsLabel('Send Rae a Spark'), findsNothing);
    // Rule 58, CR-078 (owner, 2026-12-09): the Pass control's accessible label is now "Pass on this profile" —
    // the same control and the same pass decision.
    expect(find.bySemanticsLabel('Pass on this profile'), findsNothing);
    expect(find.text('Pending review — only you can see this'), findsOneWidget);
    await t.tap(find.text('Spark and invite to play'), warnIfMissed: false);
  });

  group('the connection screen', () {
    ConnectionSummary conn({String? conversation = 'v1'}) => ConnectionSummary(
      id: 'k1',
      counterpartyId: 'u2',
      displayName: 'Rae',
      connectedAt: DateTime.utc(2026, 12, 4),
      conversationId: conversation,
    );

    Widget screen({
      bool chat = true,
      bool sharedWithMe = false,
      bool approved = false,
      bool sharedHere = false,
      VoidCallback? onShare,
      VoidCallback? onView,
      VoidCallback? onWithdraw,
    }) => ConnectionScreen(
      connection: conn(),
      onBack: () {},
      onBlock: () {},
      onReport: () {},
      onOpenMessages: chat ? () {} : null,
      secretSharedWithMe: sharedWithMe,
      onViewSecretSpark: onView ?? () {},
      mySecretApproved: approved,
      mySecretSharedHere: sharedHere,
      onShareSecretSpark: onShare ?? () {},
      onWithdrawSecretSpark: onWithdraw ?? () {},
    );

    testWidgets('no Secret Spark rows where chat is not unlocked', (t) async {
      await _pump(
        t,
        screen(chat: false, sharedWithMe: true, approved: true),
        height: 1400,
      );
      expect(find.text('View their Secret Spark'), findsNothing);
      expect(find.text('Share my Secret Spark'), findsNothing);
    });

    testWidgets('SHARE only for an approved image, on an explicit tap', (
      t,
    ) async {
      var shared = 0;
      await _pump(t, screen(approved: false), height: 1400);
      expect(find.text('Share my Secret Spark'), findsNothing);
      await _pump(
        t,
        screen(approved: true, onShare: () => shared++),
        height: 1400,
      );
      expect(shared, 0, reason: 'never shared by being shown');
      await t.tap(find.text('Share my Secret Spark'));
      expect(shared, 1);
    });

    testWidgets('once shared here, the row withdraws it', (t) async {
      var withdrawn = 0;
      await _pump(
        t,
        screen(approved: true, sharedHere: true, onWithdraw: () => withdrawn++),
        height: 1400,
      );
      expect(find.text('Share my Secret Spark'), findsNothing);
      await t.tap(find.text('Stop sharing my Secret Spark'));
      expect(withdrawn, 1);
    });

    testWidgets(
      'VIEW appears only when the server says it was shared with me',
      (t) async {
        await _pump(t, screen(sharedWithMe: false), height: 1400);
        expect(find.text('View their Secret Spark'), findsNothing);
        var viewed = 0;
        await _pump(
          t,
          screen(sharedWithMe: true, onView: () => viewed++),
          height: 1400,
        );
        await t.tap(find.text('View their Secret Spark'));
        expect(viewed, 1);
      },
    );
  });

  testWidgets('a refused view says ONE neutral sentence and shows no image', (
    t,
  ) async {
    await _pump(
      t,
      SecretSparkViewer(url: null, name: 'Rae', onBack: () {}),
      height: 900,
    );
    expect(find.text("This photo isn't available."), findsOneWidget);
    expect(find.byType(Image), findsNothing);
  });
}
