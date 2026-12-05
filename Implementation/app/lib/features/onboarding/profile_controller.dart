/// Building a profile, as state.
///
/// It holds what the server said and what the person is part-way through. It
/// decides **nothing**: readiness is read from `profile-readiness`, the interest
/// bound is the server's, and whether a photo is visible to anyone is the review
/// state the server reports. A controller that worked out its own answers would
/// be deciding discoverability (rule 6).
library;

import 'package:flutter/foundation.dart';

import '../../domain/location_channel.dart';
import '../../domain/photo_screening.dart';
import '../../domain/profile.dart';
import '../../domain/result.dart';
import '../../domain/secret_spark.dart';
import '../account/secret_spark_controller.dart';

/// Which part of building the profile the person is on.
///
/// Derived from the server's readiness, not from a step counter: somebody who
/// closes the app halfway through and comes back lands where they actually are,
/// not where a local cursor thinks they were.
enum ProfileStep {
  /// Nothing read yet.
  loading,

  /// Name, bio, identity.
  about,

  /// The taxonomy picker.
  interests,

  /// Photos, and the review wait.
  photos,

  /// BUILD YOUR STORY (README §4): answers, story order, preview, the optional Secret Spark. OPTIONAL — never a gate;
  /// the server's readiness never points here, so it is reached only by moving on from Photos.
  story,

  /// Roughly where they are, so anybody can reach them (CR-040).
  location,

  /// Enough to be shown to somebody.
  done,
}

class ProfileController extends ChangeNotifier {
  ProfileController({
    required ProfileClient client,
    PhotoScreening screening = const NoPhotoScreening(),
    SecretSparkClient? secretSpark,
  }) : _client = client,
       _screening = screening,
       secret = secretSpark == null
           ? null
           : SecretSparkController(
               client: secretSpark,
               pick: client.choosePhoto,
               screening: screening,
             );

  /// The one optional private photo (0127). Null where there is no server.
  final SecretSparkController? secret;

  final ProfileClient _client;

  /// CR-068: PhotoGuard on the device. ADVISORY ONLY — see `photo_screening.dart`.
  final PhotoScreening _screening;

  /// A chosen photo the on-device check advised about, held BEFORE upload until the person decides. Never uploaded,
  /// stored or logged while held; dropped on [chooseAnotherPhoto].
  PickedPhoto? _heldPhoto;
  PickedPhoto? get heldPhoto => _heldPhoto;

  /// The person's OWN photos as the server serves them (pending and approved), for the You-tab header. A read only;
  /// it does not change what this controller holds.
  Future<Result<List<ProfilePhoto>>> ownPhotos() => _client.photos();

  ProfileReadiness? _readiness;
  ProfileReadiness? get readiness => _readiness;

  InterestCatalogue? _catalogue;
  InterestCatalogue? get catalogue => _catalogue;

  List<ProfilePhoto> _photos = const [];
  List<ProfilePhoto> get photos => _photos;

  /// The person's photos a reviewer did not approve, which they can replace or dismiss (owner, 2026-12-04).
  List<NotApprovedPhoto> _notApproved = const [];
  List<NotApprovedPhoto> get notApproved => _notApproved;

  /// The photo the screen shows large: the one just uploaded, or the one the person tapped. Falls back to a photo that
  /// needs something (not approved, then waiting), then the first. Never decides anything — it is only what is shown.
  String? _featuredId;
  String? get featuredId {
    final ids = {
      for (final p in _photos) p.id,
      for (final r in _notApproved) r.id,
    };
    if (_featuredId != null && ids.contains(_featuredId)) return _featuredId;
    if (_notApproved.isNotEmpty) return _notApproved.first.id;
    for (final p in _photos) {
      if (p.state == MediaState.pendingReview) return p.id;
    }
    return _photos.isEmpty ? null : _photos.first.id;
  }

  void featurePhoto(String id) {
    _featuredId = id;
    notifyListeners();
  }

  /// The photo a held (screened) pick is meant to REPLACE, or null when the pick is a new photo.
  String? _heldReplaces;

  /// True when the last replacement did not happen. The original is untouched; the screen says so.
  bool _replaceFailed = false;
  bool get replaceFailed => _replaceFailed;

  bool _busy = false;
  bool get busy => _busy;

  String? _failure;
  String? get failure => _failure;

