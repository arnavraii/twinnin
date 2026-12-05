/// profile_back_test.dart — Back through the profile steps (owner, 2026-12-03: "once i click on continue to what are
/// you into screen i cant go back"). The onboarding steps drew a back arrow that did nothing.
///
/// Back walks the flow's own order (about -> interests -> photos -> location), keeps what was saved, and Continue
/// from a revisited step moves on ONE step — never jumping to wherever the server's readiness would land.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:twinnin/domain/profile.dart';
import 'package:twinnin/domain/result.dart';
import 'package:twinnin/features/onboarding/profile_controller.dart';

/// A synthetic server: readiness follows what was saved.
class _Server implements ProfileClient {
  bool hasProfile = false;
  Set<String> tags = {};
  int pending = 0;
  int answers = 0;

  // CR-075 (rule 58): readiness carries the server's minimums, as the real endpoint does.
  @override
  Future<Result<ProfileReadiness>> readiness() async => Result.ok(
    ProfileReadiness(
      hasProfile: hasProfile,
      interestCount: tags.length,
      approvedMedia: 0,
      pendingMedia: pending,
      hasLocation: false,
      isComplete: false,
      requirements: ProfileRequirements(
        photosCounted: pending,
        photosApproved: 0,
        answers: answers,
        minPhotos: 6,
        minAnswers: 3,
        onboardingMet: pending >= 6 && answers >= 3,
        discoverMet: false,
      ),
    ),
  );

  @override
  Future<Result<void>> saveProfile({
    required String displayName,
    required String genderIdentity,
    String? bio,
    String? selfDescribe,
  }) async {
    hasProfile = true;
    return const Result.ok(null);
  }

  @override
  Future<Result<InterestCatalogue>> interests() async => Result.ok(
    InterestCatalogue(
      minimum: 3,
      maximum: 10,
      selected: {...tags},
      tags: [
        for (var i = 0; i < 5; i++)
          InterestTag(
            code: 't$i',
            category: 'c',
            label: 'Interest $i',
            labelLocale: 'en',
          ),
      ],
    ),
  );

  @override
  Future<Result<int>> setInterests(Set<String> chosen) async {
    tags = {...chosen};
    return Result.ok(chosen.length);
  }

  @override
  Future<Result<List<ProfilePhoto>>> photos({String? userId}) async =>
      const Result.ok([]);

  // Rule 58 (2026-12-04): the controller reads its own photos through `photoBoard()` now; same empty answer.
  @override
  Future<Result<OwnPhotoBoard>> photoBoard() async =>
      const Result.ok(OwnPhotoBoard(photos: []));

  @override
  Future<Result<PromptBoard>> promptBoard() async =>
      const Result.ok(PromptBoard(maximum: 3, questions: [], answers: []));

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnsupportedError('not used here');
}

void main() {
  test('no Back on the first step', () async {
    final c = ProfileController(client: _Server());
    await c.refresh();
    expect(c.step, ProfileStep.about);
    expect(c.canGoBack, isFalse);
    expect(c.position, (
      1,
      5,
    )); // Rule 58 (2026-12-04): Build Your Story is a fifth step (README §4).
  });

  test(
    'interests -> Back -> about shows the saved answers; Continue returns to interests',
    () async {
      final server = _Server();
      final c = ProfileController(client: server);
      await c.refresh();
      await c.saveAbout(
        displayName: 'Sam',
        genderIdentity: 'non_binary',
        bio: 'A line.',
      );
      expect(c.step, ProfileStep.interests);
      expect(c.position, (2, 5));
      expect(c.canGoBack, isTrue);

      await c.back();
      expect(c.step, ProfileStep.about);
      expect(c.about?.name, 'Sam');
      expect(c.about?.identity, 'non_binary');
      expect(c.about?.bio, 'A line.');

      await c.saveAbout(displayName: 'Sam', genderIdentity: 'non_binary');
      expect(c.step, ProfileStep.interests);
    },
  );

  test(
    'from location, Back walks photos then interests, and Continue moves ONE step (not to the server\'s step)',
    () async {
      final server = _Server()
        ..hasProfile = true
        ..tags = {'t0', 't1', 't2'}
        // CR-075 (rule 58): the server reaches location only once six photos and three answers are in.
        ..pending = 6
        ..answers = 3;
      final c = ProfileController(client: server);
      await c.refresh();
      expect(c.step, ProfileStep.location);

      // Rule 58 (2026-12-04): Back from location now passes through Build Your Story (README §4) on its way to photos.
      await c.back();
      expect(c.step, ProfileStep.story);
      await c.back();
      expect(c.step, ProfileStep.photos);
      await c.back();
      expect(c.step, ProfileStep.interests);
      expect(c.catalogue?.selected, {'t0', 't1', 't2'}, reason: 'kept');

      await c.saveInterests({'t0', 't1', 't3'});
      expect(
        c.step,
        ProfileStep.photos,
        reason: 'the next step, although the server would say location',
      );
      c.finishPhotos();
      expect(c.step, ProfileStep.story);
      await c.finishStory();
      expect(c.step, ProfileStep.location);
    },
  );
}
