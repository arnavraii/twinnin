/// Guess Me — the semantics that are easy to get backwards.
///
/// The four axes are covered structurally in `renderer_distinction_test.dart`.
/// What is covered here is what would be wrong *at runtime* while every
/// structural test still passed: this is the only game where the two stored
/// keys do not mean the same kind of thing. One is the **subject's truthful
/// answer**; the other is the **predictor's prediction of the subject**
/// (M7 · G3 decisions 1 and 2). Which is which comes from the server-assigned
/// round role, never from the client and never from the keys themselves.
///
/// Get it backwards and the product tells the subject that *they* guessed, or
/// reads a prediction as the predictor's own preference — the exact confusion
/// decision 3 exists to prevent.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:twinnin/domain/game.dart';

Reveal _r(RoundRole? role, String own, String other) => Reveal(
  revealed: true,
  ownOptionKey: own,
  otherOptionKey: other,
  role: role,
);

void main() {
  group('agreement is the accuracy of the prediction', () {
    test('predictor chose the subject\'s truthful option — accurate', () {
      expect(
        _r(RoundRole.predictor, 'tea', 'tea').agreedIn(GameType.guessMe),
        isTrue,
      );
    });

    test('predictor chose another option — inaccurate', () {
      expect(
        _r(RoundRole.predictor, 'coffee', 'tea').agreedIn(GameType.guessMe),
        isFalse,
      );
    });

    test('the subject sees the same outcome as the predictor', () {
      // The same round, read from the other chair: own and other swap, and so
      // does the role. The outcome must not.
      expect(
        _r(RoundRole.subject, 'tea', 'tea').agreedIn(GameType.guessMe),
        isTrue,
      );
      expect(
        _r(RoundRole.subject, 'tea', 'coffee').agreedIn(GameType.guessMe),
        isFalse,
      );
    });

    test('reversing who is the subject does not change the semantics', () {
      // Round n: Alice is the subject (tea), Bob predicts coffee.
      // Round n+1: Bob is the subject (tea), Alice predicts coffee.
      // Four views of two rounds; every one is an inaccurate prediction, and
      // in every one the truthful key is the SUBJECT's.
      final aliceAsSubject = _r(RoundRole.subject, 'tea', 'coffee');
      final bobAsPredictor = _r(RoundRole.predictor, 'coffee', 'tea');
      final bobAsSubject = _r(RoundRole.subject, 'tea', 'coffee');
      final aliceAsPredictor = _r(RoundRole.predictor, 'coffee', 'tea');
      for (final view in [
        aliceAsSubject,
        bobAsPredictor,
        bobAsSubject,
        aliceAsPredictor,
      ]) {
        expect(view.agreedIn(GameType.guessMe), isFalse);
        expect(view.subjectKey, 'tea');
        expect(view.predictionKey, 'coffee');
      }
    });

    test('a retry or a resume returns the same outcome', () {
      // The client holds no state that could change it: the outcome is a pure
      // function of what the server sent, so the same payload read twice —
      // which is what a reconnect is — cannot produce a second answer.
      Reveal read() => _r(RoundRole.predictor, 'coffee', 'tea');
      expect(
        read().agreedIn(GameType.guessMe),
        read().agreedIn(GameType.guessMe),
      );
      expect(read().subjectKey, read().subjectKey);
      expect(read().role, RoundRole.predictor);
    });
  });

  group('a key means what the role says it means', () {
    test('the subject\'s own key is the truthful answer', () {
      final r = _r(RoundRole.subject, 'mine', 'theirs');
      expect(r.subjectKey, 'mine');
      expect(r.predictionKey, 'theirs');
    });

    test(
      'the predictor\'s own key is the prediction, never their preference',
      () {
        // Decision 3: a prediction must not be readable as the predictor's own
        // answer. On this type the predictor's key is reachable as
        // `predictionKey` and is NOT what `subjectKey` returns.
        final r = _r(RoundRole.predictor, 'mine', 'theirs');
        expect(r.predictionKey, 'mine');
        expect(r.subjectKey, 'theirs');
        expect(r.subjectKey, isNot(r.ownOptionKey));
      },
    );
  });

  group('no role, no agreement', () {
    test('a Guess Me reveal with no role does not fall back to equality', () {
      // The case `who_is_more_likely_test.dart` used to assert as `true`.
      // Equal keys on a round nobody is the subject of is a different game's
      // statement ("you both chose the same"), so there is no answer — null,
      // never true and never false.
      expect(_r(null, 'a', 'a').agreedIn(GameType.guessMe), isNull);
      expect(_r(null, 'a', 'b').agreedIn(GameType.guessMe), isNull);
      expect(_r(null, 'a', 'a').subjectKey, isNull);
      expect(_r(null, 'a', 'a').predictionKey, isNull);
    });

    test('an unrecognised wire role is no role, never one of the two', () {
      expect(RoundRole.fromWire('subject'), RoundRole.subject);
      expect(RoundRole.fromWire('predictor'), RoundRole.predictor);
      expect(RoundRole.fromWire(null), isNull);
      expect(RoundRole.fromWire('observer'), isNull);
      expect(RoundRole.fromWire('Subject'), isNull);
      expect(RoundRole.fromWire(1), isNull);
    });

    test('a role does not leak into a symmetric game', () {
      // The paired control: the role-aware branch is confined to Guess Me. A
      // stray role on another game's reveal changes nothing.
      expect(
        _r(RoundRole.subject, 'a', 'a').agreedIn(GameType.wouldYouRather),
        isTrue,
      );
      expect(
        _r(
          RoundRole.predictor,
          'self',
          'self',
        ).agreedIn(GameType.whoIsMoreLikely),
        isFalse,
      );
    });
  });

  group('before the server releases it, there is nothing to read', () {
    test('the predictor cannot reach the subject\'s answer early', () {
      const pending = Reveal(
        revealed: false,
        ownOptionKey: 'coffee',
        otherOptionKey: null,
        role: RoundRole.predictor,
      );
      expect(pending.subjectKey, isNull);
      expect(pending.predictionKey, 'coffee');
      expect(pending.agreedIn(GameType.guessMe), isNull);
    });

    test('the subject cannot reach the prediction early', () {
      const pending = Reveal(
        revealed: false,
        ownOptionKey: 'tea',
        otherOptionKey: null,
        role: RoundRole.subject,
      );
      expect(pending.predictionKey, isNull);
      expect(pending.subjectKey, 'tea');
      expect(pending.agreedIn(GameType.guessMe), isNull);
    });

    test('the role is present before and after, so it discloses nothing', () {
      const before = Reveal(
        revealed: false,
        ownOptionKey: null,
        otherOptionKey: null,
        role: RoundRole.subject,
      );
      final after = _r(RoundRole.subject, 'tea', 'tea');
      expect(before.role, after.role);
    });
  });
}
