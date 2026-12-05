/// push_controller.dart — M8-C. Owns the device's relationship with push.
///
/// THREE JOBS, and deliberately not a fourth:
///
///   1. get this device a token and give it to OUR server, which decides
///      whether it may be registered at all;
///   2. keep that registration current when the token rotates;
///   3. turn a tapped notification into a request to open something, which the
///      server then re-authorizes.
///
/// IT NEVER DECIDES WHETHER TO NOTIFY. Quiet hours, blocks, preferences and
/// suppression all live server-side, re-checked at delivery (M8-C). A client
/// that filtered notifications would be a second rule engine disagreeing with
/// the first — and the one on the device is the one an attacker owns.
///
/// A NOTIFICATION IS NOT A CAPABILITY. `PushOpen` carries ids that grant
/// nothing; opening the target asks the server, which refuses if this account
/// may no longer see it. A push that arrived before a block, tapped after it,
/// opens a refusal.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';

import '../domain/notifications.dart';
import '../domain/push.dart';
import '../domain/result.dart';
import 'push_offer_memory.dart';

enum PushState {
  /// No transport: a fixture build, or a platform without one.
  unavailable,

  /// The person has not been asked, or asked and not answered.
  notAsked,

  /// Asked and refused. The product works; push does not.
  refused,

  /// Registered with our server.
  registered,

  /// We have permission and a token, and the server refused the registration.
  failed,
}

class PushController extends ChangeNotifier {
  PushController({
    required NotificationsClient client,
    PushTokensFactory? factory,
    PushOfferMemory? offerMemory,
  }) : _client = client,
       _factory = factory,
       _offerMemory = offerMemory ?? SharedPrefsPushOfferMemory();

  final NotificationsClient _client;
  final PushTokensFactory? _factory;
  final PushOfferMemory _offerMemory;

  /// M11-F. The post-match offer is due: the shell shows the explanation (Allow / Not now).
  bool _offerDue = false;
  bool get offerDue => _offerDue;

  PushTokens? _tokens;
  StreamSubscription<String>? _refreshes;
  StreamSubscription<PushOpen>? _opens;
  StreamSubscription<PushOpen>? _foreground;

  PushState _state = PushState.notAsked;
  PushState get state => _factory == null ? PushState.unavailable : _state;

  /// The last error code the SERVER returned, for a surface that wants to say
  /// something true about why push is not working.
  String? lastError;

  /// A tap waiting to be honoured. The shell consumes it.
  ///
  /// HELD RATHER THAN FIRED, because a notification tapped from a cold start
  /// arrives before the app has a navigator, an account or an opinion. Holding
  /// it means the tap survives the launch it caused.
  PushOpen? pendingOpen;

  /// Whether the device's current token is registered. Device proof reads this.
  @visibleForTesting
  String? registeredToken;

  /// Starts the transport and registers this device.
  ///
  /// [prompt] true ONLY for the person's own action (the Notifications toggle, or accepting the
  /// post-match offer). With [prompt] false — launch-time re-registration — the platform is never
  /// asked: a device that has not granted permission simply stays unregistered (M11-F: the launch
  /// used to raise Android's dialog in the middle of onboarding).
  Future<void> enable({bool prompt = true}) async {
    final factory = _factory;
    if (factory == null) return;

    final tokens = _tokens ??= await factory();

    final permission = prompt
        ? await tokens.requestPermission()
        : await tokens.currentPermission();
    if (!prompt && permission != PushPermission.granted) {
      _state = PushState.notAsked;
      notifyListeners();
      return;
    }
    if (permission == PushPermission.denied) {
      _state = PushState.refused;
      notifyListeners();
      return;
    }

    // SUBSCRIBED BEFORE THE FIRST READ. A token can arrive on the refresh
    // stream between asking and answering, and a listener attached afterwards
    // would miss exactly the one registration that matters.
    _refreshes ??= tokens.tokenRefreshes.listen(_register);
    _opens ??= tokens.opens.listen(_open);
    _foreground ??= tokens.foregroundMessages.listen(_arrived);

    final token = await tokens.token();
    if (token == null) {
      // Not an error to show. A device that cannot be reached by push is a
      // device that is not reached by push; everything else still works.
      _state = PushState.notAsked;
      notifyListeners();
      return;
    }
    await _register(token);
  }

