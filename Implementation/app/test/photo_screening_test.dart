// CR-068 — on-device PhotoGuard is ADVISORY. These tests drive the REAL ProfileController and PhotosScreen with a fake
// screener (the model itself is measured on the emulator by integration_test/photoguard_test.dart):
//   * a flagged photo is HELD and NOT uploaded until the person decides; "Use this photo" uploads it (to human review,
//     like every photo); "Choose another" drops it — nothing was uploaded — and opens the picker again;
//   * `clear` and `unavailable` upload straight away: a check that cannot run never blocks;
//   * the screen shows the neutral note in place of "Add a photo", with both choices;
//   * the runtime is imported by exactly one file, and nothing sends a score anywhere (rule 6, rule 50).
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twinnin/domain/photo_screening.dart';
import 'package:twinnin/domain/profile.dart';
import 'package:twinnin/domain/result.dart';
import 'package:twinnin/features/onboarding/photos_screen.dart';
import 'package:twinnin/features/onboarding/profile_controller.dart';
import 'package:twinnin/l10n/app_localizations.dart';

class _Screen implements PhotoScreening {
  _Screen(this.outcome);
  PhotoScreenOutcome outcome;
  int calls = 0;
  @override
  Future<PhotoScreenOutcome> screen(List<int> bytes) async {
    calls++;
    return outcome;
  }
}

class _Client implements ProfileClient {
  int picks = 0;
  final uploads = <PickedPhoto>[];

  @override
  Future<PickedPhoto?> choosePhoto() async {
    picks++;
    return PickedPhoto(bytes: [picks, 1, 2], contentType: 'image/jpeg');
  }

  // Rule 58 (2026-12-04): the fake follows the client's interface — `uploadPhoto` gained `replaces` and the
  // controller now reads its own photos through `photoBoard()`. What these tests assert is unchanged.
  final replaced = <String?>[];

  @override
  Future<Result<String>> uploadPhoto(
    PickedPhoto photo, {
    String? replaces,
  }) async {
    uploads.add(photo);
    replaced.add(replaces);
    return Result.ok('m${uploads.length}');
  }

  @override
  Future<Result<List<ProfilePhoto>>> photos({String? userId}) async =>
      Result.ok(const []);

  @override
  Future<Result<OwnPhotoBoard>> photoBoard() async =>
      const Result.ok(OwnPhotoBoard(photos: []));

  @override
  Future<Result<ProfileReadiness>> readiness() async => Result.ok(
    const ProfileReadiness(
      hasProfile: true,
      interestCount: 3,
      approvedMedia: 0,
      pendingMedia: 1,
      hasLocation: false,
      isComplete: false,
    ),
  );

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnsupportedError('the controller must not call this here');
}

Future<void> _pump(WidgetTester t, Widget child) async {
  t.view.physicalSize = const Size(420, 1400);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MediaQuery(
      data: const MediaQueryData(size: Size(420, 1400)),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Localizations(
          locale: const Locale('en'),
          delegates: L10n.localizationsDelegates,
          child: child,
        ),
      ),
    ),
  );
}

void main() {
  group('the controller', () {
    test('a flagged photo is HELD, not uploaded', () async {
      final client = _Client();
      final c = ProfileController(
        client: client,
        screening: _Screen(PhotoScreenOutcome.mayNotMeetRules),
      );
      await c.addPhoto();
      expect(
        client.uploads,
        isEmpty,
        reason: 'nothing leaves the phone before the person decides',
      );
      expect(c.heldPhoto, isNotNull);
      expect(c.busy, isFalse);
    });

    test(
      '"Use this photo" uploads the held photo — to human review, like every photo',
      () async {
        final client = _Client();
        final c = ProfileController(
          client: client,
          screening: _Screen(PhotoScreenOutcome.mayNotMeetRules),
        );
        await c.addPhoto();
        final held = c.heldPhoto;
        await c.useHeldPhoto();
        expect(client.uploads, [held]);
        expect(c.heldPhoto, isNull);
      },
    );

    test(
      '"Choose another" drops the held photo (never uploaded) and opens the picker again',
      () async {
        final client = _Client();
        final screen = _Screen(PhotoScreenOutcome.mayNotMeetRules);
        final c = ProfileController(client: client, screening: screen);
        await c.addPhoto();
        screen.outcome = PhotoScreenOutcome.clear;
        await c.chooseAnotherPhoto();
        expect(client.picks, 2);
        expect(
          client.uploads.single.bytes.first,
          2,
          reason: 'only the SECOND photo was uploaded',
        );
        expect(c.heldPhoto, isNull);
      },
    );

    test(
      'clear and unavailable upload straight away — a check that cannot run never blocks',
      () async {
        for (final outcome in [
          PhotoScreenOutcome.clear,
          PhotoScreenOutcome.unavailable,
        ]) {
          final client = _Client();
          final c = ProfileController(
            client: client,
            screening: _Screen(outcome),
          );
          await c.addPhoto();
          expect(client.uploads, hasLength(1), reason: outcome.name);
          expect(c.heldPhoto, isNull);
        }
      },
    );

    test(
      'POSITIVE CONTROL: with no screener (desktop, tests) every photo goes to review as before',
      () async {
        final client = _Client();
        final c = ProfileController(client: client);
        await c.addPhoto();
        expect(client.uploads, hasLength(1));
      },
    );
  });

  group('the screen', () {
    testWidgets(
      'a held photo shows the neutral note and both choices, in place of "Add a photo"',
      (t) async {
        var another = 0, use = 0;
        await _pump(
          t,
          PhotosScreen(
            photos: const [],
            onAdd: () {},
            onRemove: (_) {},
            onDone: () {},
            heldPhoto: const [1, 2, 3],
            onChooseAnother: () => another++,
            onUseHeld: () => use++,
          ),
        );
        expect(
          find.text('This photo might not meet our photo guidelines'),
          findsOneWidget,
        );
        expect(
          find.textContaining('a person reviews every photo'),
          findsOneWidget,
        );
        expect(find.text('Add a photo'), findsNothing);
        await t.tap(find.text('Choose another photo'));
        await t.tap(find.text('Use this photo'));
        expect((another, use), (1, 1));
      },
    );

    testWidgets(
      'POSITIVE CONTROL: with nothing held, "Add a photo" is there and the note is not',
      (t) async {
        await _pump(
          t,
          PhotosScreen(
            photos: const [],
            onAdd: () {},
            onRemove: (_) {},
            onDone: () {},
          ),
        );
        expect(
          find.text('This photo might not meet our photo guidelines'),
          findsNothing,
        );
        expect(find.text('Add a photo'), findsOneWidget);
      },
    );
  });

  test(
    'the runtime is imported by EXACTLY ONE file, and no score reaches the network layer',
    () {
      final importers = <String>[];
      for (final f in Directory(
        'lib',
      ).listSync(recursive: true).whereType<File>()) {
        if (!f.path.endsWith('.dart')) continue;
        final src = f.readAsStringSync();
        if (src.contains('package:tflite_flutter/'))
          importers.add(f.path.replaceAll(r'\', '/'));
        if (f.path.replaceAll(r'\', '/').endsWith('lib/domain/profile.dart')) {
          expect(
            src.contains('photo_screening'),
            isFalse,
            reason: 'the upload path never sees the advisory result',
          );
        }
      }
      expect(importers, ['lib/domain/tflite_photo_screening.dart']);
    },
  );
}
