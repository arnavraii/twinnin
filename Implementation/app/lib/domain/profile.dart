/// Building the profile another person will be shown.
///
/// Four things, in the order the journey needs them: who you are, what you are
/// into, what you look like, and whether that is enough yet to be discoverable.
///
/// **None of it decides anything.** Completeness is the server's answer, read
/// rather than computed here; which photos exist and which have been reviewed is
/// the server's answer; the interest bound is enforced server-side. A client
/// that worked out its own readiness would be deciding discoverability, which is
/// the server's (rule 6).
library;

import 'profile_details.dart' show Essential;
import 'api_transport.dart';
import 'location_channel.dart';
import 'photo_channel.dart';
import 'result.dart';

/// One tag in the approved M1 taxonomy.
class InterestTag {
  const InterestTag({
    required this.code,
    required this.category,
    required this.label,
    required this.labelLocale,
  });

  final String code;
  final String category;
  final String label;

  /// **Which language [label] is actually in.** Where a reviewed fr-CA label
  /// does not exist yet the English one is sent, and saying so is the
  /// difference between a missing translation and a pretend one (rule 9).
  final String labelLocale;
}

class InterestCatalogue {
  const InterestCatalogue({
    required this.tags,
    required this.selected,
    required this.minimum,
    required this.maximum,
  });

  final List<InterestTag> tags;
  final Set<String> selected;
  final int minimum;
  final int maximum;

  /// Category order comes from the server, which sends the M1 order. Within a
  /// category the labels are sorted **in the active locale** — alphabetical
  /// order differs between English and French, so it is done at render and
  /// never stored (M1 §3).
  Map<String, List<InterestTag>> byCategory() {
    final out = <String, List<InterestTag>>{};
    for (final tag in tags) {
      out.putIfAbsent(tag.category, () => []).add(tag);
    }
    for (final list in out.values) {
      list.sort(
        (a, b) => a.label.toLowerCase().compareTo(b.label.toLowerCase()),
      );
    }
    return out;
  }
}

/// How a photo stands with the people who decide whether anyone else sees it.
enum MediaState {
  /// Uploaded. Visible to its owner and to nobody else.
  pendingReview,

  /// A human approved it. The only state another user can be shown.
  approved,

  /// A human declined it, with a reason.
  rejected,

  /// The owner took it down.
  removed,
}

/// A photo, as the client can use it.
class ProfilePhoto {
  const ProfilePhoto({
    required this.id,
    required this.slot,
    required this.url,
    this.state,
  });

  final String id;
  final int slot;

  /// A **short-lived signed URL**, minted for this request. It is not cached,
  /// not stored and not shared: it is a bearer credential for a photograph of a
  /// real person (rule 47).
  final String url;

  /// Present for one's OWN photos only. A viewer is not told another person's
  /// moderation history — it is not theirs to know.
  final MediaState? state;

  static MediaState? stateFrom(String? wire) => switch (wire) {
    'pending_review' => MediaState.pendingReview,
    'approved' => MediaState.approved,
    'rejected' => MediaState.rejected,
    'removed' => MediaState.removed,
    _ => null,
  };
}

/// One of the person's OWN photos a reviewer did not approve (owner, 2026-12-04). A state and a place only: the image
/// was deleted at rejection, so there is no URL, and the reviewer's reason is not served.
class NotApprovedPhoto {
  const NotApprovedPhoto({required this.id, required this.slot});

  final String id;
  final int slot;
}

/// The person's own photos as their photo screen needs them: the live ones (waiting or approved, with short-lived
/// URLs) and the not-approved ones they can replace or dismiss.
class OwnPhotoBoard {
  const OwnPhotoBoard({required this.photos, this.notApproved = const []});

  final List<ProfilePhoto> photos;
  final List<NotApprovedPhoto> notApproved;
}

/// A profile prompt question as the server words it for this person (owner, 2026-12-04; 0126).
class PromptQuestion {
  const PromptQuestion({
    required this.code,
    required this.text,
    this.textLocale = 'en',
  });

  final String code;
  final String text;

  /// Which language [text] is actually in (rule 9).
  final String textLocale;
}

/// One of the person's own answers.
class PromptAnswer {
  const PromptAnswer({required this.question, required this.answer});

