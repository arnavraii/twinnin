/// CR-085 (owner, 2026-12-11): VIDEO SELFIE VERIFICATION — the person's own side, built DISABLED.
///
/// Every fact here is the SERVER's (rule 6): what is available, the notice versions, the prompts, the state and
/// "photo verified". The app records nothing about who someone is: it shows the server's answer and sends the
/// capture to a server-named, private place. There are TWO SEPARATE consents — verification (required to verify)
/// and AI training (optional, never a condition) — and withdrawing either is never blocked (rule 57).
///
/// "Photo verified" is its own concept (rule 64): it never says anything about age eligibility or identity.
library;

import 'dart:typed_data';

import 'api_transport.dart';
import 'result.dart';

/// The two consents, as the server names them.
enum VerificationConsent {
  video('video_verification'),
  training('ai_training');

  const VerificationConsent(this.wire);
  final String wire;
}

/// Where the person's verification stands, as the server says.
enum VerificationState {
  none,
  issued,
  captured,
  approved,
  rejected,
  expired,
  withdrawn,
}

class VerificationStatus {
  const VerificationStatus({
    required this.videoAvailable,
    this.trainingOffered = false,
    required this.trainingAvailable,
    required this.rewardAvailable,
    required this.photoVerified,
    required this.state,
    required this.videoConsent,
    required this.trainingConsent,
    this.captureSeconds,
    this.videoNoticeVersion,
    this.trainingNoticeVersion,
    this.rejectReason,
    this.reward,
    this.capturesKept = 0,
    this.capturesTrainingAllowed = 0,
    this.devErase = false,
  });

  /// Unread or malformed: nothing is available and nothing is verified (fails closed).
  static const closed = VerificationStatus(
    videoAvailable: false,
    trainingAvailable: false,
    rewardAvailable: false,
    photoVerified: false,
    state: VerificationState.none,
    videoConsent: false,
    trainingConsent: false,
  );

  factory VerificationStatus.fromJson(Map<String, dynamic> j) {
    bool f(String k) => j[k] == true;
    return VerificationStatus(
      videoAvailable: f('video_available'),
      trainingOffered: f('training_offered'),
      trainingAvailable: f('training_available'),
      rewardAvailable: f('reward_available'),
      photoVerified: f('photo_verified'),
      state: VerificationState.values.firstWhere(
        (s) => s.name == j['state'],
        orElse: () => VerificationState.none,
      ),
      videoConsent: f('video_consent'),
      trainingConsent: f('training_consent'),
      captureSeconds: (j['capture_seconds'] as num?)?.toInt(),
      videoNoticeVersion: (j['video_notice_version'] as num?)?.toInt(),
      trainingNoticeVersion: (j['training_notice_version'] as num?)?.toInt(),
      rejectReason: j['reject_reason'] as String?,
      reward: j['reward'] as String?,
      capturesKept: (j['captures_kept'] as num?)?.toInt() ?? 0,
      capturesTrainingAllowed:
          (j['captures_training_allowed'] as num?)?.toInt() ?? 0,
      devErase: f('dev_erase'),
    );
  }

  final bool videoAvailable;

  /// CR-086: the optional AI-training consent is OFFERED (as in production) whenever verification is open.
  final bool trainingOffered;

  /// Whether contributions are actually COLLECTED now (needs every legal key — none is recorded).
  final bool trainingAvailable;
  final bool rewardAvailable;
  final bool photoVerified;
  final VerificationState state;
  final bool videoConsent;
  final bool trainingConsent;
  final int? captureSeconds;
  final int? videoNoticeVersion;
  final int? trainingNoticeVersion;

  /// The reviewer's reason code for a rejection — shown as a sentence, never raw.
  final String? rejectReason;

  /// `eligible` or `redeemed`; null when there is no reward.
  final String? reward;

  /// CR-087: how many of the person's own capture parts are kept, and how many they allow for AI training.
  final int capturesKept;
  final int capturesTrainingAllowed;

  /// 0144: the DEV-only test reset exists here (only on a database marked `dev`, the server's own answer).
  final bool devErase;

  /// Waiting for a human: nothing to do but wait.
  bool get pending => state == VerificationState.captured;
}

