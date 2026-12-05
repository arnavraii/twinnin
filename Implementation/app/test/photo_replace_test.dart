/// photo_replace_test.dart — non-blocking photo onboarding and REPLACE (owner, 2026-12-04).
///
/// What the app must do (the server's half — one-transaction swap, nothing inherited, approved-only visibility — is
/// suite 600 and the hosted `profile_media_e2e.py`):
///   * ONBOARDING (owner, 2026-12-04, "remove photo review friction"): after an upload the photo is shown large with
///     "Photo added", Replace Photo and a gold Continue — no review status, no review captions, and nothing that says
///     the photo is visible; continuing does not wait for a moderator;
///   * MY PHOTOS (editing from You) keeps the accurate states: waiting ("Only you can see this photo until it's
///     approved."), approved, not approved;
///   * Replace uses the same picker (no on-device check: CR-073); a CANCEL changes nothing; a FAILED upload keeps the original
///     and says so; a success sends `replaces` and shows the new photo;
///   * repeated taps start ONE operation;
///   * an approved photo is not offered Replace; a not-approved one is.
library;

import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twinnin/domain/profile.dart';
import 'package:twinnin/domain/result.dart';
import 'package:twinnin/features/onboarding/photos_screen.dart';
import 'package:twinnin/features/onboarding/profile_controller.dart';
import 'package:twinnin/l10n/app_localizations.dart';

/// A synthetic server: the board follows what was uploaded and replaced.
class _Server implements ProfileClient {
  final live = <ProfilePhoto>[];
  final rejected = <NotApprovedPhoto>[];
  final uploads = <String?>[]; // the `replaces` each upload carried
  int picks = 0;
  bool cancelPick = false;
  bool failUpload = false;
  Completer<PickedPhoto?>? slowPick;

  @override
  Future<PickedPhoto?> choosePhoto() async {
    picks++;
    if (slowPick != null) return slowPick!.future;
    if (cancelPick) return null;
    return PickedPhoto(bytes: [picks], contentType: 'image/jpeg');
  }

  @override
  Future<Result<String>> uploadPhoto(
    PickedPhoto photo, {
    String? replaces,
  }) async {
    uploads.add(replaces);
    if (failUpload) {
      return const Result.failure(
        DomainFailure(kind: FailureKind.unavailable, code: 'upload_failed'),
      );
    }
    final id = 'm${uploads.length}';
    if (replaces != null) {
      final i = live.indexWhere((p) => p.id == replaces);
      final slot = i >= 0 ? live[i].slot : live.length;
      live.removeWhere((p) => p.id == replaces);
      rejected.removeWhere((r) => r.id == replaces);
      live.add(
        ProfilePhoto(
          id: id,
          slot: slot,
          url: 'https://example.invalid/$id',
          state: MediaState.pendingReview,
        ),
      );
    } else {
      live.add(
        ProfilePhoto(
          id: id,
          slot: live.length,
          url: 'https://example.invalid/$id',
          state: MediaState.pendingReview,
        ),
      );
    }
    return Result.ok(id);
  }

  @override
  Future<Result<OwnPhotoBoard>> photoBoard() async =>
      Result.ok(OwnPhotoBoard(photos: [...live], notApproved: [...rejected]));

  // Rule 58 (2026-12-04): moving on from photos now loads the story's answers too.
  @override
  Future<Result<PromptBoard>> promptBoard() async =>
      const Result.ok(PromptBoard(maximum: 3, questions: [], answers: []));

  @override
  Future<Result<ProfileReadiness>> readiness() async => Result.ok(
    ProfileReadiness(
      hasProfile: true,
      interestCount: 3,
      approvedMedia: live.where((p) => p.state == MediaState.approved).length,
      pendingMedia: live
          .where((p) => p.state == MediaState.pendingReview)
          .length,
      hasLocation: false,
      isComplete: false,
      // CR-075 (rule 58): the server's minimums, as the real endpoint sends them.
      requirements: ProfileRequirements(
        photosCounted: live.length,
        photosApproved: live
            .where((p) => p.state == MediaState.approved)
            .length,
        answers: 0,
        minPhotos: 6,
        minAnswers: 3,
        onboardingMet: false,
        discoverMet: false,
      ),
    ),
  );

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnsupportedError('not used here');
}

ProfilePhoto _photo(String id, MediaState state, {int slot = 0}) =>
    ProfilePhoto(
      id: id,
      slot: slot,
      url: 'https://example.invalid/$id',
      state: state,
    );

