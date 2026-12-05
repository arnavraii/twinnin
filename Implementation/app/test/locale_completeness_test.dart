/// locale_completeness_test.dart — rule 9, made mechanical.
///
/// **A surface is not complete until it is complete in every required locale**, and French
/// is MVP rather than deferrable. The failure mode this guards is silent: `gen-l10n` falls
/// back to the template when a key is missing, so an untranslated string renders in English
/// to a French user and nothing anywhere reports it. It looks finished.
///
/// **THIS IS A RATCHET, NOT A PASS.** There is a real backlog — recorded below — and this
/// test does not pretend otherwise. What it refuses is GROWTH: new English copy may not be
/// added without its French counterpart, so the gap can only shrink.
///
/// **It is deliberately not fixed by this test's author.** Rule 9 forbids shipping machine
/// translation, and translating 150 strings without review would be exactly that wearing a
/// different hat. The backlog belongs to the fr-CA human tone review that M8 already
/// carries; this test makes its size impossible to lose track of.
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  /// The gap as measured when this test was written (M9-A, 2026-11-15).
  ///
  /// It is a CEILING. Lowering it as strings are translated is the point; raising it
  /// requires a deliberate edit and an explanation, which is the conversation that would
  /// otherwise never happen.
  //
  // LOWERED 150 -> 0 (M11-D, 2026-11-19): every key now has French under the product owner's
  // editorial approval (l10n/fr-review/ledger.json). Zero is the ceiling from here on: new English
  // copy needs its approved French in the same change.
  const recordedBacklog = 0;

  test('French has no NEW gaps, and the backlog does not grow', () {
    final en = _keys('lib/l10n/app_en.arb');
    final fr = _keys('lib/l10n/app_fr.arb');
    final missing = en.difference(fr).toList()..sort();

    expect(
      missing.length,
      lessThanOrEqualTo(recordedBacklog),
      reason:
          'English copy was added without French. A surface is not complete '
          'until it is complete in every required locale (rule 9), and '
          'gen-l10n will silently serve English to a French user. '
          'Missing: ${missing.take(12).join(", ")}',
    );
  });

  test('M9-A date planning is complete in French', () {
    // THE MILESTONE'S OWN COPY, held to the rule in full. The backlog above is
    // inherited; this is not.
    final en = _keys('lib/l10n/app_en.arb');
    final fr = _keys('lib/l10n/app_fr.arb');
    final dateKeys = en
        .where(
          (k) => k.startsWith('date') || k.startsWith('connectionPlanDate'),
        )
        .toList();

    expect(dateKeys, isNotEmpty, reason: 'the keys should exist at all');
    for (final key in dateKeys) {
      expect(
        fr,
        contains(key),
        reason: '$key has no French. M9-A copy is authored in both locales.',
      );
    }
  });

  test('the cross-border notice gives no legal advice, in either locale', () {
    // FDD A5 IS A CONSTRAINT ON THE WORDS THEMSELVES. The notice may state that
    // travel documents are required; it may not advise on admissibility,
    // eligibility to enter, or whether a particular person can cross. This
    // checks the copy rather than trusting that nobody will "improve" it later.
    for (final file in ['lib/l10n/app_en.arb', 'lib/l10n/app_fr.arb']) {
      final arb =
          jsonDecode(File(file).readAsStringSync()) as Map<String, dynamic>;
      final notice = (arb['dateCrossBorderNotice'] as String).toLowerCase();

      for (final forbidden in [
        'allowed to enter',
        'admissible',
        'will be able to',
        'you can cross',
        'eligible to enter',
        'vous pourrez',
        'sera admis',
        'autorisé à entrer',
      ]) {
        expect(
          notice.contains(forbidden),
          isFalse,
          reason:
              '$file states or implies admissibility. The notice says travel '
              'documents are required and nothing about whether this person '
              'may cross (FDD A5).',
        );
      }
    }
  });
}

Set<String> _keys(String path) {
  final arb = jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;
  return arb.keys.where((k) => !k.startsWith('@')).toSet();
}