/// One guided capture the server issued.
class VerificationAttempt {
  const VerificationAttempt({
    required this.id,
    required this.prompts,
    required this.captureSeconds,
  });

  final String id;

  /// `centre`, then `left`/`right`/`up`/`down` in the server's order.
  final List<String> prompts;
  final int captureSeconds;
}

/// The two parts of a capture (CR-086): the automatically taken selfie and the guided video, with allow-listed
/// technical facts only — never an identifier.
class VerificationParts {
  const VerificationParts({
    required this.selfie,
    required this.selfieType,
    required this.video,
    required this.videoType,
    required this.meta,
  });

  final Uint8List selfie;
  final String selfieType;
  final Uint8List video;
  final String videoType;
  final Map<String, Object> meta;
}

abstract interface class VerificationClient {
  Future<Result<VerificationStatus>> status();
  Future<Result<void>> consent(VerificationConsent kind, int noticeVersion);
  Future<Result<void>> withdraw(VerificationConsent kind);
  Future<Result<VerificationAttempt>> start();
  Future<Result<void>> submit(String attemptId, VerificationParts parts);
  Future<Result<DateTime>> redeemReward();

  /// 0144: DEV-only test reset of the caller's own verification. The server refuses it outside DEV.
  Future<Result<void>> devErase();
}

class HttpVerificationClient implements VerificationClient {
  HttpVerificationClient(this._api);

  final ApiTransport _api;

  Future<Result<Map<String, dynamic>>> _call(Map<String, dynamic> body) =>
      _api.callFunction('verification', body: body);

  @override
  Future<Result<VerificationStatus>> status() async =>
      (await _call({'action': 'status'})).map(VerificationStatus.fromJson);

  @override
  Future<Result<void>> consent(
    VerificationConsent kind,
    int noticeVersion,
  ) async => (await _call({
    'action': 'consent',
    'kind': kind.wire,
    'notice_version': noticeVersion,
  })).map((_) {});

  @override
  Future<Result<void>> withdraw(VerificationConsent kind) async =>
      (await _api.callFunction(
        'verification-withdraw',
        body: {'kind': kind.wire},
      )).map((_) {});

  @override
  Future<Result<VerificationAttempt>> start() async =>
      (await _call({'action': 'start'})).map(
        (j) => VerificationAttempt(
          id: j['attempt_id'] as String,
          prompts: [
            for (final p in (j['prompts'] as List? ?? const [])) p as String,
          ],
          captureSeconds: (j['capture_seconds'] as num?)?.toInt() ?? 6,
        ),
      );

  Future<Result<void>> _put(
    String attemptId,
    String part,
    Uint8List bytes,
    String type,
  ) async {
    final slot = await _call({
      'action': 'upload',
      'attempt_id': attemptId,
      'content_type': type,
      'part': part,
    });
    switch (slot) {
      case Failure<Map<String, dynamic>>(:final failure):
        return Result.failure(failure);
      case Ok<Map<String, dynamic>>(:final value):
        final sent = await _api.putBytes(
          value['upload_url'] as String,
          bytes,
          contentType: type,
        );
        return sent
            ? const Result.ok(null)
            : const Result.failure(
                DomainFailure(
                  kind: FailureKind.unavailable,
                  code: 'upload_failed',
                ),
              );
    }
  }

  @override
  Future<Result<void>> submit(String attemptId, VerificationParts parts) async {
    final selfie = await _put(
      attemptId,
      'selfie',
      parts.selfie,
      parts.selfieType,
    );
    if (selfie is Failure<void>) return selfie;
    final video = await _put(attemptId, 'video', parts.video, parts.videoType);
    if (video is Failure<void>) return video;
    return (await _call({
      'action': 'confirm',
      'attempt_id': attemptId,
      'byte_size': parts.video.length,
      'selfie_byte_size': parts.selfie.length,
      'meta': parts.meta,
    })).map((_) {});
  }

  @override
  Future<Result<DateTime>> redeemReward() async => (await _call({
    'action': 'redeem',
  })).map((j) => DateTime.parse(j['ends_at'] as String).toLocal());

  @override
  Future<Result<void>> devErase() async =>
      (await _call({'action': 'erase'})).map((_) {});
}
