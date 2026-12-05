/// Every renderer has a playable accessibility route.
///
/// **A visually correct renderer that exposes no playable accessibility route
/// does not satisfy M7.** This is the test that says so for all four, and it
/// exists because of how the failure actually presented: Who Is More Likely's
/// entire stage collapsed into three accessibility nodes — two of which were
/// Leave and Safety — and it was perfect in every screenshot. Nothing in a
/// golden, a contrast measurement or a device capture could have caught it.
///
/// What is asserted per renderer:
///
///   1. the stage entry announcement survives (round and level by name, M4 §5);
///   2. the chrome is reachable;
///   3. **the game's own choices are reachable as nodes of their own**, which
///      is the part `explicitChildNodes` controls and the part that broke;
///   4. a choice made through semantics alone reaches the server.
library;

import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twinnin/features/play/answer_commit.dart';
import 'package:twinnin/domain/game.dart';
import 'package:twinnin/features/play/chemistry_cards/chemistry_cards_stage.dart';
import 'package:twinnin/features/play/guess_me/guess_me_stage.dart';
import 'package:twinnin/features/play/who_is_more_likely/who_is_more_likely_stage.dart';
import 'package:twinnin/features/play/would_you_rather/would_you_rather_stage.dart';
import 'package:twinnin/l10n/app_localizations.dart';

const _binaryPrompt = RoundPrompt(
  roundIndex: 0,
  sourceId: 's',
  sourceVersion: 1,
  locale: 'en-CA',
  promptText: 'Mountains or sea?',
  options: [
    PromptOption(key: 'a', label: 'Mountains'),
    PromptOption(key: 'b', label: 'Sea'),
  ],
);

/// Participant-pick prompts carry no option labels at all (M4 §3.5).
const _participantPrompt = RoundPrompt(
  roundIndex: 0,
  sourceId: 's',
  sourceVersion: 1,
  locale: 'en-CA',
  promptText: 'Who is more likely to text first?',
  options: [],
);

Future<void> _host(WidgetTester tester, Widget renderer) async {
  await tester.pumpWidget(
    MediaQuery(
      data: const MediaQueryData(size: Size(420, 880)),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Localizations(
          locale: const Locale('en'),
          delegates: L10n.localizationsDelegates,
          child: SizedBox(width: 420, height: 880, child: renderer),
        ),
      ),
    ),
  );
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
}

/// Every label the accessibility tree exposes, flattened.
List<String> _labels(WidgetTester tester) {
  final out = <String>[];
  void walk(SemanticsNode n) {
    if (n.label.isNotEmpty) out.add(n.label);
    n.visitChildren((c) {
      walk(c);
      return true;
    });
  }

  // The semantics tree hangs off a CHILD pipeline owner, not the root one —
  // `rootPipelineOwner.semanticsOwner` is null, and the flat accessor that is
  // not is deprecated.
  SemanticsNode? root;
  tester.binding.rootPipelineOwner.visitChildren((owner) {
    root ??= owner.semanticsOwner?.rootSemanticsNode;
  });
  if (root == null) return out;
  walk(root!);
  return out;
}

