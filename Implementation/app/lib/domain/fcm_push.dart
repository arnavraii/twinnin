/// fcm_push.dart — the ONLY file in this client that imports Firebase.
///
/// Everything else talks to `PushTokens`. The same arrangement as
/// `livekit_media.dart`, and for the same two reasons: a vendor change touches
/// one file, and every other file remains testable without the SDK.
///
/// NO PRIVILEGED CREDENTIAL IS HERE OR ANYWHERE IN THIS BUNDLE.
/// `google-services.json` carries the project's ids and a client API key, which
/// identify the app and cannot send anything. The identity that can SEND a push
/// is a Google service account that is never keyed and never downloaded (M8-C
/// decision, option B), and it lives only where Google can attest the runtime
/// asking for it. A client that could send a push could send one to anybody.
///
/// WHAT THIS FILE RECEIVES is a title already written by the server and routing
/// ids that grant nothing. It has no access to message content and no way to
/// acquire any.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

import 'push.dart';

/// Handles a message delivered while the app is terminated or backgrounded.
///
/// REQUIRED TO BE A TOP-LEVEL FUNCTION: the platform spins up a separate
/// isolate with no access to the running app's state, so anything captured here
/// would be unavailable anyway. It deliberately does nothing. The system posts
/// the notification from the `notification` block without our help, and doing
/// work here would mean doing it with no session, no network guarantee and no
/// surface to show a result on.
@pragma('vm:entry-point')
Future<void> twinninBackgroundHandler(RemoteMessage message) async {}

class FirebasePushTokens implements PushTokens {
  FirebasePushTokens._(this._messaging) {
    // ONE SOURCE FOR THE TOKEN, whether it is the first one or a rotation, so
    // a first read and a refresh weeks later travel the same path — the
    // arrangement least likely to end with a device registered once and never
    // updated.
    //
    // DELIBERATELY THE DEPRECATED API. See `token()` for the evidence.
    // ignore: deprecated_member_use
    _messaging.onTokenRefresh.listen((token) {
      _latest = token;
      _refreshes.add(token);
    });
    FirebaseMessaging.onMessageOpenedApp.listen((m) => _opens.add(_toOpen(m)));
    FirebaseMessaging.onMessage.listen((m) => _foreground.add(_toOpen(m)));
    // THE COLD-START TAP. A notification that launched the app was delivered
    // before anything here could be listening, and it is the single most
    // important one to honour: the person tapped it and expects to arrive
    // somewhere. It is replayed into the same stream so the rest of the app has
    // one path rather than two.
    unawaited(
      _messaging.getInitialMessage().then((m) {
        if (m != null) _opens.add(_toOpen(m));
      }),
    );
  }

  /// Initializes Firebase and returns the transport.
  ///
  /// Throws if the platform configuration is missing, which is the correct
  /// outcome: a build that believes it has push and does not is worse than one
  /// that fails at startup and says why.
  static Future<PushTokens> create() async {
    await Firebase.initializeApp();
    FirebaseMessaging.onBackgroundMessage(twinninBackgroundHandler);
    return FirebasePushTokens._(FirebaseMessaging.instance);
  }

  final FirebaseMessaging _messaging;
  String? _latest;
  final _refreshes = StreamController<String>.broadcast();
  final _opens = StreamController<PushOpen>.broadcast();
  final _foreground = StreamController<PushOpen>.broadcast();

  static PushOpen _toOpen(RemoteMessage m) => PushOpen(
    notificationClass: m.data['class']?.toString() ?? 'unknown',
    conversationId: m.data['conversation_id']?.toString(),
  );

  @override
  Future<PushPermission> requestPermission() async {
    final settings = await _messaging.requestPermission();
    return switch (settings.authorizationStatus) {
      AuthorizationStatus.authorized ||
      AuthorizationStatus.provisional => PushPermission.granted,
      AuthorizationStatus.denied => PushPermission.denied,
      _ => PushPermission.undetermined,
    };
  }

  @override
  Future<PushPermission> currentPermission() async {
    final settings = await _messaging.getNotificationSettings();
    return switch (settings.authorizationStatus) {
      AuthorizationStatus.authorized ||
      AuthorizationStatus.provisional => PushPermission.granted,
      AuthorizationStatus.denied => PushPermission.denied,
      _ => PushPermission.undetermined,
    };
  }

  @override
  Future<String?> token() async {
    if (_latest != null) return _latest;

    // WHY THE DEPRECATED CALL, ON EVIDENCE RATHER THAN PREFERENCE.
    //
    // firebase_messaging 17 deprecates `getToken()` in favour of `register()` +
    // `onRegistered`, which hand back a FIREBASE INSTALLATION ID rather than an
    // FCM registration token — 22 characters instead of ~160. That path was
    // built first and taken all the way to a handset:
    //
    //   * the device registered and our server stored the FID;
    //   * FCM ACCEPTED a send addressed to it, twice, returning real message
    //     ids of the form `projects/twinnin-513703/messages/0:17947...`;
    //   * and NOTHING EVER ARRIVED. Nine notifications were posted on that
    //     handset during the window and none were ours, with no FCM activity
    //     logged for the app at all.
    //
    // So a 200 and a message id from FCM are NOT delivery, which is worth
    // knowing independently of this choice: any gate that treats the provider's
    // acceptance as proof of arrival can be satisfied by a path that delivers
    // nothing. The registration-token path was then proven to arrive.
    //
    // Deprecated and working beats current and silent. When the plugin's FID
    // path demonstrably delivers, this goes back — with the same evidence on a
    // device, not on a release note.
    try {
      // ignore: deprecated_member_use
      final token = await _messaging.getToken();
      _latest = token;
      return token;
    } catch (error) {
      // NO PLAY SERVICES, or a registration the platform refused. Null rather
      // than an exception: being unreachable by push is a state this product
      // handles deliberately, and it is not an error to show anybody. The
      // reason is traced in debug builds, because "no token" with no reason is
      // the hardest version of this to diagnose on a device — it is how the
      // installation-id opt-in above was found.
      if (kDebugMode) debugPrint('twinnin.push register_failed $error');
      return null;
    }
  }

  @override
  Stream<String> get tokenRefreshes => _refreshes.stream;

  @override
  Stream<PushOpen> get opens => _opens.stream;

  @override
  Stream<PushOpen> get foregroundMessages => _foreground.stream;

  @override
  Future<void> discard() async {
    try {
      // ignore: deprecated_member_use
      await _messaging.deleteToken();
      _latest = null;
    } catch (_) {
      // Already gone, or no Play services. Either way there is nothing to
      // revoke here, and the server-side revocation is the one that matters.
    }
  }
}
