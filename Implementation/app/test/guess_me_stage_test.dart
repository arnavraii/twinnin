/// Guess Me — the renderer, played.
///
/// `guess_me_test.dart` covers the model's truth table and
/// `renderer_distinction_test.dart` covers the four axes structurally. What is
/// here is what only a running stage can show:
///
///   * the role is stated, and a round with no role is not played;
///   * placing a choice never commits it, by drag or by button;
///   * the drag is accepted exactly where the mirror shows a capture (rule 79);
///   * the accessible route reaches the same single answer call;
///   * different answers rest BESIDE one another, never one beneath the other
///     (M7 · G3 decision 5);
///   * nothing about the other participant is on the stage before the server
///     reveals it;
///   * reduced motion and large text keep the upper/lower relationship.
library;

import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twinnin/features/play/answer_commit.dart';
import 'package:twinnin/domain/game.dart';
import 'package:twinnin/features/play/guess_me/guess_me_stage.dart';
import 'package:twinnin/features/play/guess_me/mirror.dart';
import 'package:twinnin/features/play/stage/game_stage.dart';
import 'package:twinnin/l10n/app_localizations.dart';

const _tea = 'Option 1 of 2, Tea';
const _coffee = 'Option 2 of 2, Coffee';
const _commit = 'Leave it there';
const _undo = 'Take it back';
const _unavailable = 'Something on our side. Try again in a moment.';

RoundPrompt _prompt(
  RoundRole? role, {
  int round = 0,
  String first = 'Tea',
  String second = 'Coffee',
}) => RoundPrompt(
  roundIndex: round,
  sourceId: 's',
  sourceVersion: 1,
  locale: 'en-CA',
  promptText: 'First thing in the morning?',
  options: [
    PromptOption(key: 'a', label: first),
    PromptOption(key: 'b', label: second),
  ],
  role: role,
);

Reveal _revealed(RoundRole? role, String own, String other) => Reveal(
  revealed: true,
  ownOptionKey: own,
  otherOptionKey: other,
  role: role,
);

Future<void> _settle(WidgetTester tester, [int frames = 8]) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
}

Future<void> _host(
  WidgetTester tester, {
  required RoundPrompt prompt,
  Future<AnswerCommit> Function(String key)? onAnswer,
  Future<Reveal?> Function()? reveal,
  VoidCallback? onNextRound,
  bool reduced = false,
  double textScale = 1,
  Size size = const Size(420, 880),
}) async {
  // The surface IS the phone. `pumpWidget` forces its child to the test
  // surface, 800x600 by default, whatever a SizedBox inside it asks for — so
  // without this the stage was laid out landscape while MediaQuery described a
  // portrait phone, and a question about where something falls on the stage
  // was answered for a stage nobody will hold.
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MediaQuery(
      data: MediaQueryData(
        size: size,
        disableAnimations: reduced,
        textScaler: TextScaler.linear(textScale),
      ),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Localizations(
          locale: const Locale('en'),
          delegates: L10n.localizationsDelegates,
          child: SizedBox(
            width: size.width,
            height: size.height,
            child: GuessMeStage(
              level: IntensityLevel.icebreaker,
              prompt: prompt,
              roundLabel: 'Round ${prompt.roundIndex + 1}',
              levelLabel: 'Icebreaker',
              counterpartyName: 'Bob',
              onAnswer: onAnswer ?? (_) async => AnswerCommit.committed,
              reveal: reveal ?? () async => null,
              onNextRound: onNextRound ?? () {},
              onLeave: () {},
              onSafety: () {},
            ),
          ),
        ),
      ),
    ),
  );
  await _settle(tester);
}

/// Take the stage down and let the reveal poll's last timer run out, so a test
/// that ends while waiting does not leave one pending.
Future<void> _strike(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(milliseconds: 1300));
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
  if (root == null) return out;
  walk(root!);
  return out;
}

/// Every string on the stage, seen or heard.
List<String> _everything(WidgetTester tester) => [
  ..._labels(tester),
  for (final text in tester.widgetList<Text>(find.byType(Text)))
    if (text.data != null) text.data!,
];

