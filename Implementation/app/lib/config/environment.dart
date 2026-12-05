/// Environment and configuration.
///
/// Values arrive by `--dart-define` and **never** from a committed file. The
/// defaults are deliberately empty, which puts the app in [AppEnvironment.offline]
/// — a fully navigable build backed by in-memory fixtures and no network at all.
/// That is the mode the visual-fidelity checkpoint runs in.
///
/// Three constraints this file exists to hold:
///
/// * **No production credentials, ever** (rule 59). [assertNotProduction] throws
///   rather than warns.
/// * **Region pinning is caller-asserted** (CR-026). Every request carries
///   `x-region: ca-central-1`; the server guard fails closed if it is absent or
///   wrong. The client cannot choose a region, so the value is a constant.
/// * The backend is reachable only through [AppConfig], so there is exactly one
///   place that knows a URL.
library;

import 'dart:convert';

import 'package:flutter/foundation.dart' show kReleaseMode;

enum AppEnvironment {
  /// No backend configured. In-memory fixtures, no network. The default.
  offline,

  /// The DEV Supabase project — `ca-central-1`, synthetic data only.
  dev,
}

class AppConfig {
  const AppConfig({
    required this.environment,
    required this.apiBaseUrl,
    required this.publishableKey,
  });

  final AppEnvironment environment;
  final String apiBaseUrl;
  final String publishableKey;

  /// The only region the client may assert. D-b / CR-004: a single Canadian
  /// primary region, not multi-region, so this is a constant rather than a
  /// setting (CR-026).
  static const region = 'ca-central-1';

  static const _url = String.fromEnvironment('TWINNIN_API_URL');
  static const _key = String.fromEnvironment('TWINNIN_PUBLISHABLE_KEY');

  /// What the build is FOR: '' or 'dev' (the DEV project), 'beta', 'production'.
  static const _target = String.fromEnvironment('TWINNIN_BUILD_TARGET');

  /// Sign in with Apple is offered ONLY when the build says the provider is configured
  /// (`--dart-define=TWINNIN_APPLE_SIGNIN=enabled`). The Supabase Apple provider needs an Apple Developer account
  /// (Services ID + signing key) that does not exist yet; until it does the button is ABSENT, never a control that
  /// fails. iOS-only regardless (the router checks the platform).
  static const appleSignInEnabled =
      String.fromEnvironment('TWINNIN_APPLE_SIGNIN') == 'enabled';

  /// The DEV project. A beta or production build pointing here is a misconfiguration:
  /// it would put real people into a project of synthetic fixtures and test operators.
  static const devProjectRefs = ['xzscnstibtjcdgsygqlt'];

  factory AppConfig.fromEnvironment() => resolve(
    url: _url,
    key: _key,
    target: _target,
    release: kReleaseMode,
    reviewToken: reviewAccessToken,
  );

  /// CR-044 (approved direction; implemented M11-E, 2026-11-20): REFUSE, never fall
  /// back. CR-064 (2026-11-27): the offline fixture app is reachable from NO build — a
  /// build with no configuration refuses to start, debug included.
  /// A release build, or any build that names a target, with configuration missing,
  /// half-present, malformed, a secret key, the DEV project (for beta), a review
  /// session (outside DEV) or a production target throws a `StateError` naming the
  /// reason. Pure, so every combination is unit-tested.
  static AppConfig resolve({
    required String url,
    required String key,
    required String target,
    required bool release,
    String reviewToken = '',
  }) {
    if (!const {'', 'dev', 'beta', 'production'}.contains(target)) {
      throw StateError('Malformed TWINNIN_BUILD_TARGET "$target".');
    }
    if (target == 'production') {
      throw StateError(
        'Production builds are not authorized (CLAUDE.md rule 3; CR-049 not approved).',
      );
    }
    // CR-064 (product owner, 2026-11-27: "no demo, lets from now on test as real world scenario, like a production
    // app will do"): the offline fixture app is no longer reachable from ANY build, debug included. CR-044 already
    // refused it everywhere but a bare debug build; that last door is now closed too. Run the app against DEV with
    // `app/run_dev.ps1`. (Widget tests construct their fixture clients directly and never come through here.)
    if (url.isEmpty && key.isEmpty) {
      throw StateError(
        'Missing TWINNIN_API_URL and TWINNIN_PUBLISHABLE_KEY in a '
        '${release ? 'release' : (target.isEmpty ? 'debug' : target)} build. Refusing to start: '
        'there is no offline demo — the fixture app accepts the test code 000000 (CR-044, CR-064). '
        'Run the app with Implementation/app/run_dev.ps1.',
      );
    }
    if (url.isEmpty || key.isEmpty) {
      throw StateError(
        'Half a configuration: ${url.isEmpty ? 'TWINNIN_API_URL' : 'TWINNIN_PUBLISHABLE_KEY'} '
        'is missing. Refusing to start rather than guess.',
      );
    }
    if (release && target.isEmpty) {
      throw StateError(
        'A release build must declare TWINNIN_BUILD_TARGET; refusing to start '
        'without knowing which environment it is for.',
      );
    }
    final uri = Uri.tryParse(url);
    final host = uri?.host.toLowerCase() ?? '';
    final loopback =
        host == 'localhost' || host == '127.0.0.1' || host == '::1';
    if (uri == null ||
        host.isEmpty ||
        !(uri.scheme == 'https' ||
            (uri.scheme == 'http' &&
                loopback &&
                !release &&
                target != 'beta'))) {
      throw StateError(
        'Malformed TWINNIN_API_URL: an https URL with a host is required.',
      );
    }
    if (_isSecretKey(key)) {
      throw StateError(
        'Refusing to start: that is a secret or service-role key. The client may '
        'only ever hold the publishable key.',
      );
    }
    if (target == 'beta') {
      if (loopback || devProjectRefs.any(host.contains)) {
        throw StateError(
          'A beta build is pointing at the DEV project or a local server. Refusing: '
          'real people must never reach synthetic fixtures or test operators.',
        );
      }
      if (reviewToken.isNotEmpty) {
        throw StateError('A review session was compiled into a beta build.');
      }
      throw StateError(
        'Beta builds are not authorized yet: CR-049 is a draft and no beta '
        'environment exists (rule 3).',
      );
    }
    final config = AppConfig(
      environment: AppEnvironment.dev,
      apiBaseUrl: url,
      publishableKey: key,
    );
    config.assertNotProduction();
    return config;
  }

