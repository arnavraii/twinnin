/// Secret Spark, as state (0127). It holds what the server last said and the person's in-progress pick; it decides
/// NOTHING — review, sharing and every view are the server's (`app.secret_spark_access`). PhotoGuard screens a pick ON
/// THE DEVICE first, exactly as for profile photos: ADVISORY only, its score never sent, stored or logged (CR-068).
library;

import 'package:flutter/foundation.dart';

import '../../domain/photo_screening.dart';
import '../../domain/profile.dart';
import '../../domain/result.dart';
import '../../domain/secret_spark.dart';

class SecretSparkController extends ChangeNotifier {
  SecretSparkController({
    required SecretSparkClient client,
    required Future<PickedPhoto?> Function() pick,
    PhotoScreening screening = const NoPhotoScreening(),
  }) : _client = client,
       _pick = pick,
       _screening = screening;

  final SecretSparkClient _client;
  final Future<PickedPhoto?> Function() _pick;
  final PhotoScreening _screening;

  SecretSparkStatus? _status;
  SecretSparkStatus? get status => _status;

  bool _busy = false;
  bool get busy => _busy;

  /// The last operation did not succeed (an upload, a share). Said neutrally; never why.
  String? _failure;
  String? get failure => _failure;

  /// A pick the device check advised about — held, NOT uploaded, until the person decides.
  PickedPhoto? _held;
  PickedPhoto? get held => _held;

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

  /// Add or REPLACE: pick, screen on the device, upload. A replacement starts with no shares (the server revokes them).
  Future<void> addOrReplace() async {
    if (_busy) return;
    _busy = true;
    _held = null;
    notifyListeners();
    final picked = await _pick();
    _busy = false;
    if (picked == null) {
      notifyListeners();
      return;
    }
    if (await _screening.screen(picked.bytes) ==
        PhotoScreenOutcome.mayNotMeetRules) {
      _held = picked;
      notifyListeners();
      return;
    }
    await _run(() => _client.upload(picked));
  }

  Future<void> useHeld() async {
    final held = _held;
    if (held == null || _busy) return;
    _held = null;
    await _run(() => _client.upload(held));
  }

  Future<void> chooseAnother() async {
    _held = null;
    notifyListeners();
    await addOrReplace();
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
