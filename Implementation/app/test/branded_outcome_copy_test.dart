/// The two approved branded outcome strings — catalogued, not yet rendered.
///
/// The M6 final approval added them to the string catalogue and was explicit
/// about the sequencing: *"Do not create screens early solely to insert this
/// copy. Bind each string to its correct domain state and implement it when
/// that state enters the active milestone."*
///
/// So this file does not test a screen. It tests that there **is** no screen —
/// that both keys exist, carry the approved wording, and are referenced by
/// nothing. The moment a widget references one, this test fails and whoever
/// made that change has to come back and satisfy the conditions below, which
/// are the whole reason the copy is gated:
///
///   * `twinninMutualOutcome` may render **only** when the authoritative server
///     result says the outcome is mutual. Never because two local states happen
///     to look positive (rule 6).
///   * `buzzedOffDisclosedOutcome` may render **only** where disclosure is
///     intended. **Never for Keep Talking or any other private mutual-consent
///     decision**, where showing it would reveal which participant declined.
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twinnin/l10n/app_localizations.dart';

/// Every Dart file under `lib/`, so "is this referenced anywhere" is a question
/// about the whole client rather than about the files someone remembered.
///
/// `lib/l10n/` is excluded: it is generated from the ARB and necessarily
/// contains a getter per key. Counting the catalogue as a usage would make this
/// check impossible to pass, which is a good way to end up deleting it.
List<File> _clientSources() => Directory('lib')
    .listSync(recursive: true)
    .whereType<File>()
    .where((f) => f.path.endsWith('.dart'))
    // By path SEGMENT, so this does not depend on the separator the platform
    // happens to use. Matching on a string with a backslash in it is how this
    // line got written wrong twice.
    .where((f) => !f.uri.pathSegments.contains('l10n'))
    .toList();

/// Source with comments removed, for the "is it rendered" scans.
///
/// Added at M8-B. `session_outcome_screen.dart` DOCUMENTS why it must never
/// render the disclosed string; without this, saying so failed the guard, and
/// the only way to pass would have been to delete the explanation. The guard is
/// about what the code references. Same reasoning as `strip_prose` in
/// `tests/ci/safety_never_paywalled.sh`.
String _code(File f) => f
    .readAsStringSync()
    .replaceAll(RegExp(r'/\*.*?\*/', dotAll: true), '')
    .split('\n')
    .where((line) => !line.trimLeft().startsWith('//'))
    .join('\n');