  /// The question's code.
  final String question;
  final String answer;
}

/// The catalogue and the person's own answers, as `profile-prompts` serves them.
class PromptBoard {
  const PromptBoard({
    required this.maximum,
    required this.questions,
    required this.answers,
    this.revision,
  });

  /// The revision this board was read at (0127). Saving with it refuses a stale overwrite of a newer save.
  final String? revision;

  final int maximum;
  final List<PromptQuestion> questions;
  final List<PromptAnswer> answers;
}

/// What the profile still needs, as the server sees it.
class ProfileReadiness {
  const ProfileReadiness({
    required this.hasProfile,
    required this.interestCount,
    required this.approvedMedia,
    required this.pendingMedia,
    required this.hasLocation,
    required this.isComplete,
    this.requirements,
    this.essentials,
  });

  final bool hasProfile;
  final int interestCount;
  final int approvedMedia;

  /// Photos waiting on a human. Shown to their owner as waiting — never as
  /// rejected, and never as though they were already live.
  final int pendingMedia;

  /// Whether a location cell is on file — **a fact, never the cell** (CR-040).
  /// A client holding its own cell index could compare it against a served band
  /// to narrow another user's position, so the index is served to nobody,
  /// including its owner.
  ///
  /// Without one the profile reaches no one: `app.within_distance` returns false
  /// for a user with no cell, in both directions.
  final bool hasLocation;

  /// **The server's answer**, not a local calculation.
  final bool isComplete;

  /// CR-075: the minimums and this person's progress, as the SERVER counts them. Null where the server did not say
  /// (an older server, a test double) — then nothing is treated as met (fail closed).
  final ProfileRequirements? requirements;

  /// 0137: the person's own profile essentials (ten since CR-082) and whether they may send a request, as the SERVER counts them.
  /// Null where the server did not say — then nothing is treated as met (fail closed).
  final ProfileEssentials? essentials;
}

/// The PROFILE ESSENTIALS (owner, 2026-12-10; ten since CR-082), each the SERVER's fact, and whether the person may send a REQUEST
/// (a Spark, or joining Game Now). The app shows these and decides nothing: the server refuses a request on its own.
class ProfileEssentials {
  const ProfileEssentials({
    required this.name,
    required this.age,
    required this.gender,
    required this.interestedIn,
    required this.lookingFor,
    required this.location,
    required this.height,
    required this.smoking,
    required this.drinking,
    required this.cannabis,
    required this.complete,
    required this.maySendRequests,
  });

  final bool name;
  final bool age;
  final bool gender;
  final bool interestedIn;
  final bool lookingFor;
  final bool location;
  final bool height;
  final bool smoking;
  final bool drinking;
  final bool cannabis;
  final bool complete;
  final bool maySendRequests;

  /// The essentials still missing, in the panel's order.
  List<Essential> get missing => [
    if (!name) Essential.displayName,
    if (!age) Essential.age,
    if (!gender) Essential.gender,
    if (!interestedIn) Essential.interestedIn,
    if (!lookingFor) Essential.lookingFor,
    if (!location) Essential.location,
    if (!height) Essential.height,
    if (!smoking) Essential.smoking,
    if (!drinking) Essential.drinking,
    if (!cannabis) Essential.cannabis,
  ];

  static ProfileEssentials? fromJson(Object? json) {
    if (json is! Map<String, dynamic>) return null;
    bool f(String k) => json[k] == true;
    return ProfileEssentials(
      name: f('name'),
      age: f('age'),
      gender: f('gender'),
      interestedIn: f('interested_in'),
      lookingFor: f('looking_for'),
      location: f('location'),
      height: f('height'),
      smoking: f('smoking'),
      drinking: f('drinking'),
      cannabis: f('cannabis'),
      complete: f('complete'),
      maySendRequests: f('may_send_requests'),
    );
  }
}

/// CR-075 (product owner, 2026-12-05): every profile needs six public photos and three answered questions. The
/// minimums are server policy and the counts are the server's: the app shows them and never decides them (rule 6).
class ProfileRequirements {
  const ProfileRequirements({
    required this.photosCounted,
    required this.photosApproved,
    required this.answers,
    required this.minPhotos,
    required this.minAnswers,
    required this.onboardingMet,
    required this.discoverMet,
    this.onboardingCompleted = false,
    this.intentRequired = false,
    this.intentSet = false,
  });

