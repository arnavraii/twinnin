/// reaction_layout_test.dart — the reaction strip must never break a renderer's revealed composition.
///
/// FOUND ON THE EMULATOR (2026-11-26): the first, wrapped strip took ~275 dp between the composition and the footer,
/// and Red Flag, Green Flag's revealed flags overflowed by 143 px. Functional checks passed through it. Each renderer
/// is therefore driven to its reveal THROUGH ITS OWN ACCESSIBLE ROUTE, at the emulator's phone size and at a smaller
/// one, with the strip present, and must lay out with no overflow (an overflow is a FlutterError the test catches).
library;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twinnin/domain/game.dart';
import 'package:twinnin/domain/in_call.dart';
import 'package:twinnin/domain/result.dart';
import 'package:twinnin/features/play/answer_commit.dart';
import 'package:twinnin/features/play/chemistry_cards/chemistry_cards_stage.dart';
import 'package:twinnin/features/play/guess_me/guess_me_stage.dart';
import 'package:twinnin/features/play/red_green_flag/red_green_flag_stage.dart';
import 'package:twinnin/features/play/stage/reactions.dart';
import 'package:twinnin/features/play/who_is_more_likely/who_is_more_likely_stage.dart';
import 'package:twinnin/features/play/would_you_rather/would_you_rather_stage.dart';
import 'package:twinnin/l10n/app_localizations.dart';

class _Reactions implements ReactionsClient {
  @override
  Future<Result<RoundReactions>> list({
    required String sessionId,
    required int roundIndex,
  }) async =>
      const Result.ok(RoundReactions(theirs: RoundReaction.seeYourPoint));

  @override
  Future<Result<void>> send({
    required String sessionId,
    required int roundIndex,
    required RoundReaction reaction,
  }) async => const Result.ok(null);
}