void main() {
  final arb =
      jsonDecode(File('lib/l10n/app_en.arb').readAsStringSync())
          as Map<String, dynamic>;

  group('the approved branded copy is catalogued exactly', () {
    test('the mutual outcome carries the approved wording', () {
      expect(arb['twinninMutualOutcome'], "You're both Twinnin!");
    });

    test('the disclosed ending carries the approved wording', () {
      expect(arb['buzzedOffDisclosedOutcome'], "You've been buzzed off.");
    });

    // CR-034. The approval that added this copy wrote it with a leading ✨ and
    // ⚡; rule 29 forbids emoji in the UI, and the conflict was resolved by
    // separating copy from artwork. The marks live on as drawn brand artwork,
    // never as a pictograph inside a string — so this scans the codepoints
    // rather than trusting the two literals above, which someone could edit
    // back while "restoring the approved copy".
    for (final key in ['twinninMutualOutcome', 'buzzedOffDisclosedOutcome']) {
      test('$key carries no pictograph', () {
        final value = arb[key] as String;
        final offenders = value.runes
            .where(_isPictograph)
            .map(
              (r) => 'U+${r.toRadixString(16).toUpperCase().padLeft(4, '0')}',
            );
        expect(
          offenders,
          isEmpty,
          reason:
              '$key now contains $offenders.\n'
              'Rule 29 permits no emoji in UI copy. The sparkle and spark '
              'concepts are approved as brand ARTWORK beside the sentence '
              '(CR-034), never as a platform-font glyph inside it — and the '
              'artwork is never the sole carrier of meaning, so the sentence '
              'must read correctly with no mark at all.',
        );
      });
    }

    test('both reach the generated localizations', () async {
      late L10n l10n;
      await _withL10n((value) => l10n = value);
      expect(l10n.twinninMutualOutcome, contains('Twinnin'));
      expect(l10n.buzzedOffDisclosedOutcome, contains('buzzed off'));
    });

    test('the product name is never translated', () {
      // The brand is not a word to localise. Any fr-CA authoring of the
      // surrounding sentence keeps "Twinnin" intact.
      final fr = File('lib/l10n/app_fr.arb').readAsStringSync();
      if (fr.contains('twinninMutualOutcome')) {
        final decoded = jsonDecode(fr) as Map<String, dynamic>;
        expect(
          decoded['twinninMutualOutcome'],
          contains('Twinnin'),
          reason: 'the brand name is never machine-translated (rule 9)',
        );
      }
      // Absent today, deliberately: the fr-CA wording needs human review for
      // tone rather than literal translation, and machine translation is never
      // shipped. The gap is visible in l10n-untranslated.json.
    });
  });

  group('the mutual outcome is rendered in exactly one place', () {
    // The PAIRED CONTROL for the change above (rule 74): "referenced by
    // nothing" became "referenced by exactly one file", not "unchecked". A
    // second render site is how a sentence bound to an authoritative state ends
    // up beside one that is not.
    test('twinninMutualOutcome is referenced by one file only', () {
      final referencing = _clientSources()
          .where((f) => _code(f).contains('twinninMutualOutcome'))
          .map((f) => f.uri.pathSegments.last)
          .toList();
      expect(referencing, ['session_outcome_screen.dart']);
    });
  });

  group('the disclosed ending is still rendered by nothing', () {
    // CHANGED AT M8-B, AND WHY (rule 58 — a test changes only with its reason
    // written in the file).
    //
    // Until M8-B this asserted that BOTH keys were referenced by no widget. It
    // was right: the copy was approved at M6 with the explicit instruction not
    // to build a screen early to use it, and neither domain state existed in
    // the client.
    //
    // The product owner authorized M8-B and instructed that the positive
    // outcome screen be implemented now that the authoritative `mutual` state
    // exists. `twinninMutualOutcome` is therefore rendered, by
    // `lib/features/play/session_outcome_screen.dart` and nowhere else — and
    // the conditions this guard listed are satisfied there rather than waived:
    //
    //   * it is reached ONLY from the server's KeepTalkingOutcome.mutual, which
    //     is parsed from one word and has two values. No local inference can
    //     reach it (rule 6).
    //   * the required NEGATIVE TEST exists:
    //     `test/keep_talking_privacy_test.dart` proves the disclosed string
    //     cannot render for a private Keep Talking result, that the `closed`
    //     surface is identical whoever declined, and that nothing about the
    //     other participant appears while the decision is open. It carries its
    //     own paired positive control (rule 74).
    //   * the fr-CA wording around it is AUTHORED, never machine-translated,
    //     and is recorded as pending human review for tone.
    //
    // `buzzedOffDisclosedOutcome` is UNCHANGED and still guarded. Its condition
    // was never a milestone: it may render only where disclosure is intended,
    // and no such state exists. Keeping this half is the point — the guard that
    // mattered is the one on the string that could disclose something.
    for (final key in ['buzzedOffDisclosedOutcome']) {
      test('$key is referenced by no widget', () {
        final referencing = _clientSources()
            .where((f) => _code(f).contains(key))
            .map((f) => f.path)
            .toList();

        expect(
          referencing,
          isEmpty,
          reason:
              '$key is now rendered by $referencing.\n'
              '\n'
              'That is allowed only once the approved screen and state exist. '
              'Before removing this guard, satisfy the conditions the copy was '
              'approved under:\n'
              '  * twinninMutualOutcome — may show ONLY on an authoritative '
              'server result of mutual. Never inferred client-side from two '
              'local positives.\n'
              '  * buzzedOffDisclosedOutcome — may show ONLY where disclosure '
              'is intended. NEVER for Keep Talking or any private '
              'mutual-consent decision, where it would reveal who declined. '
              'The private non-mutual outcome keeps identical copy, animation, '
              'timing and notification regardless of who declined or whether '
              'both did.\n'
              '  * add the negative test proving the second cannot render for a '
              'private Keep Talking result.\n'
              '  * author the fr-CA wording by human review first (rule 9).',
        );
      });
    }
  });
}

/// The Unicode blocks an emoji can come from. Deliberately a codepoint test
/// rather than a list of the two glyphs we happen to know about: the rule is
/// about pictographs in copy, not about ✨ and ⚡ specifically.
bool _isPictograph(int r) =>
    (r >= 0x2190 && r <= 0x2BFF) || // arrows, misc technical, dingbats, symbols
    (r >= 0x1F000 && r <= 0x1FAFF) || // emoji, pictographs, supplemental
    (r >= 0xFE00 && r <= 0xFE0F) || // variation selectors (emoji presentation)
    r == 0x200D || // zero-width joiner, which builds compound emoji
    (r >= 0x1F1E6 && r <= 0x1F1FF); // regional indicators (flags)

Future<void> _withL10n(void Function(L10n) capture) async {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  await binding.runAsync(() async {
    final delegate = L10n.delegate;
    capture(await delegate.load(const Locale('en', 'CA')));
  });
}
