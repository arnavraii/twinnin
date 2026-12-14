/// Twinnin — the Flutter client.
///
/// M6, authorized under the CR-028 governance exception. The milestone's own
/// surfaces (discovery and matching) are not here; this is the foundation plus
/// the identity/profile/eligibility entry path, taken to the first running
/// visual-fidelity checkpoint as directed.
library;

import 'domain/verification.dart';
import 'domain/entitlements.dart';
import 'domain/in_call.dart';
import 'dart:async';

import 'package:flutter/material.dart';

import 'app/connections_controller.dart';
import 'app/call_controller.dart';
import 'app/notifications_controller.dart';
import 'app/discovery_controller.dart';
import 'app/push_controller.dart';
import 'app/account_scope.dart';
import 'app/router.dart';
import 'app/session.dart';
import 'config/environment.dart';
import 'design/theme.dart';
import 'domain/client.dart';
import 'domain/discovery_fixtures.dart';
import 'domain/api_transport.dart';
import 'domain/game.dart';
import 'features/onboarding/launch_screen.dart';
import 'features/play/game_now.dart';
import 'features/play/play_controller.dart';
import 'domain/http_client.dart';
import 'features/onboarding/profile_controller.dart';
import 'domain/profile.dart';
import 'l10n/app_localizations.dart';
import 'observability/analytics.dart';

void main() {
  final AppConfig config;
  try {
    config = AppConfig.fromEnvironment();
    // Refuses to start rather than warning: a pre-authenticated client in the
    // wrong environment is not something a log line prevents.
    config.assertReviewSessionIsDevOnly();
  } on StateError catch (e) {
    // STILL a refusal — no app starts. But a refusal thrown before runApp left the launch screen frozen with no
    // explanation (seen on the emulator, 2026-11-27, after a plain `flutter run`). It now SAYS why, on screen.
    // Only a misconfigured build ever reaches this, never a person using a correctly built app, so the text is
    // the configuration error itself rather than localised product copy.
    runApp(_RefusedToStart(e.message));
    return;
  }
  runApp(TwinninRoot(config: config));
}

class _RefusedToStart extends StatelessWidget {
  const _RefusedToStart(this.reason);