const _binary = RoundPrompt(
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

const _noOptions = RoundPrompt(
  roundIndex: 0,
  sourceId: 's',
  sourceVersion: 1,
  locale: 'en-CA',
  promptText:
      'They talk about every past partner as though each one was the problem.',
  options: [],
);

const _sizes = [Size(411, 914), Size(360, 760)];

Future<void> _host(
  WidgetTester t,
  Size size,
  Widget renderer, {
  Locale locale = const Locale('en'),
}) async {
  await t.binding.setSurfaceSize(size);
  await t.pumpWidget(
    MediaQuery(
      data: MediaQueryData(size: size),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Localizations(
          locale: locale,
          delegates: L10n.localizationsDelegates,
          child: StageReactions(
            client: _Reactions(),
            sessionId: 's-1',
            roundIndex: 0,
            counterpartyName: 'Bob',
            // The app's Navigator supplies an Overlay; this bare host provides one, because the React panel is one.
            child: Overlay(
              initialEntries: [
                OverlayEntry(
                  builder: (_) => SizedBox(
                    width: size.width,
                    height: size.height,
                    child: renderer,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
  await _settle(t, 8);
}

Future<void> _settle(WidgetTester t, int n) async {
  for (var i = 0; i < n; i++) {
    await t.pump(const Duration(milliseconds: 200));
  }
}

Future<void> _tapLabel(WidgetTester t, String label) async {
  await t.tap(find.bySemanticsLabel(RegExp('^${RegExp.escape(label)}')).first);
  await _settle(t, 4);
}

/// The reveal is on screen with the strip, and nothing overflowed on the way there.
Future<void> _expectRevealedWithStrip(
  WidgetTester t,
  String what,
  L10n l,
) async {
  await _settle(t, 30);
  expect(
    find.text(l.reactionsCaption),
    findsOneWidget,
    reason: '$what: the React control is not on the revealed stage',
  );
  expect(
    find.text(l.reactionTheirs('Bob', l.reactionSeeYourPoint)),
    findsOneWidget,
    reason: '$what: their reaction line',
  );
  expect(
    t.takeException(),
    isNull,
    reason: '$what: the revealed composition overflowed with the strip',
  );
  // Every reaction is one tap away, and opening the panel breaks nothing either.
  await t.tap(find.text(l.reactionsCaption));
  await _settle(t, 2);
  for (final r in [
    l.reactionSurprised,
    l.reactionSeeYourPoint,
    l.reactionKeepGoing,
    l.reactionWasFun,
  ]) {
    expect(
      find.text(r).hitTestable(),
      findsOneWidget,
      reason: '$what: "$r" is not offered on screen',
    );
  }
  expect(t.takeException(), isNull, reason: '$what: the open panel overflowed');
}

Reveal _same(String key) =>
    Reveal(revealed: true, ownOptionKey: key, otherOptionKey: key);

void main() {
  for (final locale in const [Locale('en'), Locale('fr', 'CA')]) {
    final l = lookupL10n(locale);
    for (final size in _sizes) {
      final at =
          '${locale.languageCode} ${size.width.toInt()}x${size.height.toInt()}';

      testWidgets('Red Flag, Green Flag at $at', (t) async {
        final h = t.ensureSemantics();
        await _host(
          t,
          locale: locale,
          size,
          RedGreenFlagStage(
            level: IntensityLevel.icebreaker,
            prompt: _noOptions,
            roundLabel: 'Round 1',
            levelLabel: 'Icebreaker',
            counterpartyName: 'Bob',
            onAnswer: (_) async => AnswerCommit.committed,
            reveal: () async => _same('green_flag'),
            onNextRound: () {},
            onLeave: () {},
            onSafety: () {},
          ),
        );
        await _tapLabel(
          t,
          l.rgfA11yFlagChoice(l.rgfGreenFlag, l.rgfA11yShapeGreen),
        );
        await _tapLabel(t, l.rgfPlantIt);
        await _expectRevealedWithStrip(t, 'RGF $at', l);
        h.dispose();
        await t.binding.setSurfaceSize(null);
      });

      testWidgets('Who Is More Likely at $at', (t) async {
        final h = t.ensureSemantics();
        await _host(
          t,
          locale: locale,
          size,
          WhoIsMoreLikelyStage(
            level: IntensityLevel.icebreaker,
            prompt: _noOptions,
            roundLabel: 'Round 1',
            levelLabel: 'Icebreaker',
            counterpartyName: 'Bob',
            onAnswer: (_) async => AnswerCommit.committed,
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
        await _tapLabel(t, l.wimlA11yChoose(l.wimlYou));
        await _tapLabel(t, l.wimlSetItDown);
        await _expectRevealedWithStrip(t, 'WIML $at', l);
        h.dispose();
        await t.binding.setSurfaceSize(null);
      });

      testWidgets('Guess Me at $at', (t) async {
        final h = t.ensureSemantics();
        await _host(
          t,
          locale: locale,
          size,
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
            onAnswer: (_) async => AnswerCommit.committed,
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
        await _tapLabel(t, l.a11yOptionOf(2, 2, 'Sea'));
        await _tapLabel(t, l.guessMeLeaveItThere);
        await _expectRevealedWithStrip(t, 'Guess Me $at', l);
        h.dispose();
        await t.binding.setSurfaceSize(null);
      });

      testWidgets('Would You Rather at $at', (t) async {
        final h = t.ensureSemantics();
        await _host(
          t,
          locale: locale,
          size,
          WouldYouRatherStage(
            level: IntensityLevel.icebreaker,
            prompt: _binary,
            roundLabel: 'Round 1',
            levelLabel: 'Icebreaker',
            counterpartyName: 'Bob',
            onAnswer: (_) async => AnswerCommit.committed,
            reveal: () async => _same('a'),
            onNextRound: () {},
            onLeave: () {},
            onSafety: () {},
          ),
        );
        await _tapLabel(t, l.a11yOptionOf(1, 2, 'Mountains'));
        // The named lock control (not the hint line "Lock it in when you are sure").
        await t.tap(find.text(l.gameLockItIn));
        await _settle(t, 4);
        await _expectRevealedWithStrip(t, 'WYR $at', l);
        h.dispose();
        await t.binding.setSurfaceSize(null);
      });

      testWidgets('Chemistry Cards at $at', (t) async {
        final h = t.ensureSemantics();
        await _host(
          t,
          locale: locale,
          size,
          ChemistryCardsStage(
            level: IntensityLevel.icebreaker,
            prompt: _binary,
            roundLabel: 'Round 1',
            levelLabel: 'Icebreaker',
            counterpartyName: 'Bob',
            remainingInDeck: 4,
            onAnswer: (_) async => AnswerCommit.committed,
            reveal: () async => _same('a'),
            onNextRound: () {},
            onLeave: () {},
            onSafety: () {},
          ),
        );
        await _tapLabel(t, l.ccA11yFaceDown(1, 2));
        await _settle(t, 10);
        await _tapLabel(t, l.a11yOptionOf(1, 2, 'Mountains'));
        await _tapLabel(t, l.ccPassCard);
        await _expectRevealedWithStrip(t, 'CC $at', l);
        h.dispose();
        await t.binding.setSurfaceSize(null);
      });
    }
  }
}