  /// Approved + waiting photos: what finishing onboarding counts. Never rejected or removed ones.
  final int photosCounted;

  /// Approved photos only: what Discover counts.
  final int photosApproved;
  final int answers;
  final int minPhotos;
  final int minAnswers;

  /// Enough to finish onboarding (waiting photos count).
  final bool onboardingMet;

  /// Enough to appear in Discover (approved photos only).
  final bool discoverMet;

  /// The SERVER's record that this person finished onboarding. Once true it stays true: dropping below the minimums
  /// later takes the profile out of Discover and directs the person to Edit Your Story — never back through onboarding.
  final bool onboardingCompleted;

  /// CR-079: whether the current policy requires "Looking for" for Discover, and whether the person has set it.
  final bool intentRequired;
  final bool intentSet;

  /// Everything Discover needs: the minimums (approved photos, answers) AND "Looking for" where it is required.
  bool get discoverReady => discoverMet && (!intentRequired || intentSet);

  /// The minimums are met but "Looking for" is missing — the one thing keeping the profile out of Discover.
  bool get onlyIntentMissing => discoverMet && intentRequired && !intentSet;

  bool get photosMet => photosCounted >= minPhotos;
  bool get answersMet => answers >= minAnswers;

  /// Null when the server did not send the minimums: never invent them (fail closed).
  static ProfileRequirements? fromJson(Object? json) {
    if (json is! Map<String, dynamic>) return null;
    final minPhotos = json['min_public_photos'];
    final minAnswers = json['min_answers'];
    if (minPhotos is! int || minAnswers is! int) return null;
    return ProfileRequirements(
      photosCounted: json['photos_counted'] as int? ?? 0,
      photosApproved: json['photos_approved'] as int? ?? 0,
      answers: json['answers'] as int? ?? 0,
      minPhotos: minPhotos,
      minAnswers: minAnswers,
      onboardingMet: json['onboarding_met'] as bool? ?? false,
      discoverMet: json['discover_met'] as bool? ?? false,
      onboardingCompleted: json['onboarding_completed'] as bool? ?? false,
      intentRequired: json['intent_required'] as bool? ?? false,
      intentSet: json['intent_set'] as bool? ?? false,
    );
  }
}

/// A photo chosen on the device, before it is anywhere else.
class PickedPhoto {
  const PickedPhoto({required this.bytes, required this.contentType});

  final List<int> bytes;
  final String contentType;
}

/// The profile-building calls, over the hosted API.
///
/// Every one of them asks; none of them decides. The interest bound, the review
/// state of a photo and whether a profile is complete are all the server's
/// answers, read back rather than inferred.
class ProfileClient {
  const ProfileClient(
    this._transport, {
    PhotoChannel picker = const PhotoChannel(),
    LocationChannel locator = const LocationChannel(),
  }) : _picker = picker,
       _locator = locator;

  final ApiTransport _transport;
  final LocationChannel _locator;
  final PhotoChannel _picker;

  Future<Result<void>> saveProfile({
    required String displayName,
    required String genderIdentity,
    String? bio,
    String? selfDescribe,
  }) async {
    final res = await _transport.callFunction(
      'profile-upsert',
      body: {
        'display_name': displayName,
        'gender_identity': genderIdentity,
        // Sent only when present. An absent bio and an empty one are
        // different things, and the endpoint treats them differently.
        'bio': ?bio,
        'gender_self_describe': ?selfDescribe,
      },
    );
    return res.map((_) {});
  }

  Future<Result<InterestCatalogue>> interests() async {
    final res = await _transport.callFunction('interests-list', body: const {});
    return res.map(
      (json) => InterestCatalogue(
        minimum: json['minimum'] as int? ?? 3,
        maximum: json['maximum'] as int? ?? 10,
        selected: {
          for (final s in (json['selected'] as List<dynamic>? ?? const []))
            s as String,
        },
        tags: [
          for (final t in (json['tags'] as List<dynamic>? ?? const []))
            InterestTag(
              code: (t as Map<String, dynamic>)['code'] as String,
              category: t['category'] as String,
              label: t['label'] as String,
              labelLocale: t['label_locale'] as String? ?? 'en',
            ),
        ],
      ),
    );
  }

