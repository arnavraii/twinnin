/// SECRET SPARK — the client side (TWINNIN_CHEMISTRY_STORIES_README §5; 0127).
///
/// One optional PRIVATE, non-explicit photo. Everything that matters is decided by the server on every request
/// (`app.secret_spark_access`): this client only asks. It holds no image, no path and no link beyond the moment one is
/// shown; a view link lives 60 seconds and is never cached, logged or sent anywhere (rule 47, 50).
library;

import 'api_transport.dart';
import 'profile.dart';
import 'result.dart';

/// The owner's Secret Spark as the server describes it.
enum SecretSparkState { none, pendingReview, approved, rejected }

class SecretSparkShare {
  const SecretSparkShare({
    required this.connectionId,
    required this.displayName,
  });

  /// Null where the chat is no longer unlocked (the share no longer reads).
  final String? connectionId;
  final String displayName;
}

class SecretSparkStatus {
  const SecretSparkStatus({
    required this.state,
    this.shares = const [],
    this.ownUrl,
  });

  final SecretSparkState state;

  /// Connections it is shared with RIGHT NOW (for this image version).
  final List<SecretSparkShare> shares;

  /// A 60-second link to the OWNER's own image while it waits or is approved. Never another person's.
  final String? ownUrl;

  static SecretSparkState stateFrom(String? wire) => switch (wire) {
    'pending_review' => SecretSparkState.pendingReview,
    'approved' => SecretSparkState.approved,
    'rejected' => SecretSparkState.rejected,
    _ => SecretSparkState.none,
  };
}

class SecretSparkClient {
  const SecretSparkClient(this._transport);

  final ApiTransport _transport;

  Future<Result<SecretSparkStatus>> status() async {
    final res = await _transport.callFunction(
      'secret-spark-status',
      body: const {},
    );
    return res.map(
      (json) => SecretSparkStatus(
        state: SecretSparkStatus.stateFrom(json['state'] as String?),
        ownUrl: json['url'] as String?,
        shares: [
          for (final g in (json['grants'] as List<dynamic>? ?? const []))
            SecretSparkShare(
              connectionId:
                  (g as Map<String, dynamic>)['connection_id'] as String?,
              displayName: g['display_name'] as String? ?? '',
            ),
        ],
      ),
    );
  }

  /// Claims an upload into the PRIVATE bucket, PUTs the bytes, confirms. The server's photo publication policy decides
  /// whether it is approved at once (CR-071) — approved means SHAREABLE, never visible: nobody sees it without a share
  /// after chat unlock. The client sends no screening signal (CR-073). A previous image is retired and every share of
  /// it revoked by the server, in one transaction.
  Future<Result<void>> upload(PickedPhoto photo) async {
    final claim = await _transport.callFunction(
      'secret-spark-slot',
      body: {
        'content_type': photo.contentType,
        'byte_size': photo.bytes.length,
      },
    );
    switch (claim) {
      case Failure<Map<String, dynamic>>(:final failure):
        return Result.failure(failure);
      case Ok<Map<String, dynamic>>(:final value):
        final sent = await _transport.putBytes(
          value['upload_url'] as String,
          photo.bytes,
          contentType: photo.contentType,
        );
        if (!sent) {
          return const Result.failure(
            DomainFailure(kind: FailureKind.unavailable, code: 'upload_failed'),
          );
        }
        final done = await _transport.callFunction(
          'secret-spark-confirm',
          body: {'media_id': value['media_id']},
        );
        return done.map((_) {});
    }
  }

  Future<Result<void>> remove() async => (await _transport.callFunction(
    'secret-spark-remove',
    body: const {},
  )).map((_) {});

  /// Shares the APPROVED image with one connection whose chat is unlocked. The server checks both.
  Future<Result<void>> share(String connectionId) async =>
      (await _transport.callFunction(
        'secret-spark-grant',
        body: {'connection_id': connectionId},
      )).map((_) {});

  /// Withdraws a share. Never refused.
  Future<Result<void>> withdraw(String connectionId) async =>
      (await _transport.callFunction(
        'secret-spark-revoke',
        body: {'connection_id': connectionId},
      )).map((_) {});

  /// The connections that have shared a Secret Spark with ME right now.
  Future<Result<Set<String>>> sharedWithMe() async {
    final res = await _transport.callFunction(
      'secret-spark-shared',
      body: const {},
    );
    return res.map(
      (json) => {
        for (final c in (json['connections'] as List<dynamic>? ?? const []))
          c as String,
      },
    );
  }

  /// A 60-second link to a Secret Spark shared with me on this connection, or a failure (one answer for every "no").
  Future<Result<String>> view(String connectionId) async {
    final res = await _transport.callFunction(
      'secret-spark-view',
      body: {'connection_id': connectionId},
    );
    return res.map((json) => json['url'] as String);
  }
}