MirrorState _mirror(WidgetTester tester) => tester
    .widgetList<CustomPaint>(find.byType(CustomPaint))
    .map((paint) => paint.painter)
    .whereType<MirrorPainter>()
    .single
    .state;

/// The axis, in global coordinates, recovered from the option slots rather
/// than from the renderer's own numbers: two options, so the axis is three
/// slot-heights below the top of the first.
double _axis(WidgetTester tester) {
  final slot = tester.getRect(find.bySemanticsLabel(RegExp(r'^Option 1 of 2')));
  return slot.top + slot.height * 3;
}

void main() {
  group('the role is read from the round and said', () {
    testWidgets('a predictor is told they are guessing', (t) async {
      final handle = t.ensureSemantics();
      await _host(t, prompt: _prompt(RoundRole.predictor));

      final labels = _labels(t);
      expect(labels, contains('Round 1. Icebreaker.'));
      expect(labels, contains('Leave'));
      expect(labels, contains('Safety'));
      expect(
        labels,
        contains(
          'You are guessing what Bob would say. '
          'Choose an option, then leave it there.',
        ),
      );
      expect(labels, containsAll([_tea, _coffee]));
      expect(
        find.text('What would Bob say? Carry your guess across the mirror.'),
        findsOneWidget,
      );
      handle.dispose();
    });

    testWidgets('a subject is told the round is about them', (t) async {
      final handle = t.ensureSemantics();
      await _host(t, prompt: _prompt(RoundRole.subject));

      expect(
        _labels(t),
        contains(
          'This one is about you. Bob is guessing your answer. '
          'Choose an option, then leave it there.',
        ),
      );
      expect(
        find.text('This one is about you. Set your answer on the glass.'),
        findsOneWidget,
      );
      handle.dispose();
    });

    testWidgets('a round with no role is not played', (t) async {
      // The renderer never picks a role. With none, the options are inert and
      // the stage says so, rather than guessing whose answer is the truth.
      final handle = t.ensureSemantics();
      final sent = <String>[];
      await _host(
        t,
        prompt: _prompt(null),
        onAnswer: (k) async {
          sent.add(k);
          return AnswerCommit.committed;
        },
      );

      expect(_labels(t), contains(_unavailable));
      await t.tap(find.bySemanticsLabel(_tea), warnIfMissed: false);
      await _settle(t, 3);
      expect(find.bySemanticsLabel(_commit), findsNothing);
      expect(sent, isEmpty);
      handle.dispose();
    });
  });

  group('placing is not committing', () {
    testWidgets('the accessible route places, undoes, and commits once', (
      t,
    ) async {
      final handle = t.ensureSemantics();
      final sent = <String>[];
      await _host(
        t,
        prompt: _prompt(RoundRole.predictor),
        onAnswer: (k) async {
          sent.add(k);
          return AnswerCommit.committed;
        },
        reveal: () async => _revealed(RoundRole.predictor, 'b', 'b'),
      );

      // Place. Nothing is sent, and the undo is offered beside the commit.
      await t.tap(find.bySemanticsLabel(_coffee));
      await _settle(t, 3);
      expect(sent, isEmpty);
      expect(_labels(t), contains('$_coffee, chosen'));
      expect(_labels(t), contains("Your guess is on Bob's side."));
      expect(find.bySemanticsLabel(_commit), findsOneWidget);
      expect(find.bySemanticsLabel(_undo), findsOneWidget);

      // Take it back. Still nothing sent, and nothing left to commit.
      await t.tap(find.bySemanticsLabel(_undo));
      await _settle(t, 3);
      expect(sent, isEmpty);
      expect(find.bySemanticsLabel(_commit), findsNothing);
      expect(_labels(t), contains(_coffee));

      // Place the other one, then change to this one, then commit: the key
      // sent is the one resting on the mirror at the commit.
      await t.tap(find.bySemanticsLabel(_tea));
      await _settle(t, 3);
      await t.tap(find.bySemanticsLabel(_coffee));
      await _settle(t, 3);
      expect(sent, isEmpty);

      // Two presses before a frame: the second finds a commit in flight.
      await t.tap(find.bySemanticsLabel(_commit));
      await t.tap(find.bySemanticsLabel(_commit), warnIfMissed: false);
      await _settle(t);
      expect(sent, ['b']);
      handle.dispose();
    });

    testWidgets('a refused answer stays placed and can still be taken back', (
      t,
    ) async {
      final handle = t.ensureSemantics();
      await _host(
        t,
        prompt: _prompt(RoundRole.subject),
        onAnswer: (_) async => AnswerCommit.failed,
      );

      await t.tap(find.bySemanticsLabel(_tea));
      await _settle(t, 3);
      await t.tap(find.bySemanticsLabel(_commit));
      await _settle(t, 4);

      // Not waiting: the mirror does not pretend the answer was kept.
      expect(find.bySemanticsLabel(_commit), findsOneWidget);
      expect(_labels(t), contains('Your answer is on the glass.'));
      await t.tap(find.bySemanticsLabel(_undo));
      await _settle(t, 3);
      expect(find.bySemanticsLabel(_commit), findsNothing);
      handle.dispose();
    });
  });

  group("a send that did not go through is the stage's own business", () {
    testWidgets('it says so, and offers the same choice again', (t) async {
      // FOUND ON A DEVICE. The answer came back refused, the stage returned the
      // choice to merely placed, and the only explanation went to a notice in
      // the Play lobby — a screen nobody is on while they are playing. What the
      // player saw was their own commit quietly undoing itself.
      var sends = 0;
      final handle = t.ensureSemantics();
      await _host(
        t,
        prompt: _prompt(RoundRole.subject),
        onAnswer: (_) async {
          sends++;
          return sends == 1 ? AnswerCommit.failed : AnswerCommit.committed;
        },
      );

      await t.tap(find.bySemanticsLabel(_tea));
      await _settle(t, 3);
      await t.tap(find.bySemanticsLabel(_commit));
      await _settle(t, 6);

      // One node, not two: the two lines are read as a single announcement,
      // because a screen reader interrupting itself between "that didn't go
      // through" and "your choice is still where you put it" would deliver the
      // alarming half on its own.
      expect(
        _labels(t).where(
          (l) =>
              l.contains("That didn't go through.") &&
              l.contains('Your choice is still where you put it.'),
        ),
        hasLength(1),
        reason: 'nothing was taken away, and the stage says which part failed',
      );

      // The recovery re-sends THE SAME option. A retry that could put down a
      // different one would be the client choosing the answer (rule 6).
      await t.tap(find.bySemanticsLabel('Try again'));
      await _settle(t, 8);
      expect(sends, 2);
      expect(
        _labels(t),
        contains('Your answer is on the glass. Waiting for Bob.'),
        reason: 'the second send committed, so the stage moved on',
      );
      expect(find.bySemanticsLabel('Try again'), findsNothing);
      await _strike(t);
      handle.dispose();
    });

    testWidgets('an answer the server already holds reconciles FORWARD', (
      t,
    ) async {
      // `locked` means the server has an answer from this participant for this
      // round. Asking them to answer again would be asking them to re-decide
      // something already decided, so the stage moves to waiting on what the
      // server holds.
      final handle = t.ensureSemantics();
      await _host(
        t,
        prompt: _prompt(RoundRole.subject),
        onAnswer: (_) async => AnswerCommit.locked,
      );

      await t.tap(find.bySemanticsLabel(_tea));
      await _settle(t, 3);
      await t.tap(find.bySemanticsLabel(_commit));
      await _settle(t, 8);

      expect(
        _labels(t),
        contains('Your answer is on the glass. Waiting for Bob.'),
      );
      expect(find.bySemanticsLabel('Try again'), findsNothing);
      expect(_labels(t).where((l) => l.contains("go through")), isEmpty);
      await _strike(t);
      handle.dispose();
    });

    testWidgets('a refusal the server stands behind offers no retry', (
      t,
    ) async {
      // Reached, and refused on its own terms. Offering an action that would be
      // refused identically is worse than offering none.
      final handle = t.ensureSemantics();
      await _host(
        t,
        prompt: _prompt(RoundRole.subject),
        onAnswer: (_) async => AnswerCommit.refused,
      );

      await t.tap(find.bySemanticsLabel(_tea));
      await _settle(t, 3);
      await t.tap(find.bySemanticsLabel(_commit));
      await _settle(t, 6);

      expect(
        _labels(t).where((l) => l.contains("That didn't go through.")),
        hasLength(1),
      );
      expect(find.bySemanticsLabel('Try again'), findsNothing);
      handle.dispose();
    });
  });

  group('the capture shown is the capture accepted (rule 79)', () {
    // Two options. A guess is captured once its centre reaches the axis, 2.5
    // slot-heights below the first option; a truthful answer once it reaches
    // the glass band, 1.5 slot-heights below it.
    for (final (role, slots) in [
      (RoundRole.predictor, 2.5),
      (RoundRole.subject, 1.5),
    ]) {
      testWidgets('${role.name}: just short returns, just past is placed', (
        t,
      ) async {
        final handle = t.ensureSemantics();
        final sent = <String>[];
        await _host(
          t,
          prompt: _prompt(role),
          onAnswer: (k) async {
            sent.add(k);
            return AnswerCommit.committed;
          },
        );
        final slot = t.getRect(find.bySemanticsLabel(_tea));
        final distance = slot.height * slots;

        // Just short. The mirror shows no capture, and the release is refused.
        var finger = await t.startGesture(slot.center);
        await finger.moveBy(const Offset(0, 30));
        await finger.moveBy(Offset(0, distance - 30 - 8));
        await t.pump();
        expect(_mirror(t).flare, 0);
        expect(_mirror(t).travel[0], greaterThan(0));
        await finger.up();
        await _settle(t, 3);
        expect(find.bySemanticsLabel(_commit), findsNothing);
        expect(_mirror(t).travel[0], 0);

        // Just past. The mirror shows the capture, and the release is kept.
        finger = await t.startGesture(slot.center);
        await finger.moveBy(const Offset(0, 30));
        await finger.moveBy(Offset(0, distance - 30 + 8));
        await t.pump();
        expect(_mirror(t).flare, greaterThan(0));
        await finger.up();
        await _settle(t, 3);
        expect(find.bySemanticsLabel(_commit), findsOneWidget);
        expect(_labels(t), contains('$_tea, chosen'));
        expect(_mirror(t).travel[0], 1);

        // And a drag, like a tap, has sent nothing.
        expect(sent, isEmpty);
        handle.dispose();
      });
    }

    testWidgets('the carry is downward only', (t) async {
      final handle = t.ensureSemantics();
      await _host(t, prompt: _prompt(RoundRole.predictor));
      final slot = t.getRect(find.bySemanticsLabel(_coffee));

      final finger = await t.startGesture(slot.center);
      await finger.moveBy(const Offset(0, -30));
      await finger.moveBy(const Offset(0, -120));
      await t.pump();
      expect(_mirror(t).travel[1], 0);
      expect(_mirror(t).flare, 0);
      await finger.up();
      await _settle(t, 3);
      expect(find.bySemanticsLabel(_commit), findsNothing);
      handle.dispose();
    });
  });

  group('the geography follows the role', () {
    testWidgets('a guess rests across the axis', (t) async {
      final handle = t.ensureSemantics();
      await _host(t, prompt: _prompt(RoundRole.predictor));
      final axis = _axis(t);
      expect(t.getCenter(find.text('Coffee')).dy, lessThan(axis));

      await t.tap(find.bySemanticsLabel(_coffee));
      await _settle(t, 3);
      expect(t.getCenter(find.text('Coffee')).dy, greaterThan(axis));
      // The one not chosen stays on the lit side.
      expect(t.getCenter(find.text('Tea')).dy, lessThan(axis));
      expect(_mirror(t).across, isTrue);
      handle.dispose();
    });

    testWidgets('a truthful answer rests on the glass and does not cross', (
      t,
    ) async {
      final handle = t.ensureSemantics();
      await _host(t, prompt: _prompt(RoundRole.subject));
      final axis = _axis(t);
      final before = t.getCenter(find.text('Tea')).dy;

      await t.tap(find.bySemanticsLabel(_tea));
      await _settle(t, 3);
      final after = t.getCenter(find.text('Tea')).dy;
      expect(after, greaterThan(before));
      expect(after, lessThan(axis));
      expect(_mirror(t).across, isFalse);
      handle.dispose();
    });

    // FOUND ON A DEVICE, not by a test. The first Android frame had the pool
    // centred in the band the shared stage reserves for the prompt: an empty,
    // brightly lit stretch of stage, with the options below it in the falloff.
    // Every relationship this file asserted was true and the composition was
    // still wrong, because none of them asked where the light was. "Local
    // region lit" (M7 · G3 decision 4) means lit where the participant's
    // options ARE.
    for (final size in const [Size(420, 880), Size(412, 915), Size(360, 640)]) {
      testWidgets('the pool falls on the options, above the axis '
          '(${size.width.toInt()}x${size.height.toInt()})', (t) async {
        final handle = t.ensureSemantics();
        await _host(t, prompt: _prompt(RoundRole.predictor), size: size);
        final stage = t.widget<GameStage>(find.byType(GameStage));
        final pool = stage.lightFrom.alongSize(size);
        final first = t.getRect(find.bySemanticsLabel(_tea));
        final last = t.getRect(find.bySemanticsLabel(_coffee));
        expect(pool.dx, closeTo(size.width / 2, 0.5));
        expect(pool.dy, greaterThanOrEqualTo(first.top));
        expect(pool.dy, lessThanOrEqualTo(last.bottom));
        expect(pool.dy, lessThan(_axis(t)));
        handle.dispose();
      });
    }

    // FOUND ON A DEVICE, not by a test. The presence cue was placed from the
    // bottom of the screen, and so is the footer: on the first full capture
    // run "Next question" was drawn through the figure's neck, and at 180%
    // text across its head. Nothing here asked where the figure stood, because
    // a painted path has no widget to find. So the outline is asked of the
    // painter's own path, built from the band this stage actually measured.
    for (final size in const [Size(420, 880), Size(412, 915), Size(360, 640)]) {
      testWidgets('the figure stands between the resting guess and the footer '
          '(${size.width.toInt()}x${size.height.toInt()})', (t) async {
        final handle = t.ensureSemantics();
        await _host(
          t,
          prompt: _prompt(RoundRole.predictor),
          reveal: () async => _revealed(RoundRole.predictor, 'a', 'b'),
          size: size,
        );
        await t.tap(find.bySemanticsLabel(_tea));
        await _settle(t, 3);

        Rect clearOf(String control) {
          final geometry = MirrorGeometry(_mirror(t).band!, 2);
          final rect = t.getRect(find.bySemanticsLabel(control));
          // The head is above the control, whole.
          expect(geometry.head.bottom, lessThanOrEqualTo(rect.top));
          // And below where a guess rests, whole.
          expect(
            geometry.head.top,
            greaterThanOrEqualTo(geometry.lineY + geometry.farDepth),
          );
          // The painted outline agrees with the geometry it was built from.
          final figure = MirrorPainter.figure(geometry, size);
          expect(figure.contains(geometry.head.center), isTrue);
          return rect;
        }

        clearOf(_commit);
        clearOf(_undo);

        await t.tap(find.bySemanticsLabel(_commit));
        await _settle(t, 12);
        final next = clearOf('Next question');
        // The control that is centred lies on the figure's body.
        final geometry = MirrorGeometry(_mirror(t).band!, 2);
        expect(
          MirrorPainter.figure(geometry, size).contains(next.center),
          isTrue,
        );
        handle.dispose();
      });
    }

    testWidgets('the options are stacked, never side by side', (t) async {
      // Would You Rather is left and right. This is above and below.
      await _host(t, prompt: _prompt(RoundRole.predictor));
      final tea = t.getCenter(find.text('Tea'));
      final coffee = t.getCenter(find.text('Coffee'));
      expect(tea.dx, closeTo(coffee.dx, 0.5));
      expect(coffee.dy, greaterThan(tea.dy));
    });
  });

  group('before the server reveals, the far side says nothing', () {
    testWidgets('an unrevealed payload cannot light their side', (t) async {
      // Hostile on purpose: a payload that is NOT revealed but carries the
      // other key. The stage must read `revealed`, not the key's presence.
      final handle = t.ensureSemantics();
      await _host(
        t,
        prompt: _prompt(RoundRole.predictor),
        reveal: () async => const Reveal(
          revealed: false,
          ownOptionKey: 'b',
          otherOptionKey: 'a',
          role: RoundRole.predictor,
        ),
      );

      await t.tap(find.bySemanticsLabel(_coffee));
      await _settle(t, 3);
      await t.tap(find.bySemanticsLabel(_commit));
      await _settle(t, 4);

      const waiting = "Your guess is on Bob's side. Waiting for Bob.";
      final first = _labels(t);
      expect(first, contains(waiting));
      expect(_mirror(t).backlight, 0);
      expect(find.byKey(const Key('guess-me-theirs')), findsNothing);
      expect(find.text("Bob's answer"), findsNothing);

      // Several polls later it is the same stage, word for word.
      await t.pump(const Duration(milliseconds: 1300));
      await t.pump(const Duration(milliseconds: 1300));
      expect(_labels(t), first);
      expect(_mirror(t).backlight, 0);
      // No control is offered while waiting, and nothing counts the wait.
      expect(find.bySemanticsLabel(_commit), findsNothing);
      expect(find.bySemanticsLabel(_undo), findsNothing);

      await _strike(t);
      handle.dispose();
    });

    testWidgets('the waiting subject is told nothing about the guess', (
      t,
    ) async {
      final handle = t.ensureSemantics();
      await _host(t, prompt: _prompt(RoundRole.subject));

      await t.tap(find.bySemanticsLabel(_tea));
      await _settle(t, 3);
      await t.tap(find.bySemanticsLabel(_commit));
      await _settle(t, 4);

      expect(
        _labels(t),
        contains('Your answer is on the glass. Waiting for Bob.'),
      );
      expect(_mirror(t).backlight, 0);
      expect(find.text("Bob's guess"), findsNothing);
      await _strike(t);
      handle.dispose();
    });

    testWidgets('a reveal with a different role produces no outcome', (
      t,
    ) async {
      // The round was dealt as a prediction; the reveal says nothing about
      // roles. Equal keys are NOT read as "the same" — there is no outcome.
      final handle = t.ensureSemantics();
      await _host(
        t,
        prompt: _prompt(RoundRole.predictor),
        reveal: () async => _revealed(null, 'a', 'a'),
      );

      await t.tap(find.bySemanticsLabel(_tea));
      await _settle(t, 3);
      await t.tap(find.bySemanticsLabel(_commit));
      await _settle(t, 12);

      expect(_labels(t), contains(_unavailable));
      expect(_mirror(t).backlight, 0);
      expect(find.byKey(const Key('guess-me-theirs')), findsNothing);
      expect(
        find.text("Your guess and Bob's answer are the same."),
        findsNothing,
      );
      handle.dispose();
    });
  });

  group('different answers rest beside one another', () {
    Future<void> play(
      WidgetTester t,
      RoundRole role, {
      required String own,
      required String other,
      bool reduced = false,
      double textScale = 1,
      String first = 'Tea',
      String second = 'Coffee',
    }) async {
      await _host(
        t,
        prompt: _prompt(role, first: first, second: second),
        reveal: () async => _revealed(role, own, other),
        reduced: reduced,
        textScale: textScale,
      );
      final label = own == 'a' ? first : second;
      final index = own == 'a' ? 1 : 2;
      await t.tap(find.bySemanticsLabel('Option $index of 2, $label'));
      await _settle(t, 3);
      await t.tap(find.bySemanticsLabel(_commit));
      await _settle(t, 12);
    }

    void expectBeside(WidgetTester t) {
      final own = t.getRect(find.byKey(const Key('guess-me-own')));
      final theirs = t.getRect(find.byKey(const Key('guess-me-theirs')));
      // One baseline. Beside, on the trailing side. Never beneath.
      expect(theirs.top, closeTo(own.top, 0.5));
      expect(theirs.left, greaterThanOrEqualTo(own.right));
      expect(theirs.top, lessThan(own.bottom));
      // Equal type, equal ink: neither answer is the emphasised one.
      final a = t.widget<Text>(find.byKey(const Key('guess-me-own'))).style!;
      final b = t.widget<Text>(find.byKey(const Key('guess-me-theirs'))).style!;
      expect(a.fontSize, b.fontSize);
      expect(a.fontWeight, b.fontWeight);
      expect(a.color, b.color);
    }

    testWidgets('as the predictor', (t) async {
      final handle = t.ensureSemantics();
      await play(t, RoundRole.predictor, own: 'b', other: 'a');

      expectBeside(t);
      expect(
        find.text('You guessed one thing. Bob chose another.'),
        findsOneWidget,
      );
      expect(_labels(t), contains('You guessed Coffee. Bob chose Tea.'));
      expect(find.text('Your guess'), findsOneWidget);
      expect(find.text("Bob's answer"), findsOneWidget);
      // The pair is on their side of the axis: the guess crossed.
      expect(
        t.getRect(find.byKey(const Key('guess-me-own'))).top,
        greaterThan(t.getRect(find.text('Your guess')).top),
      );
      expect(_mirror(t).backlight, 1);
      expect(find.bySemanticsLabel('Next question'), findsOneWidget);
      // The options are no longer offered as choices.
      expect(find.bySemanticsLabel(_tea), findsNothing);
      handle.dispose();
    });

    testWidgets('as the subject — the same sentence from the other chair', (
      t,
    ) async {
      final handle = t.ensureSemantics();
      await play(t, RoundRole.subject, own: 'a', other: 'b');

      expectBeside(t);
      expect(
        find.text('Bob guessed one thing. You chose another.'),
        findsOneWidget,
      );
      expect(_labels(t), contains('You chose Tea. Bob guessed Coffee.'));
      expect(find.text('Your answer'), findsOneWidget);
      expect(find.text("Bob's guess"), findsOneWidget);
      handle.dispose();
    });

    testWidgets('no outcome is worded as a failure', (t) async {
      final handle = t.ensureSemantics();
      for (final role in RoundRole.values) {
        await play(
          t,
          role,
          own: role == RoundRole.predictor ? 'b' : 'a',
          other: role == RoundRole.predictor ? 'a' : 'b',
        );
        final said = _everything(t).join(' ').toLowerCase();
        for (final grading in [
          'wrong',
          'incorrect',
          'correct',
          'missed',
          'mistake',
          'sorry',
          'fail',
          'score',
          'point',
          '✗',
          '✘',
        ]) {
          expect(
            said.contains(grading),
            isFalse,
            reason: '${role.name} outcome is graded: $grading',
          );
        }
        await t.pumpWidget(const SizedBox());
      }
      handle.dispose();
    });

    testWidgets('under reduced motion', (t) async {
      final handle = t.ensureSemantics();
      await play(t, RoundRole.predictor, own: 'b', other: 'a', reduced: true);
      expectBeside(t);
      // The sentence is the reveal (rule 37).
      expect(
        find.text('You guessed one thing. Bob chose another.'),
        findsOneWidget,
      );
      handle.dispose();
    });

    testWidgets('at 180% text, with options at the authoring budget', (
      t,
    ) async {
      // 32 characters is the Guess Me option budget. Nothing may overflow,
      // and the two answers must still share a top edge.
      final handle = t.ensureSemantics();
      await play(
        t,
        RoundRole.subject,
        own: 'a',
        other: 'b',
        textScale: 1.8,
        first: 'A long walk somewhere quiet, late',
        second: 'Staying in with the lights down',
      );
      expectBeside(t);
      expect(t.takeException(), isNull);
      handle.dispose();
    });
  });

  group('the same answer becomes one answer', () {
    testWidgets('as the predictor', (t) async {
      final handle = t.ensureSemantics();
      await _host(
        t,
        prompt: _prompt(RoundRole.predictor),
        reveal: () async => _revealed(RoundRole.predictor, 'a', 'a'),
      );
      await t.tap(find.bySemanticsLabel(_tea));
      await _settle(t, 3);
      await t.tap(find.bySemanticsLabel(_commit));
      await _settle(t, 12);

      expect(
        find.text("Your guess and Bob's answer are the same."),
        findsOneWidget,
      );
      expect(_labels(t), contains('You guessed Tea. Bob chose the same.'));
      // One label on the mirror, where the guess was resting.
      expect(find.text('Tea'), findsOneWidget);
      expect(find.text('Coffee'), findsNothing);
      expect(find.byKey(const Key('guess-me-own')), findsNothing);
      expect(find.byKey(const Key('guess-me-theirs')), findsNothing);
      expect(_mirror(t).backlight, 1);
      handle.dispose();
    });

    testWidgets('as the subject', (t) async {
      final handle = t.ensureSemantics();
      await _host(
        t,
        prompt: _prompt(RoundRole.subject),
        reveal: () async => _revealed(RoundRole.subject, 'b', 'b'),
      );
      await t.tap(find.bySemanticsLabel(_coffee));
      await _settle(t, 3);
      await t.tap(find.bySemanticsLabel(_commit));
      await _settle(t, 12);

      expect(
        find.text("Bob's guess and your answer are the same."),
        findsOneWidget,
      );
      expect(_labels(t), contains('You chose Coffee. Bob guessed the same.'));
      expect(find.text('Coffee'), findsOneWidget);
      handle.dispose();
    });
  });

  group('reduced motion keeps the relationship and drops the travel', () {
    testWidgets('a placed guess is simply across the axis', (t) async {
      final handle = t.ensureSemantics();
      await _host(t, prompt: _prompt(RoundRole.predictor), reduced: true);
      final axis = _axis(t);

      await t.tap(find.bySemanticsLabel(_coffee));
      // One frame, no time: it is there, it did not travel there.
      await t.pump();
      expect(_mirror(t).travel[1], 1);
      expect(t.getCenter(find.text('Coffee')).dy, greaterThan(axis));
      expect(_labels(t), contains("Your guess is on Bob's side."));
      handle.dispose();
    });
  });

  group('the next round', () {
    testWidgets('a new round returns every option above the line', (t) async {
      final handle = t.ensureSemantics();
      var advanced = 0;
      await _host(
        t,
        prompt: _prompt(RoundRole.predictor),
        reveal: () async => _revealed(RoundRole.predictor, 'a', 'b'),
        onNextRound: () => advanced++,
      );
      await t.tap(find.bySemanticsLabel(_tea));
      await _settle(t, 3);
      await t.tap(find.bySemanticsLabel(_commit));
      await _settle(t, 12);
      await t.tap(find.bySemanticsLabel('Next question'));
      await _settle(t, 4);
      expect(advanced, 1);

      // The server deals the next round with the roles reversed.
      await _host(t, prompt: _prompt(RoundRole.subject, round: 1));
      final axis = _axis(t);
      expect(_mirror(t).travel, [0, 0]);
      expect(_mirror(t).backlight, 0);
      expect(_mirror(t).across, isFalse);
      expect(t.getCenter(find.text('Tea')).dy, lessThan(axis));
      expect(t.getCenter(find.text('Coffee')).dy, lessThan(axis));
      expect(
        _labels(t),
        contains(
          'This one is about you. Bob is guessing your answer. '
          'Choose an option, then leave it there.',
        ),
      );
      handle.dispose();
    });
  });
}