  final String reason;

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.ltr,
    child: ColoredBox(
      color: const Color(0xFF090909),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Center(
            child: Text(
              'This build cannot start.\n\n$reason',
              style: const TextStyle(
                color: Color(0xFFFFFDF5),
                fontSize: 16,
                height: 1.4,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// Rebuilds the whole app from nothing after a sign-out. Every controller, cache and in-memory
/// value belongs to the signed-out account, so none is reused: a new key is a new app.
class TwinninRoot extends StatefulWidget {
  const TwinninRoot({required this.config, super.key});

  final AppConfig config;

  @override
  State<TwinninRoot> createState() => _TwinninRootState();
}

class _TwinninRootState extends State<TwinninRoot> {
  int _generation = 0;

  @override
  Widget build(BuildContext context) => TwinninApp(
    key: ValueKey(_generation),
    config: widget.config,
    onSignedOut: () => setState(() => _generation++),
  );
}

class TwinninApp extends StatefulWidget {
  const TwinninApp({required this.config, this.onSignedOut, super.key});

  final AppConfig config;

  /// Called once the session is gone, so the root can rebuild the app from nothing.
  final VoidCallback? onSignedOut;

  @override
  State<TwinninApp> createState() => _TwinninAppState();
}

class _TwinninAppState extends State<TwinninApp> {
  static const _analytics = ConsoleAnalytics();

  /// True while a stored session is being restored at launch: the [LaunchScreen] (logo + name) shows instead of the
  /// router, so nobody sees the welcome screen flash on the way to their own account. Never a fixed delay.
  bool _launching = true;

  /// The launch screen is SEEN (owner, 2026-12-04: "I can't see the launch screen"): it stays at least this long,
  /// and longer only while a stored session is still restoring (capped at 8 s).
  static const _launchMinimum = Duration(milliseconds: 1500);
  late final Future<void> _minimumShown = Future<void>.delayed(_launchMinimum);

  void _launched() {
    if (mounted && _launching) setState(() => _launching = false);
  }

  /// One transport for both controllers, or none at all.
  ///
  /// It has to be one: the session established by account verification is the
  /// session discovery then uses. Two transports would be two sessions, and the
  /// second would be silently unauthenticated — which would look like a
  /// server-side eligibility refusal and send someone hunting in the wrong layer.
  late final ApiClients? _api = widget.config.isOffline
      ? null
      : ApiClients.forConfig(widget.config);

  late final Session _session = Session(
    client: _api?.domain ?? domainClientFor(widget.config),
    analytics: _analytics,
  );

  late final DiscoveryController _discovery = DiscoveryController(
    client: _api?.discovery ?? FixtureDiscoveryClient(),
    analytics: _analytics,
    // TWINNIN UI redesign §3.1: the candidate's APPROVED photos, through the existing `media-list` endpoint.
    photos: switch (_api) {
      null => null,
      final api => (userId) => ProfileClient(
        api.transport,
      ).photos(userId: userId),
    },
  );

  /// M7. The game lifecycle runs against the hosted domain API, so there is no
  /// fixture game client: a fixture could show the renderer but could not show
  /// that the authoritative path works, and the latter is the checkpoint.
  late final PlayController _play = PlayController(
    client: switch (_api) {
      null => const UnavailableGameClient(),
      final api => HttpGameClient(api.transport),
    },
  );

  /// Null where there is no server to ask: a fixture build has no profile to
  /// build, and an empty flow would be worse than the tabs.
  late final ProfileController? _profile = switch (_api) {
    null => null,
    // CR-073: no on-device photo screening; moderation is the server's.
    final api => ProfileController(
      client: ProfileClient(api.transport),
      // Secret Spark (0127): the same picker.
      secretSpark: api.secretSpark,
    ),
  };

  /// M8-A. Connections and the two safety controls, for the same reason: a
  /// fixture build has no connections, and a block that went nowhere would be
  /// the worst kind of placeholder.
  /// M8-C. Null in a fixture build, for the same reason the others are.
  late final NotificationsController? _notifications = switch (_api) {
    null => null,
    final api => NotificationsController(
      client: api.notifications,
      analytics: _analytics,
      // The preference is the server's; the platform permission and the token
      // are this device's. One follows the other, in that order.
      onPushPreference: (enabled) async =>
          enabled ? await _push?.enable() : await _push?.disable(),
      // Launch: re-register only where the platform already said yes — never ask (M11-F).
      onPushRestore: () async => await _push?.enable(prompt: false),
    ),
  };

  /// M8-D. Null in a fixture build: there is nobody to call, and a ring
  /// invented locally would be a surface that cannot be wrong.
  ///
  /// The media factory comes from [ApiClients] rather than being constructed
  /// here, so the one file that imports the calling SDK is reached from one
  /// line — and so a test can substitute a fake without touching app wiring.
  late final CallController? _calls = switch (_api) {
    null => null,
    final api => CallController(
      client: api.calls,
      mediaFactory: api.callMediaFactory,
    ),
  };

  /// M8-C. Null in a fixture build: there is no server to register a device
  /// with, and a token registered nowhere is a credential with no owner.
  late final PushController? _push = switch (_api) {
    null => null,
    final api => PushController(
      client: api.notifications,
      factory: api.pushTokensFactory,
    ),
  };

  late final ConnectionsController? _connections = switch (_api) {
    null => null,
    final api => ConnectionsController(
      client: api.connections,
      analytics: _analytics,
    ),
  };

  /// FDD 5.5 Game Now. One client for the app's life, so the scope's identity is stable across rebuilds.
  // PL-22 reactions and in-call games (2026-11-26). Null with no server: no strip, no in-call game.
  late final ReactionsClient? _reactions = switch (_api) {
    null => null,
    final api => HttpReactionsClient(api.transport),
  };
  late final CallGameClient? _callGames = switch (_api) {
    null => null,
    final api => HttpCallGameClient(api.transport),
  };

  late final GameNowClient? _gameNow = _api == null
      ? null
      : HttpGameNowClient(_api.transport);

  static bool _reviewSessionAdopted = false;

  /// AC-07. The in-app language; null follows the device.
  final LocaleChoice _locale = LocaleChoice();

  /// Sign-out: this device's push token first (so nothing is delivered to a signed-out phone),
  /// then the session server-side, then everything local. The app is then rebuilt from nothing.
  Future<void> _signOut() async {
    final api = _api;
    if (api == null) return;
    _calls?.stopWatching();
    await _push?.revokeForSignOut();
    await api.account.signOut();
    await _locale.forget();
    widget.onSignedOut?.call();
  }

  /// Tells the server which language this device uses, when they differ (rule 10's prompt parity
  /// and notification copy read the server's copy).
  void _syncLocale() {
    final api = _api;
    if (api != null && api.transport.isAuthenticated) {
      unawaited(AccountScope.syncServerLocale(api.account, _locale));
    }
  }

  @override
  void initState() {
    super.initState();
    unawaited(_locale.restore());
    // Asked once, at launch. The contact screen draws its Google affordance
    // from the answer, so asking it there would mean drawing the screen before
    // knowing whether the control can exist.
    _session.checkProviderSignIn();
    // A review build starts signed in as the synthetic account the harness
    // created. The token is the auth service's own; the app still asks the
    // server for its eligibility, its matches and its session.
    final api = _api;
    // A review session is adopted ONCE per process. After a sign-out the app is rebuilt from nothing, and
    // re-adopting the compiled-in session would sign the reviewer straight back in: sign-out must mean signed out.
    if (widget.config.hasReviewSession &&
        api != null &&
        !_reviewSessionAdopted) {
      _reviewSessionAdopted = true;
      api.transport.adopt(
        AuthSession(
          accessToken: AppConfig.reviewAccessToken,
          userId: AppConfig.reviewUserId,
          // Refreshable where the harness supplied a grant, so a review build
          // exercises the same renewal a real session does.
          refreshToken: AppConfig.reviewRefreshToken.isEmpty
              ? null
              : AppConfig.reviewRefreshToken,
          expiresAt: AppConfig.reviewExpiresIn == 0
              ? null
              : DateTime.now().toUtc().add(
                  Duration(seconds: AppConfig.reviewExpiresIn),
                ),
        ),
      );
      unawaited(_minimumShown.whenComplete(_launched));
      _session.refresh();
      _play.refresh();
      _profile?.refresh();
      _syncLocale();
      unawaited(() async {
        await _notifications?.load();
        await _notifications?.reportTimezone();
      }());
    } else if (api != null) {
      // THE SESSION THIS DEVICE ALREADY HAD. Restored before anything that
      // depends on being signed in is drawn, so a returning user does not see
      // the welcome screen for a frame on the way to their own account.
      // The launch screen stays for its minimum and until the restore answers — at most 8 s, so a slow network never
      // traps anyone on it.
      unawaited(
        Future.wait([
          _resume(api)
              .timeout(const Duration(seconds: 8), onTimeout: () {})
              .catchError((Object _) {}),
          _minimumShown,
        ]).whenComplete(_launched),
      );
    } else {
      unawaited(_minimumShown.whenComplete(_launched));
    }

    // A long background spell is where a token dies. Coming back to the
    // foreground is therefore the other moment worth checking, not just
    // launch: `AppLifecycleListener` is Flutter's own hook for it and needs
    // no package.
    _lifecycle = AppLifecycleListener(
      onResume: () {
        final api = _api;
        if (api != null && api.transport.isAuthenticated) {
          unawaited(api.transport.refreshIfNeeded());
          // M8-C. COMING BACK IS WHEN TRAVEL AND A DST CHANGE BECOME TRUE —
          // a phone that crossed three zones did it while this app was in the
          // background. The controller reports only on a DIFFERENCE, so
          // somebody who never travels costs one read rather than a write per
          // resume (TDD B8).
          unawaited(_notifications?.reportTimezone() ?? Future<void>.value());
          // M8-D. The ring poll runs only while somebody can see it. Polling
          // for a call in the background would spend a battery on a surface
          // nobody is looking at, and it is one of the four CR-046
          // measurements — so it stops on pause and starts again here.
          _calls?.watchForCalls();
        }
      },
      onPause: () => _calls?.stopWatching(),
      onDetach: () => _calls?.stopWatching(),
    );
  }

  /// Brings back a stored session, then asks the server what it means.
  ///
  /// The server is still the authority on everything the session implies —
  /// eligibility, matches, an open game. Restoring only answers "as whom".
  Future<void> _resume(ApiClients api) async {
    if (!await api.transport.restore()) return;
    if (!mounted) return;
    await _session.refresh();
    await _play.refresh();
    await _profile?.refresh();
    _syncLocale();
    // The stored preferences first, so the report below can tell a change from
    // a first launch and skip the write when nothing moved.
    await _notifications?.load();
    await _notifications?.reportTimezone();
  }

  AppLifecycleListener? _lifecycle;

  @override
  void dispose() {
    _lifecycle?.dispose();
    // M8-D. Cancels both timers and tears the media session down. A call
    // controller that outlived the app would keep a microphone published.
    _calls?.dispose();
    _profile?.dispose();
    _session.dispose();
    _locale.dispose();
    _discovery.dispose();
    _api?.transport.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AccountScope(
    client: _api?.account,
    locale: _locale,
    signOut: _signOut,
    profile: _profile,
    gameNow: _gameNow,
    reactions: _reactions,
    callGames: _callGames,
    entitlements: switch (_api) {
      null => null,
      final api => HttpEntitlementsClient(api.transport),
    },
    verification: switch (_api) {
      null => null,
      final api => HttpVerificationClient(api.transport),
    },
    photosOf: switch (_api) {
      null => null,
      final api => (userId) => ProfileClient(
        api.transport,
      ).photos(userId: userId),
    },
    child: ValueListenableBuilder<Locale?>(
      valueListenable: _locale,
      builder: (context, chosen, _) => _app(chosen),
    ),
  );

  Widget _app(Locale? chosen) => MaterialApp(
    // AC-07: an explicit choice wins over the device; null follows the device.
    locale: chosen,
    // The internal working wordmark (CR-022). Not a branding decision.
    title: 'Twinnin',
    debugShowCheckedModeBanner: false,

    theme: TwinninTheme.of(Brightness.light),
    darkTheme: TwinninTheme.of(Brightness.dark),
    // CR-065 APP-WIDE (product owner, 2026-11-28): the black-and-metallic-gold identity on every screen, so the app is
    // DARK regardless of the system setting. It supersedes D-M2-38's daylight treatment for the app (the M2/M3
    // baselines are unedited). The builder below makes every mode-responsive widget see dark too.
    themeMode: ThemeMode.dark,
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(
        context,
      ).copyWith(platformBrightness: Brightness.dark),
      child: child!,
    ),

    localizationsDelegates: L10n.localizationsDelegates,
    supportedLocales: L10n.supportedLocales,
    // en-CA, en-US and fr-CA all ship (rule 9). French is MVP and not
    // deferrable, and the language is switchable without reinstall or logout
    // (FDD A2) — which is what `supportedLocales` plus a system resolution gives
    // us for free, and what AC-07 will drive explicitly.
    localeListResolutionCallback: _resolveLocale,

    home: _launching
        ? const LaunchScreen()
        : TwinninRouter(
            session: _session,
            discovery: _discovery,
            play: _play,
            profile: _profile,
            connections: _connections,
            notifications: _notifications,
            push: _push,
            calls: _calls,
            // M8-B. Which side of a thread a message sits on is answered from the
            // SERVER's counterparty_id on the conversation header, so no user id is
            // threaded through here (rule 6).
            chat: _api?.chat,
            dates: _api?.dates,
            dateSafety: _api?.dateSafety,
            safetyResources: _api?.safetyResources,
            support: _api?.support,
            restriction: _api?.restriction,
            regionUnavailable: _api?.transport.jurisdictionUnavailableRefusals,
          ),
  );

  /// Resolves to a supported locale, preferring an exact country match.
  ///
  /// Flutter's default would happily serve `en` to a Québécois device whose
  /// second preference is `fr`. The country matters here: en-CA and en-US differ
  /// in what we tell a user about where their data rests.
  static Locale? _resolveLocale(
    List<Locale>? preferred,
    Iterable<Locale> supported,
  ) {
    for (final locale in preferred ?? const <Locale>[]) {
      for (final candidate in supported) {
        if (candidate.languageCode == locale.languageCode &&
            candidate.countryCode == locale.countryCode) {
          return candidate;
        }
      }
    }
    for (final locale in preferred ?? const <Locale>[]) {
      for (final candidate in supported) {
        if (candidate.languageCode == locale.languageCode) return candidate;
      }
    }
    return const Locale('en', 'CA');
  }
}
