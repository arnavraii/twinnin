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
  testWidgets('the canonical order, with the three chapters', (t) async {
    await _pump(
      t,
      DiscoverScreen(
        candidate: _rae,
        photos: const [
          'https://x.invalid/1',
          'https://x.invalid/2',
          'https://x.invalid/3',
          'https://x.invalid/4',
        ],
        onDecide: (_) {},
      ),
    );
    final order = [
      find.textContaining('FIRST IMPRESSION'),
      find.bySemanticsLabel('Photo 1 of 4'),
      find.text('Answer one'),
      find.textContaining('BEYOND THE PHOTO'),
      find.bySemanticsLabel('Photo 2 of 4'),
      find.text('Answer two'),
      find.text('Answer three'),
      find.bySemanticsLabel('Photo 3 of 4'),
      find.bySemanticsLabel('Photo 4 of 4'),
      find.textContaining("LET'S CONNECT"),
      find.text('Secret Spark'),
      find.text('Spark and invite to play'),
    ];
    // Rule 58, CR-076 (2026-12-05): scenes 3 and 4 are now a two-frame composition, SIDE BY SIDE — the same top,
    // with 3 on the left. Every other item is still strictly below the one before it.
    for (var i = 1; i < order.length; i++) {
      final paired = order[i - 1] == order.firstWhere((f) => f.toString().contains('Photo 3 of 4'));
      expect(
        paired
            ? _top(t, order[i - 1]) == _top(t, order[i]) &&
                  t.getTopLeft(order[i - 1]).dx < t.getTopLeft(order[i]).dx
            : _top(t, order[i - 1]) < _top(t, order[i]),
        isTrue,
        reason: 'item $i out of order',
      );
    }
  });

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

  testWidgets(
    'Spark is the Like; the invitation is invite-to-play; Pass passes',
    (t) async {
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
      await t.tap(find.bySemanticsLabel('Pass'));
      expect(chose, [
        DiscoveryDecision.like,
        DiscoveryDecision.inviteToPlay,
        DiscoveryDecision.pass,
      ]);
    },
  );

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
    expect(find.bySemanticsLabel('Pass'), findsNothing);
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