  /// Lets the person move on from a finished step even though the server's
  /// answer has not changed — a photo waiting on review does not make the
  /// screen stay put, because the wait is ours, not theirs.
  ProfileStep? _advanced;

  /// The steps a person goes through, in order — what Back walks and what the progress counts.
  static const sequence = [
    ProfileStep.about,
    ProfileStep.interests,
    ProfileStep.photos,
    ProfileStep.story,
    ProfileStep.location,
  ];

  /// (this step, all steps) for the progress, or null where the step is not one of [sequence].
  (int, int)? get position {
    final i = sequence.indexOf(step);
    return i < 0 ? null : (i + 1, sequence.length);
  }

  /// What the person entered on About You this session, so going BACK to it shows their answers rather than an empty
  /// form. Memory only: never stored or logged (rule 50). After a restart it is empty and the form starts blank.
  ({String name, String identity, String? bio, String? selfDescribe})? _about;
  ({String name, String identity, String? bio, String? selfDescribe})?
  get about => _about;

  ProfileStep get step => _advanced ?? _serverStep;

  /// Back is offered from every step after the first, never while something is in flight.
  bool get canGoBack => sequence.indexOf(step) > 0 && !_busy;

  /// Back to the previous step (owner, 2026-12-03: "i cant go back"). Nothing is undone — what was saved stays saved;
  /// the person sees it again and may change it. Continuing from there moves on one step at a time.
  Future<void> back() async {
    final i = sequence.indexOf(step);
    if (i <= 0 || _busy) return;
    final previous = sequence[i - 1];
    _failure = null;
    _heldPhoto = null;
    _heldReplaces = null;
    _replaceFailed = false;
    if (previous == ProfileStep.interests) await loadInterests();
    if (previous == ProfileStep.photos) await loadPhotos();
    if (previous == ProfileStep.story) await loadStory();
    _advanced = previous;
    notifyListeners();
  }

  /// After a step saved: the NEXT step in order — not wherever the server's readiness would jump to — when the person
  /// is revisiting; otherwise the server decides as before.
  void _moveOnFrom(ProfileStep saved) {
    final next = sequence[sequence.indexOf(saved) + 1];
    final server = _serverStep;
    final serverAt = server == ProfileStep.done
        ? sequence.length
        : sequence.indexOf(server);
    _advanced = serverAt > sequence.indexOf(next) ? next : null;
  }

  ProfileStep get _serverStep {
    final r = _readiness;
    if (r == null) return ProfileStep.loading;
    if (!r.hasProfile) return ProfileStep.about;
    if (r.interestCount < 3) return ProfileStep.interests;
    // A photo that has been uploaded counts as "this step has been done",
    // even while it waits. The warning on the screen carries the rest.
    if (r.approvedMedia == 0 && r.pendingMedia == 0) return ProfileStep.photos;
    // LAST, and after the photos. The permission prompt is asked once the
    // person has something invested and the benefit is visible, rather than
    // being the first thing a stranger's app demands.
    if (!r.hasLocation) return ProfileStep.location;
    return ProfileStep.done;
  }

  Future<void> refresh() async {
    _busy = true;
    notifyListeners();
    final result = await _client.readiness();
    switch (result) {
      case Ok<ProfileReadiness>(:final value):
        _readiness = value;
        _failure = null;
      case Failure<ProfileReadiness>(:final failure):
        _failure = failure.code;
    }
    _busy = false;
    notifyListeners();
  }

  Future<void> loadInterests() async {
    _busy = true;
    notifyListeners();
    final result = await _client.interests();
    switch (result) {
      case Ok<InterestCatalogue>(:final value):
        _catalogue = value;
      case Failure<InterestCatalogue>(:final failure):
        _failure = failure.code;
    }
    _busy = false;
    notifyListeners();
  }

  Future<void> loadPhotos() async {
    final result = await _client.photoBoard();
    switch (result) {
      case Ok<OwnPhotoBoard>(:final value):
        _photos = value.photos;
        _notApproved = value.notApproved;
      case Failure<OwnPhotoBoard>(:final failure):
        _failure = failure.code;
    }
    notifyListeners();
  }

