/// Asking the device roughly where it is.
///
/// CR-040. The only file that talks to the platform's location API. It exists so
/// the rest of the client can treat "where are they" as one call with three
/// outcomes and never learn that a permission prompt was involved.
///
/// **Coarse only.** The Android manifest declares `ACCESS_COARSE_LOCATION` and
/// nothing finer, so this cannot be widened from Dart. The server quantises
/// whatever arrives to the active cell size and discards it, so a better fix
/// would be thrown away anyway (FDD E2, rule 43).
///
/// **Rule 50.** A coordinate is a user location value. Nothing here logs, and no
/// coordinate is cached, persisted or put in an exception message — it is passed
/// to the one endpoint that consumes it and then forgotten.
///
/// **Android is the only implementation.** iOS gets `CLLocationManager` when the
/// build moves to macOS; desktop and web are review conveniences (rule 72) and
/// are told so rather than silently hanging.
library;

import 'package:flutter/services.dart';

/// What the device said.
///
/// Three outcomes rather than a nullable coordinate, because the product says
/// something different for each: a refusal is a decision to respect, and an
/// unavailable fix is a condition worth retrying.
enum LocationOutcome {
  /// A coarse position is available.
  ok,

  /// The person said no. Not an error.
  denied,

  /// Permission is granted but the platform has no fix to give — or this
  /// platform has no location API at all.
  unavailable,
}

class DeviceLocation {
  const DeviceLocation(this.outcome, {this.latitude, this.longitude});

  const DeviceLocation.denied()
    : outcome = LocationOutcome.denied,
      latitude = null,
      longitude = null;

  const DeviceLocation.unavailable()
    : outcome = LocationOutcome.unavailable,
      latitude = null,
      longitude = null;

  final LocationOutcome outcome;

  /// Present only on [LocationOutcome.ok]. Transient: it goes to the server and
  /// is not kept.
  final double? latitude;
  final double? longitude;

  bool get hasFix =>
      outcome == LocationOutcome.ok && latitude != null && longitude != null;
}

class LocationChannel {
  const LocationChannel();

  static const _channel = MethodChannel('ca.twinnin/location');

  /// Whether permission is already granted. Asked so a screen can tell
  /// "never asked" from "asked and refused" without asking again.
  Future<bool> get hasPermission async {
    try {
      return await _channel.invokeMethod<bool>('has_permission') ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  /// Requests permission if needed, then returns a coarse fix.
  ///
  /// A platform with no implementation answers [LocationOutcome.unavailable]
  /// rather than throwing: a reviewer on desktop should see the screen behave,
  /// not a crash.
  Future<DeviceLocation> request() async {
    Map<String, dynamic>? result;
    try {
      result = await _channel.invokeMapMethod<String, dynamic>('request');
    } on MissingPluginException {
      return const DeviceLocation.unavailable();
    } on PlatformException {
      return const DeviceLocation.unavailable();
    }
    if (result == null) return const DeviceLocation.unavailable();

    switch (result['status']) {
      case 'ok':
        final lat = result['latitude'];
        final lon = result['longitude'];
        if (lat is! num || lon is! num) {
          return const DeviceLocation.unavailable();
        }
        return DeviceLocation(
          LocationOutcome.ok,
          latitude: lat.toDouble(),
          longitude: lon.toDouble(),
        );
      case 'denied':
        return const DeviceLocation.denied();
      default:
        return const DeviceLocation.unavailable();
    }
  }
}
