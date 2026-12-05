/// The browser hand-off, as seen from Dart.
///
/// This is the only file that talks to the platform. It exists so that the rest
/// of the client can treat "sign in with a provider" as one `Future<String?>`
/// and never learn that an Intent was involved.
///
/// **Android is the only implementation.** iOS gets an equivalent `ASWebAuth`
/// path when the build moves to macOS; desktop and web are review conveniences
/// (rule 72) and are told so explicitly rather than silently hanging. A caller
/// that gets [OAuthUnsupported] hides the affordance — it does not fall back to
/// a pointer-only or desktop-shaped flow.
///
/// **Rule 50.** The value returned here contains an access token in its
/// fragment. It is a credential: it is never logged, never recorded as an
/// analytics property and never carried in a failure code. Nothing in this file
/// writes to [log] for that reason.
library;

import 'dart:async';

import 'package:flutter/services.dart';

/// Raised where no platform implementation exists.
class OAuthUnsupported implements Exception {
  const OAuthUnsupported();
}

class OAuthChannel {
  const OAuthChannel();

  static const _channel = MethodChannel('ca.twinnin/oauth');

  /// Whether the running platform can perform the hand-off at all.
  ///
  /// Asked before the affordance is drawn, so a desktop reviewer never sees a
  /// button that cannot work.
  Future<bool> get isSupported async {
    try {
      // `ping`, never `takePending`: the latter consumes a callback that
      // arrived while Dart was not listening, and a support probe must not be
      // the thing that throws a sign-in away.
      await _channel.invokeMethod<bool>('ping');
      return true;
    } on MissingPluginException {
      return false;
    } catch (_) {
      return false;
    }
  }

  /// Opens [url] in the system browser and completes with the callback URI, or
  /// `null` if the user came back without finishing.
  ///
  /// There is deliberately **no timeout**. The user may need to recover a
  /// password or approve on another device, and a client-side deadline that
  /// fires mid-flow would cancel a sign-in that was about to succeed.
  Future<String?> authorize(String url) async {
    try {
      return await _channel.invokeMethod<String>('start', {'url': url});
    } on MissingPluginException {
      throw const OAuthUnsupported();
    }
  }
}
