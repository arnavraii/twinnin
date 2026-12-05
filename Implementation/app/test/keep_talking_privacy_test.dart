/// The negative test rule 75 requires, plus its paired positive control.
///
/// Rule 75 permitted the branded copy to be rendered only once its domain state
/// existed, and named the condition that must then be proved:
///
///   *"A negative test proving the disclosed string cannot render for a private
///   Keep Talking result is required when those screens are built."*
///
/// This is that test. `buzzedOffDisclosedOutcome` — "You've been buzzed off." —
/// announces that the other person ended it. On Keep Talking, which is a private
/// mutual-consent decision, that would reveal which participant declined, on a
/// decision whose entire design is that nobody learns it (PL-30, rule 78).
///
/// **Why a source scan and not a widget assertion.** A widget test proves the
/// string is absent from the one tree it happens to pump. The risk here is a
/// future edit to any of these files, reached by a state this test did not think
/// to build — so the check is "the string is not referenced by this feature at
/// all", which no reachable state can defeat.
///
/// The PAIRED POSITIVE CONTROL (rule 74) is the other half and is not optional:
/// a feature that rendered no branded copy at all would satisfy the negative on
/// its own, and would look exactly like a correct implementation.
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twinnin/domain/game.dart';
import 'package:twinnin/features/play/session_outcome_screen.dart';
import 'package:twinnin/l10n/app_localizations.dart';

/// Every Dart file that could render a Keep Talking outcome: the play feature
/// and the chat feature, which is where a mutual outcome leads.
List<File> _outcomeSources() => [
  for (final dir in const ['lib/features/play', 'lib/features/chat'])
    ...Directory(dir)
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart')),
];

/// Source with comments removed.
///
/// The scan below is about what the CODE references. Without this, a file that
/// documents why it must never render the disclosed string fails the check for
/// saying so — and the only way to pass would be to delete the explanation,
/// which is the wrong thing to be forced into. Same reasoning as `strip_prose`
/// in `tests/ci/safety_never_paywalled.sh`.
String _code(File f) {
  final text = f.readAsStringSync();
  return text
      .replaceAll(RegExp(r'/\*.*?\*/', dotAll: true), '')
      .split('\n')
      .where((line) => !line.trimLeft().startsWith('//'))
      .join('\n');
}

Widget _wrap(Widget child) => MaterialApp(
  localizationsDelegates: L10n.localizationsDelegates,
  supportedLocales: L10n.supportedLocales,
  locale: const Locale('en', 'CA'),
  home: child,
);

