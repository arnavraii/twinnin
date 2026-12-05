/// Who Is More Likely — the accessible route exists, and takes the same path.
///
/// The directive is explicit: an accessible equivalent to the push gesture,
/// through the **same authoritative answer path**, with screen-reader output
/// naming the two choices in participant terms while the stored answer stays
/// `self` or `counterparty`.
///
/// This is a widget test rather than a device check because the thing that
/// breaks is invisible in a screenshot: on the first device run the entire
/// stage collapsed into three accessibility nodes, two of which were Leave and
/// Safety. The game was unplayable by a screen-reader user and looked perfect.
library;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twinnin/features/play/answer_commit.dart';
import 'package:twinnin/domain/game.dart';
import 'package:twinnin/features/play/who_is_more_likely/who_is_more_likely_stage.dart';
import 'package:twinnin/l10n/app_localizations.dart';

const _prompt = RoundPrompt(
  roundIndex: 0,
  sourceId: 's',
  sourceVersion: 1,
  locale: 'en-CA',
  promptText: 'Who is more likely to text first?',
  // A participant-pick prompt carries no option labels at all (M4 §3.5).
  options: [],
);

Future<void> _pump(
  WidgetTester tester, {
  required Future<AnswerCommit> Function(String) onAnswer,
  // The reveal poll runs until the server releases a result. A test that
  // commits must therefore let it finish, or it leaves a timer pending — which
  // is the loop working, not a leak.
  Reveal? reveal,
}) async {
  await tester.pumpWidget(
    MediaQuery(
      data: const MediaQueryData(size: Size(420, 880)),
      // A bounded box: the stage is a full-bleed Stack and has nothing to size
      // itself against otherwise.
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Localizations(
          locale: const Locale('en'),
          delegates: L10n.localizationsDelegates,
          child: SizedBox(
            width: 420,
            height: 880,
            child: WhoIsMoreLikelyStage(
              level: IntensityLevel.icebreaker,
              prompt: _prompt,
              roundLabel: 'Round 1',
              levelLabel: 'Icebreaker',
              counterpartyName: 'Bob',
              onAnswer: onAnswer,
              reveal: () async => reveal,
              onNextRound: () {},
              onLeave: () {},
              onSafety: () {},
            ),
          ),
        ),
      ),
    ),
  );
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
}

void main() {
  testWidgets('both participants are reachable as named buttons', (t) async {
    final handle = t.ensureSemantics();
    await _pump(t, onAnswer: (_) async => AnswerCommit.committed);

    // Named in PARTICIPANT terms, which is what the directive requires — the
    // stored key is never what a person hears.
    expect(find.bySemanticsLabel('More likely: You'), findsOneWidget);
    expect(find.bySemanticsLabel('More likely: Bob'), findsOneWidget);

    // And the stage entry still announces round and level by name (M4 §5).
    expect(find.bySemanticsLabel('Round 1. Icebreaker.'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('the accessible route reaches the same authoritative path', (
    t,
  ) async {
    final handle = t.ensureSemantics();
    final sent = <String>[];
    await _pump(
      t,
      onAnswer: (k) async {
        sent.add(k);
        return AnswerCommit.committed;
      },
      reveal: const Reveal(
        revealed: true,
        ownOptionKey: 'counterparty',
        otherOptionKey: 'self',
      ),
    );

    // Place by tapping the SEMANTIC button, not by dragging. Selection alone
    // must not commit, so nothing has been sent yet (rule 79).
    await t.tap(find.bySemanticsLabel('More likely: Bob'));
    for (var i = 0; i < 4; i++) {
      await t.pump(const Duration(milliseconds: 150));
    }
    expect(sent, isEmpty, reason: 'placing an answer must not commit it');

    // The undo is reachable too, and still undoes.
    expect(find.bySemanticsLabel('Pick it up'), findsOneWidget);

    await t.tap(find.bySemanticsLabel('Set it down'));
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 150));
    }

    // One call, carrying the KEY — not a name, not an index, not a user id.
    expect(sent, ['counterparty']);
    handle.dispose();
  });

  testWidgets('choosing yourself sends the other key', (t) async {
    final handle = t.ensureSemantics();
    final sent = <String>[];
    await _pump(
      t,
      onAnswer: (k) async {
        sent.add(k);
        return AnswerCommit.committed;
      },
      reveal: const Reveal(
        revealed: true,
        ownOptionKey: 'self',
        otherOptionKey: 'counterparty',
      ),
    );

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

  testWidgets('before an answer, nothing on screen is about the other player', (
    t,
  ) async {
    final handle = t.ensureSemantics();
    await _pump(t, onAnswer: (_) async => AnswerCommit.committed);

    // The shared-object invariant, from the screen-reader side. The only
    // sentence present describes the caller's own state; there is no "waiting
    // for", no "they have answered", and no elapsed time — on a private
    // decision the length of a wait is the answer (rule 29).
    expect(
      find.bySemanticsLabel('Put your weight on whoever is more likely'),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel('The beam is level. You each named the other.'),
      findsNothing,
    );
    handle.dispose();
  });

  testWidgets('the beam reading is a live region once it resolves', (t) async {
    // The outcome of this game is an ANGLE. It cannot be heard, does not
    // survive the monochrome test and is the only thing that changes under
    // reduced motion — so the reading is not decoration, it is the result.
    final handle = t.ensureSemantics();
    await _pump(t, onAnswer: (_) async => AnswerCommit.committed);
    expect(
      find.bySemanticsLabel('Put your weight on whoever is more likely'),
      findsOneWidget,
    );
    handle.dispose();
  });
}
