/// Secret Spark, as state (0127). It holds what the server last said and the person's in-progress pick; it decides
/// NOTHING — review, sharing and every view are the server's (`app.secret_spark_access`). No on-device screening
/// (CR-073: PhotoGuard removed from the app); moderation is the server's.
library;

import 'package:flutter/foundation.dart';

import '../../domain/profile.dart';
import '../../domain/result.dart';
import '../../domain/secret_spark.dart';

class SecretSparkController extends ChangeNotifier {
  SecretSparkController({
    required SecretSparkClient client,
    required Future<PickedPhoto?> Function() pick,
  }) : _client = client,
       _pick = pick;

  final SecretSparkClient _client;
  final Future<PickedPhoto?> Function() _pick;

  SecretSparkStatus? _status;
  SecretSparkStatus? get status => _status;

  bool _busy = false;
  bool get busy => _busy;

  /// The last operation did not succeed (an upload, a share). Said neutrally; never why.
  String? _failure;
  String? get failure => _failure;

  /// Connections that have shared a Secret Spark with me right now.
  Set<String> _sharedWithMe = const {};
  Set<String> get sharedWithMe => _sharedWithMe;

  Future<void> load() async {
    final result = await _client.status();
    if (result case Ok<SecretSparkStatus>(:final value)) _status = value;
    notifyListeners();
  }

  Future<void> loadSharedWithMe() async {
    final result = await _client.sharedWithMe();
    if (result case Ok<Set<String>>(:final value)) _sharedWithMe = value;
    notifyListeners();
  }

  Future<void> _run(Future<Result<void>> Function() call) async {
    _busy = true;
    _failure = null;
    notifyListeners();
    final result = await call();
    if (result case Failure(:final failure)) {
      _failure = failure.code;
    }
    _busy = false;
    await load();
  }

  /// Add or REPLACE: pick, upload. A replacement starts with no shares (the server revokes them).
  Future<void> addOrReplace() async {
    if (_busy) return;
    _busy = true;
    notifyListeners();
    final picked = await _pick();
    _busy = false;
    if (picked == null) {
      notifyListeners();
      return;
    }
    await _run(() => _client.upload(picked));
  }

  Future<void> remove() => _run(_client.remove);

  Future<void> share(String connectionId) =>
      _run(() => _client.share(connectionId));

  Future<void> withdraw(String connectionId) =>
      _run(() => _client.withdraw(connectionId));

  /// A 60-second link to a Secret Spark shared with me on this connection, or null (one answer for every "no").
  Future<String?> view(String connectionId) async {
    final result = await _client.view(connectionId);
    return switch (result) {
      Ok<String>(:final value) => value,
      Failure<String>() => null,
    };
  }
}
