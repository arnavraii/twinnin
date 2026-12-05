/// Renderer-owned shipping copy lives in the localization bundle.
///
/// Rule 9: three locales ship, French is MVP and not deferrable, and a surface is
/// not complete until it is complete in every required locale. A string typed
/// into a widget is a surface that can never be complete — it has no key, so it
/// cannot be translated, and it does not appear in `l10n-untranslated.json`,
/// which means nothing ever reports it as missing.
///
/// That is the failure this test exists for: not a visible bug, but a silent
/// absence. The renderers were built with English literals and the gap was only
/// visible by reading the source.
///
/// **An untranslated string is recorded, never invented.** The French copy for
/// these keys is deliberately absent and listed as pending human review, because
/// machine translation is prohibited (rules 9 and 39) and tone in fr-CA is a
/// review question rather than a lookup.
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _code(String path) => const LineSplitter()
    .convert(File(path).readAsStringSync())
    .where(
      (line) =>
          !line.trimLeft().startsWith('//') && !line.trimLeft().startsWith('*'),
    )
    .join('\n');

const _renderers = [
  'lib/features/play/chemistry_cards/chemistry_cards_stage.dart',
  'lib/features/play/would_you_rather/would_you_rather_stage.dart',
  'lib/features/play/who_is_more_likely/who_is_more_likely_stage.dart',
  'lib/features/play/guess_me/guess_me_stage.dart',
  'lib/features/play/stage/game_stage.dart',
];

void main() {
  test('no renderer carries shipping copy as a literal', () {
    // The exact strings that WERE literals. Each is now a key; a regression
    // would put one of them back.
    const wasHardcoded = [
      'Tap a side, or swipe across',
      'Lock it in when you are sure',
      'Lock it in',
      'Choose again',
      'Next question',
      'Both answers',
      'You both chose the same side',
      'You chose differently',
      'Tap the cards to turn them',
      'Choose a card',
      'Drag it up into the light',
      'Let go in the light',
      'Pass card',
      'Next card',
      'You both chose the same card',
      'Still thinking',
      'Waiting for',
      'Leave',
      'Safety',
    ];

    for (final path in _renderers) {
      final source = _code(path);
      for (final copy in wasHardcoded) {
        expect(
          source.contains("'$copy"),
          isFalse,
          reason: '$path carries "$copy" as a literal rather than a key',
        );
      }
    }
  });

  // CORRECTED (M11-D, 2026-11-19; rule 58 — why this test changed). It asserted that
  // every renderer key was STILL pending in fr-CA, which was true until the
  // product owner's editorial approval put reviewed French on all of them. Its own
  // failure message already allowed the other honest state ("neither translated
  // nor recorded as pending"); the code did not. A key now passes if it is pending
  // OR translated WITH a ledger approval — never merely present, so French that
  // nobody approved still fails here (and CI's fr-review job checks the exact
  // English + French pair against that approval).
  test(
    'every renderer key is pending in fr-CA, or translated with an approval',
    () {
      final pending =
          jsonDecode(File('l10n-untranslated.json').readAsStringSync())
              as Map<String, dynamic>;
      final fr = (pending['fr'] as List<dynamic>? ?? const []).cast<String>();
      final arb =
          jsonDecode(File('lib/l10n/app_fr.arb').readAsStringSync())
              as Map<String, dynamic>;
      final ledger =
          jsonDecode(File('../l10n/fr-review/ledger.json').readAsStringSync())
              as Map<String, dynamic>;
      final approved = (ledger['entries'] as Map<String, dynamic>? ?? const {});

      // Not machine-translated, and not quietly missing either: every one of these
      // is either on the list a human reviewer works from, or approved.
      for (final key in [
        'wyrTapOrSwipe',
        'wyrLockWhenSure',
        'wyrSameSide',
        'gameChoseDifferently',
        'gameWaitingFor',
        'gameStillThinking',
        'ccPassCard',
        'ccSameCard',
        'gameLeave',
        'gameSafety',
        // G5. Its own verbs, because a shared verb is how two renderers start
        // sharing an interaction (rule 79).
        'wimlSetItDown',
        'wimlPickItUp',
        'wimlBeamLevel',
        'wimlBeamTipped',
        'wimlA11yChoose',
        // G3. Every Guess Me key: the role sentences, the placement and waiting
        // lines, the captions, both outcomes from both chairs, the two verbs and
        // every announcement. None is authored in fr-CA; all are on the list.
        'guessMeCarryAcross',
        'guessMeSetOnGlass',
        'guessMeGuessPlaced',
        'guessMeAnswerPlaced',
        'guessMeGuessWaiting',
        'guessMeAnswerWaiting',
        'guessMeYourGuess',
        'guessMeTheirAnswer',
        'guessMeYourAnswer',
        'guessMeTheirGuess',
        'guessMeSameAsPredictor',
        'guessMeDifferentAsPredictor',
        'guessMeSameAsSubject',
        'guessMeDifferentAsSubject',
        'guessMeLeaveItThere',
        'guessMeTakeItBack',
        'guessMeA11yRolePredictor',
        'guessMeA11yRoleSubject',
        'guessMeA11yGuessPlaced',
        'guessMeA11yAnswerPlaced',
        'guessMeA11ySamePredictor',
        'guessMeA11yDifferentPredictor',
        'guessMeA11ySameSubject',
        'guessMeA11yDifferentSubject',
      ]) {
        final translatedAndApproved =
            (arb[key] as String? ?? '').isNotEmpty &&
            approved.containsKey('app:$key');
        expect(
          fr.contains(key) || translatedAndApproved,
          isTrue,
          reason:
              '$key is neither translated-with-approval nor recorded as pending',
        );
      }
    },
  );

  test('Guess Me carries no sentence as a literal at all', () {
    // The older renderers are checked against the strings that WERE literals.
    // This one never had any, so the check is stronger: outside its imports, no
    // quoted string in the stage contains a space. Its only literals are two
    // widget keys.
    final source = _code('lib/features/play/guess_me/guess_me_stage.dart')
        .split('\n')
        .where((line) => !line.trimLeft().startsWith('import '))
        .join('\n');
    final sentence = RegExp(r"'[^'\n]*\s[^'\n]*'");
    expect(
      sentence.allMatches(source).map((m) => m.group(0)).toList(),
      isEmpty,
    );
    expect(source.contains('L10n.of(context)'), isTrue);
  });

  test('the screen-reader announcements are keyed, not concatenated', () {
    // These are the strings a screen-reader user HEARS, so they matter at least
    // as much as the visible ones — and they were the last English literals in
    // the renderers. Each outcome is now one key with placeholders rather than a
    // sentence assembled from fragments, because a fragment cannot be given
    // correct grammar in another language.
    for (final path in _renderers) {
      final source = _code(path);
      for (final fragment in [
        "'You matched'",
        "'You chose differently'",
        "' chose '",
        "'Answer locked",
        "'Still waiting for",
      ]) {
        expect(
          source.contains(fragment),
          isFalse,
          reason: '$path builds an announcement from fragments: $fragment',
        );
      }
      expect(source.contains('announceBeat('), isTrue, reason: path);
    }
  });
}
