/// Where a signed-in session lives between launches.
///
/// TDD 4: *"Local cache stores non-sensitive presentation state and resumable
/// session metadata; server remains canonical."* This is the resumable session
/// metadata, and nothing else is kept here — no profile, no answers, no
/// preferences. The server decides everything; this only lets the app ask again
/// as the same person after the process has died.
///
/// **What is stored is a credential**, so where it is stored matters more than
/// what the API looks like. [SecureSessionStore] is the production
/// implementation and is deliberately the only one that touches a platform
/// store; the in-memory one exists so tests do not need a device.
library;

import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';

/// A stored session: the token, who it belongs to, when it stops working, and
/// the grant that gets a new one.
class StoredSession {
  const StoredSession({
    required this.accessToken,
    required this.refreshToken,
    required this.userId,
    required this.expiresAt,
  });

  final String accessToken;

  /// The refresh grant. **Never logged and never sent anywhere but the auth
  /// service's token endpoint** — `refresh_token` is already a denied field
  /// name in the operational log's check (rule 50).
  final String refreshToken;

  final String userId;

  /// When the access token stops being accepted, as the auth service said —
  /// not as the client guessed. Absent `expires_at`, the caller computes it
  /// from `expires_in` at the moment of issue.
  final DateTime expiresAt;

  /// True once the token is within [margin] of expiry.
  ///
  /// The margin exists because a token that expires during a request has
  /// already failed: the clock that matters is the server's, and a request in
  /// flight takes time. Refreshing slightly early costs one call and removes a
  /// whole class of mid-journey failure.
  bool needsRefresh(
    DateTime now, {
    Duration margin = const Duration(minutes: 2),
  }) => !now.isBefore(expiresAt.subtract(margin));

  Map<String, Object?> toJson() => {
    'access_token': accessToken,
    'refresh_token': refreshToken,
    'user_id': userId,
    'expires_at': expiresAt.toUtc().toIso8601String(),
  };

  static StoredSession? fromJson(Map<String, Object?> json) {
    final access = json['access_token'];
    final refresh = json['refresh_token'];
    final user = json['user_id'];
    final expires = json['expires_at'];
    if (access is! String ||
        refresh is! String ||
        user is! String ||
        expires is! String) {
      return null;
    }
    final at = DateTime.tryParse(expires);
    if (at == null) return null;
    return StoredSession(
      accessToken: access,
      refreshToken: refresh,
      userId: user,
      expiresAt: at,
    );
  }
}

/// Reads and writes the one stored session.
///
/// Every method tolerates failure rather than throwing: a device whose secure
/// store is unavailable must still let someone sign in, and a read that cannot
/// be decoded is treated as no session at all rather than as a crash on launch.
abstract interface class SessionStore {
  Future<StoredSession?> read();
  Future<void> write(StoredSession session);
  Future<void> clear();
}

/// For tests, and for a build that deliberately keeps nothing.
class MemorySessionStore implements SessionStore {
  StoredSession? _session;

  @override
  Future<StoredSession?> read() async => _session;

  @override
  Future<void> write(StoredSession session) async => _session = session;

  @override
  Future<void> clear() async => _session = null;
}

/// Encodes and decodes the stored form, without saying where it is kept.
///
/// Split out so the platform store and the tests agree on the format, and so a
/// malformed or tampered value is rejected in one place.
abstract class CodecSessionStore implements SessionStore {
  Future<String?> readRaw();
  Future<void> writeRaw(String value);
  Future<void> clearRaw();

  @override
  Future<StoredSession?> read() async {
    try {
      final raw = await readRaw();
      if (raw == null || raw.isEmpty) return null;
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, Object?>) return null;
      return StoredSession.fromJson(decoded);
    } catch (_) {
      // A store that cannot be read is the same as an empty one. It must never
      // be the reason the app will not start.
      return null;
    }
  }

  @override
  Future<void> write(StoredSession session) async {
    try {
      await writeRaw(jsonEncode(session.toJson()));
    } catch (_) {
      // The session stays usable in memory for this run; only resume is lost.
    }
  }

  @override
  Future<void> clear() async {
    try {
      await clearRaw();
    } catch (_) {}
  }
}

/// The platform's own secure store, over a method channel.
///
/// Android keeps the value encrypted with a key held in the **Android
/// Keystore** (`SessionStore.kt`), which is hardware-backed where the device
/// provides it. **iOS gets the Keychain equivalent when the build moves to
/// macOS** — until then this returns nothing there rather than silently
/// writing a credential somewhere weaker, and the app behaves as it does today:
/// sign in each launch. Desktop and web are review conveniences (rule 72) and
/// are treated the same way.
///
/// **Rule 50.** Nothing in this class logs. The value is a session token, and a
/// logged one is an exported credential.
class SecureSessionStore extends CodecSessionStore {
  SecureSessionStore({MethodChannel? channel})
    : _channel = channel ?? const MethodChannel('ca.twinnin/session');

  final MethodChannel _channel;

  @override
  Future<String?> readRaw() async {
    try {
      return await _channel.invokeMethod<String>('read');
    } on MissingPluginException {
      // No platform implementation here. Not an error: it is the honest state
      // of iOS and desktop today.
      return null;
    } on PlatformException {
      return null;
    }
  }

  @override
  Future<void> writeRaw(String value) async {
    try {
      await _channel.invokeMethod<bool>('write', {'value': value});
    } on MissingPluginException {
      // Nothing is stored, so nothing resumes. Better than a credential in a
      // place this class cannot vouch for.
    } on PlatformException {
      // Same reasoning.
    }
  }

  @override
  Future<void> clearRaw() async {
    try {
      await _channel.invokeMethod<bool>('clear');
    } on MissingPluginException {
      // Nothing was stored.
    } on PlatformException {
      // Nothing can be done about it, and failing to sign out locally must not
      // prevent signing out on the server.
    }
  }
}
