/// photoguard_removed_test.dart — CR-073 (product owner, 2026-12-05): PhotoGuard is REMOVED from the app.
///
/// Replaces `photo_screening_test.dart` (deleted with the feature, rule 58). It keeps the removal from silently
/// reverting: no on-device model, no TFLite runtime, no screening code, no warning strings, and the upload sends no
/// client-side screening signal — moderation is the server's (publication policy, reports, admin review).
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'no TFLite runtime, image decoder or integration_test package is a dependency',
    () {
      final pubspec = File('pubspec.yaml').readAsStringSync();
      expect(pubspec, isNot(contains('tflite_flutter:')));
      expect(RegExp(r'^\s+image:', multiLine: true).hasMatch(pubspec), isFalse);
      expect(pubspec, isNot(contains('integration_test:')));
      expect(
        pubspec,
        isNot(contains('.tflite')),
        reason: 'no model asset is bundled',
      );
    },
  );

  test('no model file ships and no screening code remains', () {
    expect(Directory('assets/models').existsSync(), isFalse);
    final offenders = <String>[];
    for (final f in Directory(
      'lib',
    ).listSync(recursive: true).whereType<File>()) {
      if (!f.path.endsWith('.dart') || f.path.contains('l10n')) continue;
      final src = f.readAsStringSync();
      for (final needle in [
        'tflite',
        'PhotoScreening',
        'HeldPhotoNote',
        'hold_for_review',
        'photoCheck',
      ]) {
        if (src.contains(needle)) offenders.add('${f.path}: $needle');
      }
    }
    expect(offenders, isEmpty);
  });

  test(
    'POSITIVE CONTROL: the scan reads real source (the upload path is there)',
    () {
      final profile = File('lib/domain/profile.dart').readAsStringSync();
      expect(profile, contains("'media-confirm'"));
      expect(
        profile,
        contains("body: {'media_id': mediaId}"),
        reason:
            'the confirmation carries the id alone — no client screening signal',
      );
    },
  );

  test('the PhotoGuard warning strings are gone from both locales', () {
    for (final arb in ['lib/l10n/app_en.arb', 'lib/l10n/app_fr.arb']) {
      expect(
        File(arb).readAsStringSync(),
        isNot(contains('"photoCheck')),
        reason: arb,
      );
    }
  });
}