  Future<Result<int>> setInterests(Set<String> tags) async {
    final res = await _transport.callFunction(
      'interests-set',
      body: {'tags': tags.toList()},
    );
    return res.map((json) => json['count'] as int? ?? 0);
  }

  Future<Result<List<ProfilePhoto>>> photos({String? userId}) async {
    final res = await _transport.callFunction(
      'media-list',
      // Omitted entirely rather than sent as null: the endpoint reads an
      // absent `user_id` as "my own", and an explicit null would be a third
      // meaning nobody needs.
      body: userId == null ? const {} : {'user_id': userId},
    );
    return res.map(
      (json) => [
        for (final p in (json['photos'] as List<dynamic>? ?? const []))
          ProfilePhoto(
            id: (p as Map<String, dynamic>)['id'] as String,
            slot: p['slot'] as int? ?? 0,
            url: p['url'] as String,
            state: ProfilePhoto.stateFrom(p['state'] as String?),
          ),
      ],
    );
  }

  /// The person's OWN photo board: live photos plus the not-approved ones (owner, 2026-12-04). One `media-list` call.
  Future<Result<OwnPhotoBoard>> photoBoard() async {
    final res = await _transport.callFunction('media-list', body: const {});
    return res.map(
      (json) => OwnPhotoBoard(
        photos: [
          for (final p in (json['photos'] as List<dynamic>? ?? const []))
            ProfilePhoto(
              id: (p as Map<String, dynamic>)['id'] as String,
              slot: p['slot'] as int? ?? 0,
              url: p['url'] as String,
              state: ProfilePhoto.stateFrom(p['state'] as String?),
            ),
        ],
        notApproved: [
          for (final r in (json['rejected'] as List<dynamic>? ?? const []))
            NotApprovedPhoto(
              id: (r as Map<String, dynamic>)['id'] as String,
              slot: r['slot'] as int? ?? 0,
            ),
        ],
      ),
    );
  }

  /// The prompt catalogue in this person's language and their own answers (owner, 2026-12-04; 0126).
  Future<Result<PromptBoard>> promptBoard() async {
    final res = await _transport.callFunction(
      'profile-prompts',
      body: const {},
    );
    return res.map(
      (json) => PromptBoard(
        maximum: json['maximum'] as int? ?? 3,
        revision: json['revision'] as String?,
        questions: [
          for (final q in (json['questions'] as List<dynamic>? ?? const []))
            PromptQuestion(
              code: (q as Map<String, dynamic>)['code'] as String,
              text: q['text'] as String,
              textLocale: q['text_locale'] as String? ?? 'en',
            ),
        ],
        answers: [
          for (final a in (json['answers'] as List<dynamic>? ?? const []))
            PromptAnswer(
              question: (a as Map<String, dynamic>)['question'] as String,
              answer: a['answer'] as String,
            ),
        ],
      ),
    );
  }

  /// Replaces the person's answers (0-3). The server validates the whole set (rule 6).
  Future<Result<int>> setPrompts(
    List<PromptAnswer> answers, {
    String? revision,
  }) async {
    final res = await _transport.callFunction(
      'profile-prompts-set',
      body: {
        'revision': ?revision,
        'answers': [
          for (final a in answers) {'question': a.question, 'answer': a.answer},
        ],
      },
    );
    return res.map((json) => json['count'] as int? ?? 0);
  }

  /// Asks the server to record that onboarding is finished (CR-075). Refused (`profile_incomplete`) unless the
  /// minimums are met; the server decides, never this client.
  Future<Result<void>> completeOnboarding() async {
    final res = await _transport.callFunction(
      'profile-onboarding-complete',
      body: const {},
    );
    return res.map((_) {});
  }

  Future<Result<ProfileReadiness>> readiness() async {
    final res = await _transport.callFunction(
      'profile-readiness',
      body: const {},
    );
    return res.map(
      (json) => ProfileReadiness(
        hasProfile: json['has_profile'] as bool? ?? false,
        interestCount: json['interest_count'] as int? ?? 0,
        approvedMedia: json['approved_media'] as int? ?? 0,
        pendingMedia: json['pending_media'] as int? ?? 0,
        hasLocation: json['has_location'] as bool? ?? false,
        isComplete: json['profile_complete'] as bool? ?? false,
        requirements: ProfileRequirements.fromJson(json['requirements']),
        essentials: ProfileEssentials.fromJson(json['essentials']),
      ),
    );
  }

