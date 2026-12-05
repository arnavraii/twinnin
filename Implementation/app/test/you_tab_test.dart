/// CR-063 (approved 2026-11-27): rule 64 is amended for ONE place. The combined account-status banner may appear
/// on the person's OWN You tab and nowhere else — never on a profile, a card, Discover, a match or a connection.
/// This test pins that structurally: the banner's copy keys and its palette are referenced by exactly one source
/// file, so a second use cannot appear without this test failing and a new CR being written.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  final sources = Directory('lib')
      .listSync(recursive: true)
      .whereType<File>()
      .where(
        (f) =>
            f.path.endsWith('.dart') &&
            !f.path.contains(
              '${Platform.pathSeparator}l10n${Platform.pathSeparator}',
            ),
      )
      .toList();

  List<String> users(String needle) => [
    for (final f in sources)
      if (f.readAsStringSync().contains(needle)) f.path.replaceAll('\\', '/'),
  ];

  test('the account-status banner copy is used ONLY by the You tab', () {
    for (final key in [
      'youStatusPartial',
      'youStatusSetup',
      'youStatusLabel',
    ]) {
      expect(users('l10n.$key'), [
        'lib/features/account/verification_status_screen.dart',
      ], reason: key);
    }
  });

  test(
    'the You-tab palette is used ONLY by the You tab (and defined in the tokens)',
    () {
      expect(users('YouPalette.')..sort(), [
        'lib/features/account/verification_status_screen.dart',
      ]);
    },
  );

  test(
    'POSITIVE CONTROL: the scan reads real sources (the You tab does use the banner)',
    () {
      expect(
        File(
          'lib/features/account/verification_status_screen.dart',
        ).readAsStringSync().contains('l10n.youStatusPartial'),
        isTrue,
      );
      expect(sources.length, greaterThan(50));
    },
  );
}