  Future<void> saveAbout({
    required String displayName,
    required String genderIdentity,
    String? bio,
    String? selfDescribe,
  }) async {
    await _guard(
      () => _client.saveProfile(
        displayName: displayName,
        genderIdentity: genderIdentity,
        bio: bio,
        selfDescribe: selfDescribe,
      ),
    );
    final saved = _failure == null;
    if (saved) {
      _about = (
        name: displayName,
        identity: genderIdentity,
        bio: bio,
        selfDescribe: selfDescribe,
      );
    }
    await refresh();
    if (saved) _moveOnFrom(ProfileStep.about);
    await loadInterests();
  }

  Future<void> saveInterests(Set<String> tags) async {
    await _guard(() => _client.setInterests(tags));
    final saved = _failure == null;
    await refresh();
    if (saved) _moveOnFrom(ProfileStep.interests);
    await loadPhotos();
  }

  /// Chooses a photo and uploads it. **The result is a photo waiting for
  /// review**, which is what the screen then says.
  ///
  /// CR-068: the photo is screened ON THE DEVICE first. If the advisory check says it may not meet the photo rules it
  /// is HELD and the screen says so; the person then chooses another or uploads it anyway ([useHeldPhoto]). Either
  /// way a human reviews every upload — the check never decides.
  Future<void> addPhoto() => _pickScreenUpload(replaces: null);

  /// REPLACE one of the person's own photos that is waiting for review or not approved (owner, 2026-12-04): the same
  /// picker and the same on-device check as adding. Cancelling keeps the original; a failed upload keeps the original
  /// and says so; only a confirmed upload replaces it — on the server, in one transaction, inheriting nothing.
  Future<void> replacePhoto(String mediaId) =>
      _pickScreenUpload(replaces: mediaId);

  /// While a pick, a check or an upload is in progress, another tap does nothing — one operation at a time, so a
  /// repeated tap can never start a second upload.
  Future<void> _pickScreenUpload({required String? replaces}) async {
    if (_busy) return;
    _busy = true;
    _heldPhoto = null;
    _heldReplaces = null;
    _replaceFailed = false;
    _failure = null;
    notifyListeners();
    final picked = await _client.choosePhoto();
    // Cancelling is an ordinary outcome and is not reported as a failure. Nothing changed.
    if (picked == null) {
      _busy = false;
      notifyListeners();
      return;
    }
    final outcome = await _screening.screen(picked.bytes);
    _busy = false;
    if (outcome == PhotoScreenOutcome.mayNotMeetRules) {
      _heldPhoto = picked;
      _heldReplaces = replaces;
      notifyListeners();
      return;
    }
    await _upload(picked, replaces: replaces);
  }

  /// Uploads the held photo anyway. It goes to human review like every other photo; the advisory result is not sent.
  Future<void> useHeldPhoto() async {
    final held = _heldPhoto;
    if (held == null || _busy) return;
    final replaces = _heldReplaces;
    _heldPhoto = null;
    _heldReplaces = null;
    await _upload(held, replaces: replaces);
  }

  /// Drops the held photo (nothing was uploaded) and opens the picker again — for the same purpose.
  Future<void> chooseAnotherPhoto() async {
    final replaces = _heldReplaces;
    _heldPhoto = null;
    _heldReplaces = null;
    notifyListeners();
    await _pickScreenUpload(replaces: replaces);
  }

  Future<void> _upload(PickedPhoto picked, {String? replaces}) async {
    String? uploaded;
    await _guard(() async {
      final result = await _client.uploadPhoto(picked, replaces: replaces);
      if (result case Ok<String>(:final value)) uploaded = value;
      return result;
    });
    if (uploaded != null) {
      _featuredId = uploaded; // what was just uploaded is what the screen shows
    } else if (replaces != null) {
      _replaceFailed =
          true; // the original is untouched; the screen says so rather than a generic failure
      _failure = null;
    }
    await loadPhotos();
    await refresh();
  }

  /// The prompt catalogue and the person's answers (owner, 2026-12-04). Null until loaded.
  PromptBoard? _prompts;
  PromptBoard? get prompts => _prompts;

  Future<void> loadPrompts() async {
    final result = await _client.promptBoard();
    switch (result) {
      case Ok<PromptBoard>(:final value):
        _prompts = value;
      case Failure<PromptBoard>(:final failure):
        _failure = failure.code;
    }
    notifyListeners();
  }