  Future<void> _register(String token) async {
    final result = await _client.registerDevice(
      token: token,
      platform: 'android',
    );
    switch (result) {
      case Ok<void>():
        registeredToken = token;
        lastError = null;
        _state = PushState.registered;
        _trace('registered');
      case Failure<void>(:final failure):
        // THE SERVER REFUSED, and the client does not retry in a loop or
        // pretend it worked. An account that may not register a device — not
        // eligible, signed out — is a server decision this layer carries.
        lastError = failure.code;
        _state = PushState.failed;
    }
    notifyListeners();
  }

  /// A tap. Held for the shell to honour.
  void _open(PushOpen open) {
    _trace('opened ${open.notificationClass}');
    pendingOpen = open;
    notifyListeners();
  }

  /// Something arrived while the app was in the foreground.
  ///
  /// DELIBERATELY NOT POSTED as a second notification. The person is holding
  /// the phone with the app open; the surfaces they are looking at already
  /// refresh from the server. Posting here would mean a lock-screen-style
  /// banner for a message visible on screen.
  void _arrived(PushOpen open) {
    _trace('foreground ${open.notificationClass}');
    foregroundArrivals++;
    notifyListeners();
  }

  /// Counted so a device test can prove a foreground message was DELIVERED to
  /// the app even though nothing was posted — otherwise "no banner appeared"
  /// is indistinguishable from "nothing arrived".
  int foregroundArrivals = 0;

  /// A DEBUG-ONLY TRACE, so a device harness can observe what the app did.
  ///
  /// Three events that are otherwise invisible from outside: a registration, a
  /// foreground delivery that deliberately posts nothing, and a tap. A device
  /// test that could not see these would have to infer them from the absence of
  /// a banner, which is indistinguishable from nothing having arrived at all.
  ///
  /// IT CARRIES NO CONTENT AND NO TOKEN — an event name and, for a tap, the
  /// notification class. A device log is still a log (rule 50): the token is
  /// the one value here that would be worth stealing, and it is never printed.
  /// `kDebugMode` keeps the whole thing out of a release build.
  static void _trace(String event) {
    if (kDebugMode) debugPrint('twinnin.push $event');
  }

  /// M11-F. Called when a match moment closes — the first point at which notifications mean
  /// something to the person, and never during onboarding (there is no match there). Offered ONCE
  /// per install, only while the platform has not decided ([PushPermission.undetermined]) and only
  /// when the person has not switched push off in settings ([pushPreferred]).
  Future<void> noteMatch({required bool pushPreferred}) async {
    final factory = _factory;
    if (factory == null || !pushPreferred || _offerDue) return;
    if (await _offerMemory.wasOffered()) return;
    final tokens = _tokens ??= await factory();
    if (await tokens.currentPermission() != PushPermission.undetermined) return;
    _offerDue = true;
    notifyListeners();
  }

  /// "Turn on notifications": only now is the platform asked.
  Future<void> acceptOffer() async {
    _offerDue = false;
    await _offerMemory.markOffered();
    notifyListeners();
    await enable();
  }

  /// "Not now": nothing is asked, and the offer is not repeated. The setting stays in You.
  Future<void> declineOffer() async {
    _offerDue = false;
    await _offerMemory.markOffered();
    notifyListeners();
  }

  PushOpen? takePendingOpen() {
    final open = pendingOpen;
    pendingOpen = null;
    return open;
  }

  /// Sign-out, both halves: this device's token is revoked on the SERVER (only this device: the
  /// person's other phones stay signed in), then dropped at the provider. A failed revocation does
  /// not stop the sign-out; the provider token is discarded either way.
  Future<void> revokeForSignOut() async {
    final token = registeredToken;
    if (token != null) await _client.revokeDevice(token: token);
    await disable();
  }

  /// Sign-out. Drops the token at the provider; the server revocation is the
  /// caller's, and both halves are needed — a handed-on phone should neither
  /// be addressable nor registered.
  Future<void> disable() async {
    await _tokens?.discard();
    registeredToken = null;
    _state = PushState.notAsked;
    notifyListeners();
  }

  @override
  void dispose() {
    _refreshes?.cancel();
    _opens?.cancel();
    _foreground?.cancel();
    super.dispose();
  }
}
