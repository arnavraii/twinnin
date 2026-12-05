/// On-device photo screening — CR-068 (product owner, 2026-12-01: "PhotoGuard must run locally inside the existing
/// TWINNIN Flutter application").
///
/// **ADVISORY, NEVER AUTHORITATIVE (rule 6).** The phone runs PhotoGuard's existing moderation model (OpenNSFW2) on a
/// photo the person has just chosen, BEFORE it is uploaded, so the person can be told — neutrally — that it may not
/// meet the profile-photo rules. That is all it may do:
///   * the score is NEVER sent to the server, stored, or logged (rule 50: it is a judgement about a photo of a real
///     person, and a client-reported score would invite the server to trust it);
///   * it never approves, rejects or reorders anything — every uploaded photo still arrives `pending_review` and a
///     named human decides (`app.review_media`); a modified app can skip this check entirely, and that changes nothing
///     about what other people can see;
///   * the person may still choose to upload the photo — a false positive (swimwear, a gym photo) must never stop
///     somebody, because the human review is the decision.
/// **Not verification, not biometric.** No face is detected, matched or measured here (rules 12, 64, 65); photo
/// verification stays out of MVP and behind its legal/privacy gate.
library;

/// What the advisory check concluded about one photo.
enum PhotoScreenOutcome {
  /// Nothing to say.
  clear,

  /// The model's score is at or above the advisory threshold: say so, neutrally, and let the person decide.
  mayNotMeetRules,

  /// The check could not run (no model on this platform, a decode failure). Treated exactly like `clear` — the
  /// upload proceeds to human review, which is the real control. Never a reason to block.
  unavailable,
}

/// The advisory threshold: PhotoGuard's own `PHOTOGUARD_NSFW_APPROVE_BELOW` evaluation default (0.15) — at or above
/// it PhotoGuard would not approve without a human. **PROVISIONAL**: PhotoGuard's README says its thresholds are
/// uncalibrated; review when labelled, consented calibration data exists (CR-068). It decides only whether a
/// sentence is shown to the person who chose the photo.
const double photoScreenAdvisoryThreshold = 0.15;

abstract interface class PhotoScreening {
  Future<PhotoScreenOutcome> screen(List<int> bytes);
}

/// Where no model runs (desktop and web review builds, tests): every photo goes straight to human review.
class NoPhotoScreening implements PhotoScreening {
  const NoPhotoScreening();

  @override
  Future<PhotoScreenOutcome> screen(List<int> bytes) async =>
      PhotoScreenOutcome.unavailable;
}
