/// profile_prompts_test.dart — profile prompts (owner, 2026-12-04; 0126).
///
///   * the editor: up to three, each question once (a chosen one is not offered again), Save sends the whole set with
///     answers trimmed, Save is off while an answer is empty, a refused save is said;
///   * the Discover story shows each prompt's question and answer, with Like beside it (the profile-level Like);
///   * the controller saves through `profile-prompts-set` and reads the board back.
library;

import 'package:flutter/material.dart' show MaterialApp;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twinnin/domain/discovery.dart';
import 'package:twinnin/domain/profile.dart';
import 'package:twinnin/domain/result.dart';
import 'package:twinnin/features/account/profile_prompts_screen.dart';
import 'package:twinnin/features/discovery/discover_screen.dart';
import 'package:twinnin/features/onboarding/profile_controller.dart';
import 'package:twinnin/l10n/app_localizations.dart';

const _questions = [
  PromptQuestion(code: 'ideal_sunday', text: 'My ideal Sunday looks like'),
  PromptQuestion(code: 'ask_me_about', text: 'Ask me about'),
  PromptQuestion(code: 'beat_you_at', text: "A game I'd beat you at"),
  PromptQuestion(code: 'small_joy', text: 'A small thing that makes my day'),
];

Future<void> _pump(WidgetTester t, Widget child) async {
  t.view.physicalSize = const Size(412, 1400);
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

class _Server implements ProfileClient {
  List<PromptAnswer> saved = [];
  bool refuse = false;

  @override
  Future<Result<PromptBoard>> promptBoard() async => Result.ok(
    PromptBoard(maximum: 3, questions: _questions, answers: [...saved]),
  );

  @override
  Future<Result<int>> setPrompts(
    List<PromptAnswer> answers, {
    String? revision,
  }) async {
    if (refuse) {
      return const Result.failure(
        DomainFailure(kind: FailureKind.rejected, code: 'answers_invalid'),
      );
    }
    saved = [...answers];
    return Result.ok(answers.length);
  }

  @override
  // Rule 58, CR-075 (2026-12-05): a save now re-reads readiness, the server's count of answers toward the minimum.
  @override
  Future<Result<ProfileReadiness>> readiness() async => const Result.ok(
    ProfileReadiness(
      hasProfile: true,
      interestCount: 3,
      approvedMedia: 0,
      pendingMedia: 0,
      hasLocation: true,
      isComplete: false,
    ),
  );

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnsupportedError('not used here');
}

void main() {
  group('the editor', () {
    testWidgets(
      'existing answers show; a chosen question is not offered again; Save sends the whole set, trimmed',
      (t) async {
        List<PromptAnswer>? sent;
        await _pump(
          t,
          ProfilePromptsScreen(
            board: const PromptBoard(
              maximum: 3,
              questions: _questions,
              answers: [
                PromptAnswer(question: 'ask_me_about', answer: 'Sourdough'),
              ],
            ),
            onSave: (a) async {
              sent = a;
              return true;
            },
            onBack: () {},
          ),
        );
        // Rule 58, CR-076 (Chemistry Theatre, 2026-12-05): "Choose your moments." shows EVERY approved prompt as a
        // tile (a chosen one carries its story number) instead of a "Choose a question" sheet; the save is "Add to my
        // story". What this test protects is unchanged: the existing answer shows, a chosen prompt is never added
        // twice, and the whole set is sent, trimmed.
        expect(
          find.text('Ask me about'),
          findsNWidgets(2),
          reason: 'its answer card and its chosen tile',
        );
        expect(find.text('Sourdough'), findsOneWidget);
        expect(
          find.text('1'),
          findsOneWidget,
          reason: 'the chosen tile carries its place in the story',
        );
        await t.tap(find.text('Ask me about').last);
        await t.pumpAndSettle();
        expect(
          find.byType(EditableText),
          findsOneWidget,
          reason: 'a chosen prompt is never added twice',
        );

        await t.tap(find.text("A game I'd beat you at"));
        await t.pumpAndSettle();
        await t.enterText(find.byType(EditableText).last, '  Cribbage  ');
        await t.pumpAndSettle();
        await t.tap(find.text('Add to my story'));
        await t.pumpAndSettle();
        expect(sent?.map((a) => a.question), ['ask_me_about', 'beat_you_at']);
        expect(sent?.last.answer, 'Cribbage');
        expect(find.textContaining('Saved'), findsOneWidget);
      },
    );

    testWidgets('Save is off while an answer is empty; three is the most', (
      t,
    ) async {
      var saves = 0;
      await _pump(
        t,
        ProfilePromptsScreen(
          board: const PromptBoard(
            maximum: 3,
            questions: _questions,
            answers: [
              PromptAnswer(question: 'ask_me_about', answer: 'a'),
              PromptAnswer(question: 'small_joy', answer: 'b'),
            ],
          ),
          onSave: (_) async {
            saves++;
            return true;
          },
          onBack: () {},
        ),
      );
      // Rule 58, CR-076: prompts are chosen from tiles, and the save is "Add to my story" (see above).
      await t.tap(find.text('My ideal Sunday looks like'));
      await t.pumpAndSettle();
      await t.tap(find.text('Add to my story'), warnIfMissed: false);
      await t.pumpAndSettle();
      expect(saves, 0, reason: 'an empty answer cannot be saved');
      final fourth = _questions
          .map((q) => q.text)
          .firstWhere((q) => q == "A game I'd beat you at");
      await t.tap(find.text(fourth), warnIfMissed: false);
      await t.pumpAndSettle();
      expect(
        find.byType(EditableText),
        findsNWidgets(3),
        reason: 'three is the most',
      );
    });

    testWidgets(
      'CR-075: below the minimum the editor explains a replacement is needed; at it, nothing is said',
      (t) async {
        await _pump(
          t,
          ProfilePromptsScreen(
            board: const PromptBoard(
              maximum: 3,
              questions: _questions,
              answers: [PromptAnswer(question: 'ask_me_about', answer: 'a')],
            ),
            minimum: 3,
            onSave: (_) async => true,
            onBack: () {},
          ),
        );
        const line =
            'Your profile needs 3 answers. Choose a replacement to stay in Discover.';
        expect(find.text(line), findsOneWidget);
        await _pump(
          t,
          ProfilePromptsScreen(
            board: const PromptBoard(
              maximum: 3,
              questions: _questions,
              answers: [
                PromptAnswer(question: 'ask_me_about', answer: 'a'),
                PromptAnswer(question: 'small_joy', answer: 'b'),
                PromptAnswer(question: 'ideal_sunday', answer: 'c'),
              ],
            ),
            key: const ValueKey(
              'three answers',
            ), // a fresh editor, not the one above
            minimum: 3,
            onSave: (_) async => true,
            onBack: () {},
          ),
        );
        expect(find.text(line), findsNothing, reason: 'positive control');
      },
    );

    testWidgets('a refused save is said', (t) async {
      await _pump(
        t,
        ProfilePromptsScreen(
          board: const PromptBoard(
            maximum: 3,
            questions: _questions,
            answers: [PromptAnswer(question: 'ask_me_about', answer: 'a')],
          ),
          onSave: (_) async => false,
          onBack: () {},
        ),
      );
      // Rule 58, CR-076: the save is now "Add to my story".
      await t.tap(find.text('Add to my story'));
      await t.pumpAndSettle();
      expect(find.textContaining("couldn't save"), findsOneWidget);
    });
  });

  testWidgets('the Discover story shows each question and answer, with Like', (
    t,
  ) async {
    final chose = <DiscoveryDecision>[];
    await _pump(
      t,
      DiscoverScreen(
        candidate: const Candidate(
          id: 'c1',
          displayName: 'Rae',
          age: 29,
          effectiveCeiling: IntensityLevel.icebreaker,
          prompts: [
            CandidatePrompt(question: 'Ask me about', answer: 'Sourdough'),
            CandidatePrompt(
              question: "A game I'd beat you at",
              answer: 'Cribbage',
            ),
          ],
        ),
        onDecide: chose.add,
      ),
    );
    final scrollable = find.byType(Scrollable).first;
    // Rule 58 (owner, 2026-12-09): answers were briefly set in quotation marks; found by their words either way.
    await t.scrollUntilVisible(
      find.textContaining('Sourdough'),
      200,
      scrollable: scrollable,
    );
    expect(find.text('Ask me about'), findsOneWidget);
    await t.scrollUntilVisible(
      find.text('Cribbage'),
      200,
      scrollable: scrollable,
    );
    expect(find.text("A game I'd beat you at"), findsOneWidget);
    // Rule 58 (2026-12-04): the like control is now a SPARK (README §3.2) — the same profile-level Like.
    final like = find.bySemanticsLabel('Send Rae a Spark');
    await t.ensureVisible(like.last);
    await t.pumpAndSettle();
    await t.tap(like.last);
    // Rule 58, CR-076: a Spark is confirmed on the "Send a Spark?" sheet; only "Send Spark" sends the same Like.
    await t.pumpAndSettle();
    await t.tap(find.text('Send Spark'));
    await t.pumpAndSettle();
    expect(chose, [DiscoveryDecision.like]);
  });

  test(
    'the controller saves through the server and reads the board back',
    () async {
      final s = _Server();
      final c = ProfileController(client: s);
      await c.loadPrompts();
      expect(c.prompts?.questions.length, 4);
      final ok = await c.savePrompts(const [
        PromptAnswer(question: 'small_joy', answer: 'Snow'),
      ]);
      expect(ok, isTrue);
      expect(c.prompts?.answers.single.answer, 'Snow');
      s.refuse = true;
      expect(await c.savePrompts(const []), isFalse);
    },
  );
}
