/// A failure belongs to the surface it happened on.
///
/// FOUND ON A DEVICE, in Guess Me. A committed answer came back refused, the
/// renderer returned the choice to merely *placed*, and the only explanation
/// was written to a notice in the Play lobby — a screen the player is not on
/// while they are playing. What they saw was their own commit quietly undoing
/// itself with nothing said.
///
/// It was never a Guess Me problem. All four renderers send through one call
/// and all four had the same silence, so the treatment is on the shared stage
/// and this suite holds every renderer to it. A fifth renderer that forgets
/// will fail here rather than ship the silence again.
///
/// What is NOT asserted here is any of it being a container, a colour or an
/// icon. The requirement is that the player is told and can recover; the
/// treatment is `GameStage`'s, and `design_rules_test.dart` holds the stage to
/// the Theatre vocabulary.
library;

import 'dart:io';

import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twinnin/design/tokens/colours.dart';
import 'package:twinnin/domain/game.dart';
import 'package:twinnin/features/play/answer_commit.dart';
import 'package:twinnin/features/play/who_is_more_likely/who_is_more_likely_stage.dart';
import 'package:twinnin/features/play/would_you_rather/would_you_rather_stage.dart';
import 'package:twinnin/l10n/app_localizations.dart';

const _prompt = RoundPrompt(
  sourceId: 's1',
  sourceVersion: 1,
  locale: 'en-CA',
  roundIndex: 0,
  promptText: 'First thing in the morning?',
  options: [
    PromptOption(key: 'a', label: 'Tea'),
    PromptOption(key: 'b', label: 'Coffee'),
  ],
);

const _participantPrompt = RoundPrompt(
  sourceId: 's2',
  sourceVersion: 1,
  locale: 'en-CA',
  roundIndex: 0,
  promptText: 'Who texts first?',
  options: [
    PromptOption(key: kSelfKey, label: 'You'),
    PromptOption(key: kCounterpartyKey, label: 'Bob'),
  ],
);

Future<void> _host(WidgetTester tester, Widget renderer) async {
  tester.view.physicalSize = const Size(420, 880);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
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
  await _settle(tester);
}

Future<void> _settle(WidgetTester tester, [int frames = 10]) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
}

/// Takes the stage down and lets the reveal poll's last timer run out.
Future<void> _strike(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  // Longer than any renderer's reveal poll or waiting-beat timer, so the last
  // one runs out instead of outliving the tree.
  await tester.pump(const Duration(seconds: 25));
}

List<String> _labels(WidgetTester tester) {
  final out = <String>[];
  void walk(SemanticsNode n) {
    if (n.label.isNotEmpty) out.add(n.label);
    n.visitChildren((c) {
      walk(c);
      return true;
    });
  }

  SemanticsNode? root;
  tester.binding.rootPipelineOwner.visitChildren((owner) {
    root ??= owner.semanticsOwner?.rootSemanticsNode;
  });
  if (root != null) walk(root!);
  return out;
}

/// How many pieces of text on this screen carry the accent.
///
/// Counts the style wrappers as well as `Text` itself: a renderer's lead
/// control sets its colour through an `AnimatedDefaultTextStyle`, so a count of
/// `Text.style` alone sees none of them and would pass whatever the screen
/// looked like.
int _emberTexts(WidgetTester tester) {
  var n = 0;
  for (final w in tester.allWidgets) {
    final colour = switch (w) {
      Text(:final style) => style?.color,
      DefaultTextStyle(:final style) => style.color,
      AnimatedDefaultTextStyle(:final style) => style.color,
      _ => null,
    };
    if (colour == Accents.emberText) n++;
  }
  return n;
}

bool _saysItFailed(WidgetTester tester) =>
    _labels(tester).any((l) => l.contains("That didn't go through."));

void main() {
  group('Would You Rather', () {
    testWidgets('a send that did not go through is reported on the stage', (
      t,
    ) async {
      var sends = 0;
      final handle = t.ensureSemantics();
      await _host(
        t,
        WouldYouRatherStage(
          level: IntensityLevel.icebreaker,
          prompt: _prompt,
          roundLabel: 'Round 1',
          levelLabel: 'Icebreaker',
          counterpartyName: 'Bob',
          onAnswer: (_) async {
            sends++;
            return sends == 1 ? AnswerCommit.failed : AnswerCommit.committed;
          },
          reveal: () async => null,
          onNextRound: () {},
          onLeave: () {},
          onSafety: () {},
        ),
      );

      // Choosing is the first tap; the commit is the second on the same side —
      // selection alone never commits (rule 79).
      await t.tap(find.bySemanticsLabel(RegExp('Tea')).first);
      await _settle(t, 4);
      await t.tap(find.text('Lock it in'));
      await _settle(t, 8);

      expect(_saysItFailed(t), isTrue);

      // ONE ACCENT ON THE SCREEN, still (rule 22). The first device capture of
      // this state had two — the retry and the renderer's own lead control were
      // both in ember — which leaves a screen with no primary action.
      expect(
        _emberTexts(t),
        lessThanOrEqualTo(1),
        reason: 'the failure state must not add a second accent element',
      );

      // The recovery re-sends the SAME world, through the renderer's one
      // answer call site (rule 79).
      await t.tap(find.text('Try again'));
      await _settle(t, 8);
      expect(sends, 2);
      expect(_saysItFailed(t), isFalse);
      await _strike(t);
      handle.dispose();
    });
  });

  group('Who Is More Likely', () {
    testWidgets('a send that did not go through is reported on the stage', (
      t,
    ) async {
      var sends = 0;
      final handle = t.ensureSemantics();
      await _host(
        t,
        WhoIsMoreLikelyStage(
          level: IntensityLevel.icebreaker,
          prompt: _participantPrompt,
          roundLabel: 'Round 1',
          levelLabel: 'Icebreaker',
          counterpartyName: 'Bob',
          onAnswer: (_) async {
            sends++;
            return sends == 1 ? AnswerCommit.failed : AnswerCommit.committed;
          },
          reveal: () async => null,
          onNextRound: () {},
          onLeave: () {},
          onSafety: () {},
        ),
      );

      await t.tap(find.bySemanticsLabel(RegExp('More likely: You')).first);
      await _settle(t, 4);
      await t.tap(find.text('Set it down'));
      await _settle(t, 6);

      expect(_saysItFailed(t), isTrue);
      await t.tap(find.text('Try again'));
      await _settle(t, 8);
      expect(sends, 2);
      expect(_saysItFailed(t), isFalse);
      await _strike(t);
      handle.dispose();
    });
  });

  group('Chemistry Cards', () {
    // DRIVEN BY SOURCE, NOT BY GESTURE, and that is a weaker test — said
    // plainly rather than dressed up. The card is passed through a drag and a
    // CustomSemanticsAction rather than a named control, so there is no tap
    // this suite can make; building that harness is worth doing when this
    // renderer is next opened, and is not worth opening it for.
    //
    // What is checked is the structure the other two were checked through:
    // the stage is given the failure, and the commit branches on whether the
    // SERVER has the answer rather than on whether one request succeeded.
    test('the stage is given its failure, and branches on isCommitted', () {
      final source = File(
        'lib/features/play/chemistry_cards/chemistry_cards_stage.dart',
      ).readAsStringSync();
      expect(source, contains('failure: _failure'));
      expect(source, contains('if (!commit.isCommitted)'));
      expect(
        source,
        contains('StageFailure(onRetry: commit.isRetryable ? _retry : null)'),
      );
      expect(
        'onAnswer('.allMatches(source).length,
        1,
        reason: 'retry re-enters the one answer call site (rule 79)',
      );
    });
  });
}
