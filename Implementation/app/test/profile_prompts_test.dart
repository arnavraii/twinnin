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
        expect(find.text('Ask me about'), findsOneWidget);
        expect(find.text('Sourdough'), findsOneWidget);

        await t.tap(find.text('Choose a question'));
        await t.pumpAndSettle();
        // The sheet lists the other questions only.
        expect(
          find.text('Ask me about'),
          findsOneWidget,
          reason: 'only the card, not the sheet',
        );
        await t.tap(find.text("A game I'd beat you at"));
        await t.pumpAndSettle();
        await t.enterText(find.byType(EditableText).last, '  Cribbage  ');
        await t.pumpAndSettle();
        await t.tap(find.text('Save'));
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
      await t.tap(find.text('Choose a question'));
      await t.pumpAndSettle();
      await t.tap(find.text('My ideal Sunday looks like'));
      await t.pumpAndSettle();
      await t.tap(find.text('Save'), warnIfMissed: false);
      await t.pumpAndSettle();
      expect(saves, 0, reason: 'an empty answer cannot be saved');
      expect(
        find.text('Choose a question'),
        findsNothing,
        reason: 'three is the most',
      );
    });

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
      await t.tap(find.text('Save'));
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
    await t.scrollUntilVisible(
      find.text('Sourdough'),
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