Future<void> _pump(WidgetTester t, Widget child) async {
  t.view.physicalSize = const Size(420, 2000);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MediaQuery(
      data: const MediaQueryData(size: Size(420, 2000)),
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
    test(
      'upload -> the new photo is featured and waiting; Continue moves on WITHOUT a review',
      () async {
        final s = _Server();
        final c = ProfileController(client: s);
        await c.refresh();
        expect(c.step, ProfileStep.photos);
        await c.addPhoto();
        expect(c.featuredId, 'm1');
        expect(c.photos.single.state, MediaState.pendingReview);
        // Rule 58, CR-075 (2026-12-05): one photo is no longer enough — the step holds at six. Waiting photos COUNT
        // (no review is needed to move on, which is what this test protects), and the screen never jumps ahead.
        expect(
          c.step,
          ProfileStep.photos,
          reason: 'the person stays on the step',
        );
        c.finishPhotos();
        expect(
          c.step,
          ProfileStep.photos,
          reason: 'one of six: Continue holds',
        );
        for (var i = 0; i < 5; i++) {
          await c.addPhoto();
        }
        expect(
          c.photos.every((p) => p.state == MediaState.pendingReview),
          isTrue,
        );
        c.finishPhotos();
        expect(
          c.step,
          ProfileStep.story,
          reason: 'six WAITING photos: no review needed to move on',
        );
      },
    );

    test('replace CANCELLED: nothing uploaded, the original kept', () async {
      final s = _Server()..live.add(_photo('orig', MediaState.pendingReview));
      final c = ProfileController(client: s);
      await c.loadPhotos();
      s.cancelPick = true;
      await c.replacePhoto('orig');
      expect(s.uploads, isEmpty);
      expect(c.photos.single.id, 'orig');
      expect(c.busy, isFalse);
      expect(c.replaceFailed, isFalse);
    });

    test(
      'replace FAILED: the original kept, and the screen is told so (not a generic failure)',
      () async {
        final s = _Server()
          ..live.add(_photo('orig', MediaState.pendingReview))
          ..failUpload = true;
        final c = ProfileController(client: s);
        await c.loadPhotos();
        await c.replacePhoto('orig');
        expect(s.uploads, ['orig']);
        expect(c.photos.single.id, 'orig');
        expect(c.replaceFailed, isTrue);
        expect(c.failure, isNull);
      },
    );

    test(
      'replace SUCCEEDED: `replaces` is sent, the old photo is gone, the new one featured and waiting',
      () async {
        final s = _Server()..live.add(_photo('orig', MediaState.pendingReview));
        final c = ProfileController(client: s);
        await c.loadPhotos();
        await c.replacePhoto('orig');
        expect(s.uploads, ['orig']);
        expect(c.photos.map((p) => p.id), ['m1']);
        expect(c.featuredId, 'm1');
        expect(c.photos.single.state, MediaState.pendingReview);
      },
    );

    test('repeated taps start ONE pick and ONE upload', () async {
      final s = _Server()..live.add(_photo('orig', MediaState.pendingReview));
      final c = ProfileController(client: s);
      await c.loadPhotos();
      s.slowPick = Completer();
      final first = c.replacePhoto('orig');
      final second = c.replacePhoto('orig');
      final third = c.addPhoto();
      s.slowPick!.complete(PickedPhoto(bytes: [9], contentType: 'image/jpeg'));
      await Future.wait([first, second, third]);
      expect(s.picks, 1);
      expect(s.uploads, ['orig']);
    });

    // Rule 58 (2026-12-05, CR-073): PhotoGuard is removed from the app, so there is no "held" replacement any more.
    // The replacement goes straight up — asserted here in place of the removed held-photo test.
    test(
      'a replacement uploads straight away — nothing is held on the device',
      () async {
        final s = _Server()..live.add(_photo('orig', MediaState.pendingReview));
        final c = ProfileController(client: s);
        await c.loadPhotos();
        await c.replacePhoto('orig');
        expect(s.uploads, ['orig']);
      },
    );

    test('a not-approved photo is on the board and can be replaced', () async {
      final s = _Server()
        ..rejected.add(const NotApprovedPhoto(id: 'rej', slot: 0));
      final c = ProfileController(client: s);
      await c.loadPhotos();
      expect(c.featuredId, 'rej');
      await c.replacePhoto('rej');
      expect(s.uploads, ['rej']);
      expect(c.notApproved, isEmpty);
      expect(c.featuredId, 'm1');
    });
  });

  group('the screen', () {
    // Rule 58 (2026-12-04): the owner replaced the onboarding "Waiting for review" treatment the same day ("remove
    // photo review friction"). Onboarding now says "Photo added" and Continue; the accurate states moved to My Photos,
    // which the next test pins, so no state assertion was dropped — it moved with the state.
    testWidgets(
      'ONBOARDING: a just-uploaded photo says "Photo added", offers Replace Photo and a plain Continue — no review copy',
      (t) async {
        String? replaced;
        var done = 0;
        await _pump(
          t,
          PhotosScreen(
            photos: [_photo('a', MediaState.pendingReview)],
            featuredId: 'a',
            onAdd: () {},
            onRemove: (_) {},
            onDone: () => done++,
            onReplace: (id) => replaced = id,
            step: (3, 4),
            requirements: _sixIn,
          ),
        );
        expect(find.text('Photo added'), findsOneWidget);
        expect(find.text('Waiting for review'), findsNothing);
        expect(find.textContaining('waiting for review'), findsNothing);
        expect(
          find.textContaining('will not be shown to anyone'),
          findsNothing,
        );
        // Nothing may imply the photo is visible before approval (owner's item 6).
        expect(find.text('Visible to others'), findsNothing);
        expect(find.textContaining('can see this photo'), findsNothing);
        await t.tap(find.text('Replace Photo'));
        expect(replaced, 'a');
        await t.tap(find.text('Continue'));
        expect(done, 1);
      },
    );

    testWidgets(
      'MY PHOTOS: the same waiting photo shows its accurate state and who can see it',
      (t) async {
        await _pump(
          t,
          PhotosScreen(
            photos: [_photo('a', MediaState.pendingReview)],
            featuredId: 'a',
            onAdd: () {},
            onRemove: (_) {},
            onDone: () {},
            onReplace: (_) {},
          ),
        );
        expect(find.text('Waiting for review'), findsWidgets);
        expect(
          find.text("Only you can see this photo until it's approved."),
          findsOneWidget,
        );
        expect(find.text('Photo added'), findsNothing);
        expect(
          find.textContaining('will not be shown to anyone'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'an APPROVED photo is not offered Replace, and Continue is plain',
      (t) async {
        await _pump(
          t,
          PhotosScreen(
            photos: [_photo('a', MediaState.approved)],
            featuredId: 'a',
            onAdd: () {},
            onRemove: (_) {},
            onDone: () {},
            onReplace: (_) {},
            step: (3, 4),
            requirements: _sixIn,
          ),
        );
        expect(find.text('Replace Photo'), findsNothing);
        expect(find.text('Continue'), findsOneWidget);
      },
    );

    testWidgets('a NOT-APPROVED photo says so, neutrally, and offers Replace', (
      t,
    ) async {
      String? replaced;
      await _pump(
        t,
        PhotosScreen(
          photos: const [],
          notApproved: const [NotApprovedPhoto(id: 'r', slot: 0)],
          onAdd: () {},
          onRemove: (_) {},
          onDone: () {},
          onReplace: (id) => replaced = id,
          step: (3, 4),
        ),
      );
      expect(find.text('Not accepted'), findsWidgets);
      expect(find.textContaining("wasn't approved"), findsOneWidget);
      await t.tap(find.text('Replace Photo'));
      expect(replaced, 'r');
    });

    testWidgets('a failed replacement says the original is still there', (
      t,
    ) async {
      await _pump(
        t,
        PhotosScreen(
          photos: [_photo('a', MediaState.pendingReview)],
          onAdd: () {},
          onRemove: (_) {},
          onDone: () {},
          onReplace: (_) {},
          replaceFailed: true,
          step: (3, 4),
        ),
      );
      expect(
        find.textContaining('original photo is still there'),
        findsOneWidget,
      );
    });

    testWidgets(
      'onboarding with no photo: the action ADDS one (there is nothing to continue with)',
      (t) async {
        var added = 0;
        await _pump(
          t,
          PhotosScreen(
            photos: const [],
            onAdd: () => added++,
            onRemove: (_) {},
            onDone: () {},
            step: (3, 4),
          ),
        );
        expect(find.text('Continue'), findsNothing);
        await t.tap(find.text('Add a photo'));
        expect(added, 1);
      },
    );

    testWidgets(
      'CR-075: below six photos there is no Continue — the action adds a photo, and the count says so',
      (t) async {
        var added = 0;
        await _pump(
          t,
          PhotosScreen(
            photos: [_photo('a', MediaState.pendingReview)],
            featuredId: 'a',
            onAdd: () => added++,
            onRemove: (_) {},
            onDone: () {},
            step: (3, 5),
            requirements: const ProfileRequirements(
              photosCounted: 1,
              photosApproved: 0,
              answers: 0,
              minPhotos: 6,
              minAnswers: 3,
              onboardingMet: false,
              discoverMet: false,
            ),
          ),
        );
        expect(find.text('Photos: 1/6'), findsOneWidget);
        expect(find.text('Continue'), findsNothing);
        await t.tap(find.text('Add a photo').first);
        expect(added, 1);
      },
    );

    testWidgets('while busy, Replace and Continue do nothing', (t) async {
      var replaced = 0, done = 0;
      await _pump(
        t,
        PhotosScreen(
          photos: [_photo('a', MediaState.pendingReview)],
          onAdd: () {},
          onRemove: (_) {},
          onDone: () => done++,
          onReplace: (_) => replaced++,
          busy: true,
          step: (3, 4),
          requirements: _sixIn,
        ),
      );
      expect(find.text('Replace Photo'), findsNothing);
      await t.tap(find.text('Continue'), warnIfMissed: false);
      expect((replaced, done), (0, 0));
    });
  });
}

/// CR-075: six photos in (waiting ones count) — the minimum for moving on from the photo step.
const _sixIn = ProfileRequirements(
  photosCounted: 6,
  photosApproved: 0,
  answers: 0,
  minPhotos: 6,
  minAnswers: 3,
  onboardingMet: false,
  discoverMet: false,
);