  /// A secret key by its prefix, or a JWT whose payload carries the service role.
  static bool _isSecretKey(String key) {
    if (key.startsWith('sb_secret_') || key.contains('service_role')) {
      return true;
    }
    final parts = key.split('.');
    if (parts.length != 3) return false;
    try {
      final payload = utf8.decode(
        base64Url.decode(base64Url.normalize(parts[1])),
      );
      return payload.contains('"service_role"');
    } catch (_) {
      return false;
    }
  }

  bool get isOffline => environment == AppEnvironment.offline;

  /// A REVIEW-BUILD session, compiled in at build time. Empty in every build
  /// that does not pass it.
  ///
  /// **Why this exists, and why it is not an auth bypass.** DEV accounts live on
  /// the reserved `.invalid` TLD (rule 59), which has no mailbox, so the auth
  /// service cannot deliver the one-time code the sign-in screen asks for — the
  /// `.invalid` address is the point, not an oversight. A device review would
  /// otherwise be impossible without creating a real mailbox for a dating app's
  /// test account.
  ///
  /// What it is: a **real access token the auth service issued**, obtained
  /// out-of-band by the review harness and handed to the build. The server still
  /// decides everything; nothing here asserts an identity, an eligibility or a
  /// session the server did not grant (rule 6).
  ///
  /// What keeps it out of a shipping build: it is a `String.fromEnvironment`, so
  /// a build that does not pass it has no value and no path; and
  /// [assertReviewSessionIsDevOnly] refuses to start if one is ever compiled
  /// into something that is not the dev environment.
  static const reviewAccessToken = String.fromEnvironment(
    'TWINNIN_REVIEW_ACCESS_TOKEN',
  );
  static const reviewUserId = String.fromEnvironment('TWINNIN_REVIEW_USER_ID');

  /// The review session's REFRESH GRANT and lifetime.
  ///
  /// A review build that cannot refresh cannot exercise the refresh path, and
  /// surviving token expiry is precisely what the device has to demonstrate.
  /// This is **not** a longer-lived token — the lifetime is the project's own
  /// `jwt_exp` — it is the same renewal a real sign-in receives.
  static const reviewRefreshToken = String.fromEnvironment(
    'TWINNIN_REVIEW_REFRESH_TOKEN',
  );
  static const reviewExpiresIn = int.fromEnvironment(
    'TWINNIN_REVIEW_EXPIRES_IN',
  );

  bool get hasReviewSession =>
      reviewAccessToken.isNotEmpty && reviewUserId.isNotEmpty;

  void assertReviewSessionIsDevOnly() {
    if (!hasReviewSession) return;
    if (environment != AppEnvironment.dev) {
      throw StateError(
        'A review session was compiled into a non-dev build. '
        'That is a build misconfiguration, and starting anyway would mean '
        'shipping a pre-authenticated client.',
      );
    }
    assertNotProduction();
  }

  Map<String, String> get headers => {
    'apikey': publishableKey,
    'x-region': region,
    'content-type': 'application/json',
  };

  /// Production provisioning is prohibited (rule 3), so a production-looking
  /// configuration is a misconfiguration and is treated as one.
  ///
  /// A warning would be the wrong shape here: the failure mode this guards
  /// against is a build quietly pointing at real users' data, and a log line
  /// that nobody reads does not prevent it.
  void assertNotProduction() {
    const forbidden = ['prod', 'production', 'live'];
    final host = Uri.tryParse(apiBaseUrl)?.host.toLowerCase() ?? '';
    for (final marker in forbidden) {
      if (host.contains(marker)) {
        throw StateError(
          'Refusing to start against "$host". Production provisioning is '
          'prohibited (CLAUDE.md rule 3); only the ca-central-1 DEV project '
          'holding synthetic fixtures is authorized to exist.',
        );
      }
    }
    // A service-role key in a shipped client would hand every reader full write
    // access to authoritative state, which is exactly what rule 42 forbids.
    if (publishableKey.startsWith('sb_secret_') ||
        publishableKey.contains('service_role')) {
      throw StateError(
        'Refusing to start: that is a service-role key. The client may only '
        'ever hold the publishable key.',
      );
    }
  }
}

/// Review-build flags. Each is a `fromEnvironment`, so a build that does not
/// pass one has no value and no code path — none of them can be turned on at
/// runtime, and none ships in a build that did not ask for it.
abstract final class ReviewFlags {
  /// Renders the game stage in greyscale with every text layer invisible, for
  /// M2 §2.6's silhouette test: with all text removed and in pure black and
  /// white, can the game be identified from its composition alone?
  ///
  /// It exists because that test is an M7 EXIT REQUIREMENT for all five
  /// renderers, and a test that depends on someone editing a screenshot
  /// afterwards is not a test anyone can re-run.
  static const silhouette = bool.fromEnvironment('TWINNIN_SILHOUETTE');
}