  /// Saves the answers; true when the server accepted them. The board is re-read so the screen shows what is stored.
  Future<bool> savePrompts(List<PromptAnswer> answers) async {
    // With the revision this editor loaded: a newer save from another device is never silently overwritten.
    await _guard(
      () => _client.setPrompts(answers, revision: _prompts?.revision),
    );
    final saved = _failure == null;
    if (saved) await loadPrompts();
    return saved;
  }

  /// True when the last reorder did not save. The photos are re-read, so they show as they really are.
  bool _orderFailed = false;
  bool get orderFailed => _orderFailed;

  /// Sets the order of the live photos (My Photos, owner 2026-12-04). Shown at once, then saved; if the server refuses,
  /// the real order is read back and the screen says so. Order is never approval — the server serves only approved
  /// photos to anybody else, whatever the order.
  Future<void> reorderPhotos(List<String> order) async {
    if (_busy) return;
    final byId = {for (final p in _photos) p.id: p};
    if (order.length != byId.length || !order.every(byId.containsKey)) return;
    _orderFailed = false;
    _photos = [
      for (var i = 0; i < order.length; i++)
        ProfilePhoto(
          id: order[i],
          slot: i,
          url: byId[order[i]]!.url,
          state: byId[order[i]]!.state,
        ),
    ];
    notifyListeners();
    _busy = true;
    notifyListeners();
    final result = await _client.reorderPhotos(order);
    _busy = false;
    if (result is Failure) {
      _orderFailed = true;
      await loadPhotos();
    }
    notifyListeners();
  }

  /// Makes this live photo the MAIN one (first), keeping the others in their order.
  Future<void> makeMainPhoto(String mediaId) => reorderPhotos([
    mediaId,
    for (final p in _photos)
      if (p.id != mediaId) p.id,
  ]);

  /// Moves a live photo one place earlier (-1) or later (+1) — the non-gesture equivalent of dragging.
  Future<void> movePhoto(String mediaId, int by) {
    final ids = [for (final p in _photos) p.id];
    final from = ids.indexOf(mediaId);
    final to = from + by;
    if (from < 0 || to < 0 || to >= ids.length) return Future.value();
    ids
      ..removeAt(from)
      ..insert(to, mediaId);
    return reorderPhotos(ids);
  }

  Future<void> removePhoto(String mediaId) async {
    await _guard(() => _client.removePhoto(mediaId));
    await loadPhotos();
    await refresh();
  }

  /// Moves on from the photo step while a review is outstanding — to Build Your Story.
  void finishPhotos() {
    _advanced = ProfileStep.story;
    notifyListeners();
    loadStory();
  }

  /// Everything the story step shows: photos, answers, and the Secret Spark status.
  Future<void> loadStory() async {
    await loadPhotos();
    await loadPrompts();
    await secret?.load();
  }

  /// Moves on from Build Your Story (optional — nothing is required here).
  void finishStory() {
    _moveOnFrom(ProfileStep.story);
    _advanced ??= _serverStep == ProfileStep.done ? null : ProfileStep.location;
    notifyListeners();
  }

  /// What the last location attempt produced, or null before one was made.
  LocationOutcome? _locationOutcome;
  LocationOutcome? get locationOutcome => _locationOutcome;

  /// Asks the device, posts the result, then re-reads readiness.
  ///
  /// **No coordinate passes through here.** `ProfileClient.updateLocation`
  /// asks the platform and sends it; this holds only the outcome (rule 50).
  Future<void> shareLocation() async {
    _busy = true;
    _failure = null;
    notifyListeners();
    _locationOutcome = await _client.updateLocation();
    _busy = false;
    notifyListeners();
    // On success readiness moves this off the step by itself. On a refusal it
    // does not, which is correct: the person is still on the screen that
    // explains what they just turned down.
    if (_locationOutcome == LocationOutcome.ok) {
      _advanced = null;
      await refresh();
    }
  }

  /// Carries on without a location. An account with no cell is usable; it is
  /// simply not reachable by distance, which the screen said.
  void skipLocation() {
    _advanced = ProfileStep.done;
    notifyListeners();
  }

  /// Back to wherever the server says they are.
  void followServer() {
    _advanced = null;
    notifyListeners();
  }

  Future<void> _guard<T>(Future<Result<T>> Function() call) async {
    _busy = true;
    _failure = null;
    notifyListeners();
    final result = await call();
    if (result case Failure(:final failure)) {
      _failure = failure.code;
    }
    _busy = false;
    notifyListeners();
  }
}