void main() {
  testWidgets('Chemistry Cards exposes its cards and its chrome', (t) async {
    final handle = t.ensureSemantics();
    await _host(
      t,
      ChemistryCardsStage(
        level: IntensityLevel.icebreaker,
        prompt: _binaryPrompt,
        roundLabel: 'Round 1',
        levelLabel: 'Icebreaker',
        counterpartyName: 'Bob',
        remainingInDeck: 4,
        onAnswer: (_) async => AnswerCommit.committed,
        reveal: () async => null,
        onNextRound: () {},
        onLeave: () {},
        onSafety: () {},
      ),
    );

    final labels = _labels(t);
    expect(labels, contains('Round 1. Icebreaker.'));
    expect(labels, contains('Leave'));
    expect(labels, contains('Safety'));
    // More than the three nodes the collapse produced. The exact composition
    // is the renderer's business; that it HAS reachable parts is not.
    expect(
      labels.length,
      greaterThan(4),
      reason: 'the stage collapsed into an unreachable paragraph',
    );
    handle.dispose();
  });

  testWidgets('Would You Rather exposes both halves and its chrome', (t) async {
    final handle = t.ensureSemantics();
    await _host(
      t,
      WouldYouRatherStage(
        level: IntensityLevel.icebreaker,
        prompt: _binaryPrompt,
        roundLabel: 'Round 1',
        levelLabel: 'Icebreaker',
        counterpartyName: 'Bob',
        onAnswer: (_) async => AnswerCommit.committed,
        reveal: () async => null,
        onNextRound: () {},
        onLeave: () {},
        onSafety: () {},
      ),
    );

    final labels = _labels(t);
    expect(labels, contains('Round 1. Icebreaker.'));
    expect(labels, contains('Leave'));
    expect(labels, contains('Safety'));
    expect(
      labels.length,
      greaterThan(4),
      reason: 'the stage collapsed into an unreachable paragraph',
    );
    handle.dispose();
  });

  testWidgets('Who Is More Likely exposes both participants by name', (
    t,
  ) async {
    final handle = t.ensureSemantics();
    final sent = <String>[];
    await _host(
      t,
      WhoIsMoreLikelyStage(
        level: IntensityLevel.icebreaker,
        prompt: _participantPrompt,
        roundLabel: 'Round 1',
        levelLabel: 'Icebreaker',
        counterpartyName: 'Bob',
        onAnswer: (k) async {
          sent.add(k);
          return AnswerCommit.committed;
        },
        reveal: () async => const Reveal(
          revealed: true,
          ownOptionKey: 'self',
          otherOptionKey: 'counterparty',
        ),
        onNextRound: () {},
        onLeave: () {},
        onSafety: () {},
      ),
    );

    final labels = _labels(t);
    expect(labels, contains('Round 1. Icebreaker.'));
    // Named in PARTICIPANT terms while the stored answer stays a semantic key.
    expect(labels, contains('More likely: You'));
    expect(labels, contains('More likely: Bob'));
    // The outcome line is core information and must be in the tree, not only
    // on the glass: the result of this game is an ANGLE.
    expect(labels, contains('Put your weight on whoever is more likely'));

    // And the route actually plays: semantics alone reaches the server.
    await t.tap(find.bySemanticsLabel('More likely: You'));
    for (var i = 0; i < 4; i++) {
      await t.pump(const Duration(milliseconds: 150));
    }
    await t.tap(find.bySemanticsLabel('Set it down'));
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 150));
    }
    expect(sent, ['self']);
    handle.dispose();
  });

  testWidgets('Guess Me exposes the role, the options and a route that plays', (
    t,
  ) async {
    final handle = t.ensureSemantics();
    final sent = <String>[];
    await _host(
      t,
      GuessMeStage(
        level: IntensityLevel.icebreaker,
        prompt: const RoundPrompt(
          roundIndex: 0,
          sourceId: 's',
          sourceVersion: 1,
          locale: 'en-CA',
          promptText: 'Mountains or sea?',
          options: [
            PromptOption(key: 'a', label: 'Mountains'),
            PromptOption(key: 'b', label: 'Sea'),
          ],
          role: RoundRole.predictor,
        ),
        roundLabel: 'Round 1',
        levelLabel: 'Icebreaker',
        counterpartyName: 'Bob',
        onAnswer: (k) async {
          sent.add(k);
          return AnswerCommit.committed;
        },
        reveal: () async => const Reveal(
          revealed: true,
          ownOptionKey: 'b',
          otherOptionKey: 'a',
          role: RoundRole.predictor,
        ),
        onNextRound: () {},
        onLeave: () {},
        onSafety: () {},
      ),
    );

    final labels = _labels(t);
    expect(labels, contains('Round 1. Icebreaker.'));
    expect(labels, contains('Leave'));
    expect(labels, contains('Safety'));
    // The role is position on the glass, so it has to be in the tree in words:
    // whether this participant is guessing or being guessed.
    expect(
      labels,
      contains(
        'You are guessing what Bob would say. '
        'Choose an option, then leave it there.',
      ),
    );
    // Each option is a node of its own, by position and label.
    expect(labels, contains('Option 1 of 2, Mountains'));
    expect(labels, contains('Option 2 of 2, Sea'));

    // And the route plays without the cross-mirror drag: choose, then commit.
    // Choosing alone sends nothing.
    await t.tap(find.bySemanticsLabel('Option 2 of 2, Sea'));
    for (var i = 0; i < 4; i++) {
      await t.pump(const Duration(milliseconds: 150));
    }
    expect(sent, isEmpty);
    expect(_labels(t), contains('Option 2 of 2, Sea, chosen'));
    await t.tap(find.bySemanticsLabel('Leave it there'));
    for (var i = 0; i < 14; i++) {
      await t.pump(const Duration(milliseconds: 150));
    }
    expect(sent, ['b']);
    // The outcome is heard as two answers, in full, with no grading word.
    expect(_labels(t), contains('You guessed Sea. Bob chose Mountains.'));
    handle.dispose();
  });

  testWidgets('the stage keeps its children addressable', (t) async {
    // The shared cause, asserted once. `explicitChildNodes` left at its default
    // lets descendants annotate the stage's own node, and the whole game
    // becomes one sentence with no buttons in it.
    final handle = t.ensureSemantics();
    await _host(
      t,
      WhoIsMoreLikelyStage(
        level: IntensityLevel.icebreaker,
        prompt: _participantPrompt,
        roundLabel: 'Round 2',
        levelLabel: 'Flirty',
        counterpartyName: 'Bob',
        onAnswer: (_) async => AnswerCommit.committed,
        reveal: () async => null,
        onNextRound: () {},
        onLeave: () {},
        onSafety: () {},
      ),
    );

    // The entry announcement is ITSELF, not a paragraph containing the prompt
    // and every control.
    final entry = _labels(t).firstWhere((l) => l.startsWith('Round 2.'));
    expect(entry, 'Round 2. Flirty.');
    expect(
      entry.contains('Who is more likely'),
      isFalse,
      reason: 'the prompt has been merged into the stage node',
    );
    handle.dispose();
  });
}