void main() {
  group('the disclosed ending cannot reach a private decision', () {
    test('no outcome surface references buzzedOffDisclosedOutcome', () {
      final referencing = _outcomeSources()
          .where((f) => _code(f).contains('buzzedOffDisclosedOutcome'))
          .map((f) => f.path)
          .toList();

      expect(
        referencing,
        isEmpty,
        reason:
            'buzzedOffDisclosedOutcome is referenced by $referencing.\n'
            '\n'
            '"You\'ve been buzzed off." states that the OTHER person ended it. '
            'Keep Talking is a private mutual-consent decision: '
            'app.record_keep_talking returns one indistinguishable `closed` for '
            'they declined, both declined, the caller declined, and nobody has '
            'decided yet (rule 78). Rendering a disclosing sentence on that '
            'result would turn the UI into the side channel the whole design '
            'removes.\n'
            '\n'
            'The string may render only where disclosure is INTENDED — a state '
            'that does not exist yet.',
      );
    });

    testWidgets(
      'the closed outcome renders without it, and without punishment',
      (tester) async {
        await tester.pumpWidget(
          _wrap(
            SessionOutcomeScreen(
              counterpartyName: 'Bo',
              outcome: KeepTalkingOutcome.closed,
              onDecide: ({required bool keep}) async {},
              onOpenConnections: () {},
              onBackToPlay: () {},
            ),
          ),
        );

        expect(find.textContaining('buzzed off'), findsNothing);
        // Nor the positive copy: the two outcomes must not be confusable, and a
        // surface that showed both would be worse than either.
        expect(find.textContaining('Twinnin!'), findsNothing);
        // And the ending names NEITHER participant. A sentence that said who
        // would be the disclosure in different words.
        expect(find.textContaining('Bo'), findsNothing);
      },
    );

    testWidgets('the closed outcome is identical whoever declined', (
      tester,
    ) async {
      // There is only ONE `closed` value, so this is a test of the type as much
      // as of the widget: there is no parameter on this screen that could carry
      // who declined, and therefore nothing a future edit could branch on.
      final rendered = <String>[];
      for (var i = 0; i < 2; i++) {
        await tester.pumpWidget(
          _wrap(
            SessionOutcomeScreen(
              counterpartyName: i == 0 ? 'Bo' : 'Cy',
              outcome: KeepTalkingOutcome.closed,
              onDecide: ({required bool keep}) async {},
              onOpenConnections: () {},
              onBackToPlay: () {},
            ),
          ),
        );
        rendered.add(
          tester
              .widgetList<Text>(find.byType(Text))
              .map((t) => t.data ?? '')
              .join('|'),
        );
      }
      expect(
        rendered[0],
        rendered[1],
        reason:
            'the private non-mutual outcome must be identical regardless of who '
            'declined or whether both did, so no UI difference becomes a side '
            'channel (rule 75, PL-30)',
      );
    });
  });

  group('the paired positive control', () {
    // Without this, a feature that rendered NO branded copy would pass the
    // negative above and look like a correct implementation (rule 74).
    testWidgets('the mutual outcome DOES render the approved sentence', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          SessionOutcomeScreen(
            counterpartyName: 'Bo',
            outcome: KeepTalkingOutcome.mutual,
            onDecide: ({required bool keep}) async {},
            onOpenConnections: () {},
            onBackToPlay: () {},
          ),
        ),
      );
      expect(find.text("You're both Twinnin!"), findsOneWidget);
    });

    test('and it is reached from the server state alone', () {
      // The only switch in the file is over KeepTalkingOutcome, which is parsed
      // from the server's one word and has exactly two values. There is no
      // local condition — no "both looked positive", no count, no timer — that
      // could reach the mutual branch (rule 6).
      final source = File(
        'lib/features/play/session_outcome_screen.dart',
      ).readAsStringSync();
      expect(
        source.contains('KeepTalkingOutcome.mutual =>'),
        isTrue,
        reason: 'the mutual branch must be keyed on the server outcome',
      );
      for (final forbidden in const [
        'bothAnswered',
        'likedEachOther',
        'inferredMutual',
        'looksMutual',
      ]) {
        expect(
          source.contains(forbidden),
          isFalse,
          reason:
              'the mutual outcome must never be inferred client-side ($forbidden)',
        );
      }
    });
  });

  group('the decision discloses nothing while it is open', () {
    testWidgets('no waiting state and no progress indicator', (tester) async {
      await tester.pumpWidget(
        _wrap(
          SessionOutcomeScreen(
            counterpartyName: 'Bo',
            // Not decided. NOT a third outcome: it is the caller's own state.
            outcome: null,
            busy: true,
            onDecide: ({required bool keep}) async {},
            onOpenConnections: () {},
            onBackToPlay: () {},
          ),
        ),
      );

      // Rule 29: no progress indicator while waiting on another player, and no
      // "waiting for them to accept" on a private consent decision — its
      // duration leaks the answer.
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.byType(LinearProgressIndicator), findsNothing);
      // WAITING AND ACCEPTANCE language, which is what rule 29 forbids. Not
      // every mention of the other person: "They are not told either way" is
      // the reassurance that makes a private decision safe to answer honestly,
      // and the first version of this list banned it by accident.
      for (final leak in const [
        'Waiting',
        'waiting',
        'accept',
        'Accept',
        'has not decided',
        'yet to decide',
        'deciding',
      ]) {
        expect(
          find.textContaining(leak),
          findsNothing,
          reason:
              'the decision surface must say nothing about the other '
              'participant while it is open (rule 29)',
        );
      }
    });

    testWidgets('and it states that the answer is private', (tester) async {
      await tester.pumpWidget(
        _wrap(
          SessionOutcomeScreen(
            counterpartyName: 'Bo',
            outcome: null,
            onDecide: ({required bool keep}) async {},
            onOpenConnections: () {},
            onBackToPlay: () {},
          ),
        ),
      );
      // The paired control for the test above: silence about the counterparty
      // is correct, saying nothing at all about privacy is not. Fear of the
      // other person being told is what makes a private decision feel unsafe
      // to answer honestly.
      expect(find.textContaining('private'), findsOneWidget);
    });
  });
}
