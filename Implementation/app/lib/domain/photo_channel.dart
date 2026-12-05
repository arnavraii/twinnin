/// Choosing a photo, as seen from Dart.
///
/// The only file that talks to the platform picker. It exists so the rest of the
/// client can treat "choose a photo" as one `Future<PickedPhoto?>` and never
/// learn that an Intent was involved.
///
/// **Android is the only implementation.** iOS gets `PHPickerViewController`
/// when the build moves to macOS; desktop and web are review conveniences
/// (rule 72) and are told so rather than silently hanging.
///
/// **Rule 50.** The bytes are a photograph of a real person. Nothing here logs,
/// and no exception carrying a device path is propagated.
library;

import 'package:flutter/services.dart';

import 'profile.dart';

class PhotoChannel {
  const PhotoChannel();

  static const _channel = MethodChannel('ca.twinnin/photo');

  /// Opens the system picker. Null means the person cancelled, or that this
  /// platform has no picker — the caller treats both as "no photo chosen"
  /// rather than as an error, because from the user's side they are the same.
  Future<PickedPhoto?> pick() async {
    try {
      final result = await _channel.invokeMapMethod<String, dynamic>('pick');
      if (result == null) return null;
      final bytes = result['bytes'];
      final type = result['content_type'];
      if (bytes is! List<int> || type is! String) return null;
      return PickedPhoto(bytes: bytes, contentType: type);
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  /// Whether this platform can choose a photo at all. Asked before the
  /// affordance is drawn, so a reviewer on desktop never sees a button that
  /// cannot work.
  Future<bool> get isSupported async {
    try {
      // `pick` is the only method; probing by calling it would open a picker.
      // The channel's presence is what is actually being asked about.
      await _channel.invokeMethod<void>('unsupported_probe');
      return true;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      // The channel exists and refused an unknown method, which is the answer.
      return true;
    }
  }
}
