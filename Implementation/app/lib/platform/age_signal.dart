/// The platform age-signal boundary — Apple's Declared Age Range API and Google
/// Play's Age Signals API.
///
/// **What this file is allowed to do: ask, and report what came back.**
///
/// It is not allowed to decide anything (rule 66). The server evaluates, and
/// trust is derived server-side — so there is no `trusted` flag produced here,
/// and nothing in [PlatformAgeSignal] can be set by a caller to claim one.
///
/// Four things the design holds, each of which is easy to get wrong:
///
/// * Both platforms return an age **range**, never a birthdate. The model says
///   `band`, not `age`, so there is no field to accidentally compare for equality
///   against a declared date — which CR-027 decision D explicitly forbids.
/// * An **unavailable** signal is **not** a negative signal. It is returned as
///   [AgeSignalAvailability.unavailable] and the server continues through the
///   configured policy. Failing a user because their OS declined to answer would
///   be a bug with a compliance shape.
/// * The value is **never persisted on the device and never rendered.** It is
///   held for the duration of one request. Google Play's terms prohibit long-term
///   storage of age data, and the surest way to honour that on a client is to
///   have nowhere to put it.
/// * On a platform with no such API — Windows, web, the emulator — the answer is
///   [AgeSignalAvailability.unsupported], which is again not a negative signal.
///
/// **No native integration is wired yet, and that is deliberate.** Both APIs are
/// gated behind platform review and store configuration, which is M11/M12 work;
/// wiring a half-configured call now would produce `unavailable` from a bug
/// rather than from the platform, and the two are indistinguishable downstream.
/// The boundary exists so that the server contract is exercised today and the
/// native call has exactly one place to land.
library;

import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';

import '../domain/eligibility.dart';

abstract final class PlatformAgeSignals {
  /// Asks the platform. Never throws: a failure to read a signal is an
  /// [AgeSignalAvailability.unavailable], because an exception here would
  /// otherwise block an eligible adult from finishing sign-up.
  static Future<PlatformAgeSignal> read() async {
    try {
      return switch (_host) {
        _Host.ios => const PlatformAgeSignal(
          source: AgeSignalSource.appleDeclaredAgeRange,
          // Pending the native channel. See the library comment: reporting
          // `unavailable` from an unwired call is honest, and the server treats
          // it exactly as it treats a platform that declined — it continues
          // through policy rather than blocking.
          availability: AgeSignalAvailability.unavailable,
        ),
        _Host.android => const PlatformAgeSignal(
          source: AgeSignalSource.googlePlayAgeSignals,
          availability: AgeSignalAvailability.unavailable,
        ),
        // Windows, web, macOS, Linux. No such API exists.
        _Host.other => const PlatformAgeSignal(
          source: AgeSignalSource.none,
          availability: AgeSignalAvailability.unsupported,
        ),
      };
    } catch (_) {
      return const PlatformAgeSignal(
        source: AgeSignalSource.none,
        availability: AgeSignalAvailability.unavailable,
      );
    }
  }

  static _Host get _host {
    if (kIsWeb) return _Host.other;
    if (Platform.isIOS) return _Host.ios;
    if (Platform.isAndroid) return _Host.android;
    return _Host.other;
  }
}

enum _Host { ios, android, other }
