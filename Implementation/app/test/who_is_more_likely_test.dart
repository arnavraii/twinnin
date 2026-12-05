/// Who Is More Likely — the semantics that are easy to get backwards.
///
/// The four axes and the shared-object invariant are covered structurally in
/// `renderer_distinction_test.dart`. What is covered here is the thing that
/// would be wrong *at runtime* while every structural test still passed: this
/// is the only game whose two options are the two PEOPLE, stored as keys that
/// are relative to whoever answered.
///
/// Get it backwards and the product celebrates disagreement, levels the beam on
/// agreement, and tells a screen-reader user the opposite of what happened —
/// silently, in the one place rule 24 says the treatment must never read as a
/// verdict.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:twinnin/domain/game.dart';

Reveal _r(String own, String other) =>
    Reveal(revealed: true, ownOptionKey: own, otherOptionKey: other);

void main() {
  group('agreement is inverted for Who Is More Likely', () {
    // The whole truth table, written out, because a single example would not
    // show that the inversion is symmetric.
    //
    // `self` and `counterparty` are relative to the ANSWERER, so two people
    // who named the same person necessarily answered with different keys.

    test('they both named Alice — agreement, from two different keys', () {
      // Alice says "me"; Bob says "the other one", meaning Alice.
      expect(
        _r('self', 'counterparty').agreedIn(GameType.whoIsMoreLikely),
        isTrue,
      );
    });

    test('they both named Bob — agreement, the mirror image', () {
      expect(
        _r('counterparty', 'self').agreedIn(GameType.whoIsMoreLikely),
        isTrue,
      );
    });

    test('each named themselves — disagreement, from identical keys', () {
      expect(_r('self', 'self').agreedIn(GameType.whoIsMoreLikely), isFalse);
    });

    test('each named the other — disagreement, and the level beam', () {
      // M4 §3.5's named case: "the right picture for two people who each named
      // the other". This is the row that produces the level beam, and it is
      // the row a naive key comparison would call a match.
      expect(
        _r('counterparty', 'counterparty').agreedIn(GameType.whoIsMoreLikely),
        isFalse,
      );
    });
  });

  group('the symmetric games are unchanged', () {
    // The inversion must be confined to one game. A regression that applied it
    // everywhere would be just as wrong and much louder.
    //
    // TEST CORRECTED 2026-11-11 (rule 58: the test was wrong, not the code).
    // This loop used to include `GameType.guessMe` and assert that two equal
    // keys with NO round role agree. M7 · G3 decision 2 makes Guess Me
    // agreement role-aware — "the prediction equals the subject's truthful
    // answer" — and a Guess Me reveal with no role now has no agreement at all
    // rather than falling back to pair-preference equality. The old assertion
    // encoded exactly the generic semantics that decision rules out, so Guess
    // Me is removed from this loop and gets its own, stronger truth table in
    // `guess_me_test.dart`, including the role-less case this used to pass.
    for (final game in [
      GameType.chemistryCards,
      GameType.wouldYouRather,
      GameType.redGreenFlag,
    ]) {
      test('${game.wire}: equal keys agree', () {
        expect(_r('a', 'a').agreedIn(game), isTrue);
        expect(_r('a', 'b').agreedIn(game), isFalse);
      });
    }
  });

  group('before the server releases it, there is no answer', () {
    test('an unrevealed round has no agreement, for any game', () {
      const pending = Reveal(
        revealed: false,
        ownOptionKey: 'self',
        otherOptionKey: null,
      );
      for (final game in GameType.values) {
        expect(pending.agreedIn(game), isNull, reason: game.wire);
      }
    });

    test('a revealed round missing a key is still null, never false', () {
      // Null and false are different answers: false would render a level beam
      // and announce "you chose differently" on the strength of a missing
      // field. The question has no answer yet, so none is given (rule 77's
      // shape: no evidence is not a zero).
      const half = Reveal(
        revealed: true,
        ownOptionKey: 'self',
        otherOptionKey: null,
      );
      expect(half.agreedIn(GameType.whoIsMoreLikely), isNull);
    });

    test('the counterparty key is the ONLY source of their side', () {
      // A reveal that has not happened carries no other field from which a
      // position could be derived — there is no timestamp, no "they answered"
      // flag and no progress value on this type. This asserts the absence,
      // because the absence is the privacy model (rule 29, CR-035 successor
      // decision 3).
      const pending = Reveal(
        revealed: false,
        ownOptionKey: 'self',
        otherOptionKey: null,
      );
      expect(pending.otherOptionKey, isNull);
      expect(pending.revealed, isFalse);
    });
  });
}