  /// Asks the device where it is and tells the server.
  ///
  /// The coordinate is a transient argument: it is sent once, quantised to a
  /// cell server-side and discarded in the same statement (FDD E2, rule 43).
  /// **It is never kept here** — not in a field, not in preferences, not in a
  /// log (rule 50).
  ///
  /// Returns the device's outcome so the caller can say something different for
  /// a refusal than for an unavailable fix. A refusal never reaches the server:
  /// there is nothing to send.
  Future<LocationOutcome> updateLocation() async {
    final fix = await _locator.request();
    if (!fix.hasFix) return fix.outcome;

    final res = await _transport.callFunction(
      'location-update',
      body: {'latitude': fix.latitude, 'longitude': fix.longitude},
    );
    return switch (res) {
      Ok() => LocationOutcome.ok,
      // A server refusal is reported as unavailable rather than as a denial:
      // the person did not refuse anything, and telling them they did would be
      // both wrong and discouraging.
      Failure() => LocationOutcome.unavailable,
    };
  }

  /// Whether location permission is already granted.
  Future<bool> get hasLocationPermission => _locator.hasPermission;

  /// Opens the picker. Null means cancelled, or a platform with no picker.
  Future<PickedPhoto?> choosePhoto() => _picker.pick();

  /// Claims a slot, PUTs the bytes to the signed URL, then tells the server the
  /// upload landed.
  ///
  /// Three steps rather than one multipart call because each is a different
  /// authority: the server decides whether a slot may exist, the storage
  /// service accepts the bytes against a signature scoped to that one object,
  /// and the server records that they arrived. **Uploading is not publishing:** whether the photo is published at
  /// once is decided by the server's photo publication policy (CR-070) — on DEV, a synthetic test account's photo is;
  /// a real person's photo waits for a human.
  ///
  /// The client sends no screening signal (CR-073: PhotoGuard removed from the app); moderation is the server's.
  ///
  /// With [replaces] (owner, 2026-12-04) the upload REPLACES that photo of the person's own, which must be waiting for
  /// review or not approved. The server swaps them only when the bytes have arrived, in one transaction; until then,
  /// and if anything fails, the original stays exactly as it was. The replacement inherits nothing from it.
  Future<Result<String>> uploadPhoto(
    PickedPhoto photo, {
    String? replaces,
  }) async {
    final claim = await _transport.callFunction(
      'media-slot',
      body: {
        'content_type': photo.contentType,
        'byte_size': photo.bytes.length,
        'replaces': ?replaces,
      },
    );
    return switch (claim) {
      Failure<Map<String, dynamic>>(:final failure) => Result.failure(failure),
      Ok<Map<String, dynamic>>(:final value) => await _put(
        value['media_id'] as String,
        value['upload_url'] as String,
        photo,
      ),
    };
  }

  Future<Result<String>> _put(
    String mediaId,
    String uploadUrl,
    PickedPhoto photo,
  ) async {
    final sent = await _transport.putBytes(
      uploadUrl,
      photo.bytes,
      contentType: photo.contentType,
    );
    if (!sent) {
      return const Result.failure(
        DomainFailure(kind: FailureKind.unavailable, code: 'upload_failed'),
      );
    }
    final confirmed = await _transport.callFunction(
      'media-confirm',
      body: {'media_id': mediaId},
    );
    return confirmed.map((_) => mediaId);
  }

  /// Sets the order of the person's own live photos; the first is the MAIN photo (owner, 2026-12-04; 0125). Order is
  /// never approval: another person is still served approved photos only, in this order.
  Future<Result<void>> reorderPhotos(List<String> order) async {
    final res = await _transport.callFunction(
      'media-reorder',
      body: {'order': order},
    );
    return res.map((_) {});
  }

  Future<Result<void>> removePhoto(String mediaId) async {
    final res = await _transport.callFunction(
      'media-remove',
      body: {'media_id': mediaId},
    );
    return res.map((_) {});
  }
}
