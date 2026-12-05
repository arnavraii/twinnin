/// Calling (M8-D).
///
/// **The one rule this controller exists to enforce: the server owns the call,
/// not the media session.** A live SFU connection is the most tempting thing in
/// this codebase to treat as the truth — it is right here, it is immediate, and
/// it is wrong in the case that matters. The provider has no idea what a TWINNIN
/// block is, so a media session can be perfectly healthy for a pair who are no
/// longer allowed to talk. So:
///
/// * `connected` comes from [CallStatus], never from a track arriving.
/// * `ended` comes from [CallStatus], and when it arrives the media session is
///   torn down whatever it thinks it is doing.
/// * A counterparty leaving the room is NARRATED, not acted on — they may be
///   reconnecting, and only the server decides the call is over.
/// * A reconnect asks for a NEW grant rather than reusing the old token, which
///   re-runs eligibility server-side. A block placed mid-call therefore stops
///   the reconnect as well as ending the call.
///
/// **Polling, and why.** There is no push: C17 entry X5 (FCM) is open, so nothing
/// reaches a lock screen. A ring has to be asked for — every 3 seconds while the
/// app is foregrounded — and an active call's state every 2. This is the same
/// delivery limitation as CR-046 for chat and is carried to the same M11
/// decision; a 45-second ring is in fact the strongest argument in that CR,
/// because it is where the interval is most visible to the person waiting.
///
/// **Nothing here logs a token, a room, a key or why a call ended.**
library;

import 'dart:async';

import 'package:flutter/foundation.dart';

import '../domain/call_media.dart';
import '../domain/calls.dart';
import '../domain/result.dart';

/// How the surface should present itself. One enum rather than a handful of
/// booleans, because "ringing and also ended" is a state a pile of booleans can
/// represent and a call cannot be in.
enum CallPhase {
  /// No call. The incoming poll is running.
  idle,

  /// We placed it and it is ringing at the other end.
  outgoing,

  /// It is ringing here.
  incoming,

  /// Joining the room, either as the caller or just after accepting.
  joining,

  /// The server says connected.
  connected,

  /// Over. [CallController.endReason] says how, and the surface shows one line
  /// before returning.
  ended,

  /// It could not be placed or could not be joined. Distinct from [ended]: there
  /// was never a call, so there is nothing to report the end of.
  failed,
}

/// Why a call could not happen. Three cases, deliberately separated.
enum CallFailure {
  /// The server refused. ONE word, and the controller never widens it: the
  /// refusal already collapses a blocked pair with an ineligible counterparty,
  /// and a client that distinguished them would be telling the caller they had
  /// been blocked.
  unavailable,

  /// No provider is configured. This is the honest state during M8-D
  /// development: the product is working and no credential is provisioned.
  /// Separated from [unavailable] because conflating a missing configuration
  /// with a refused authorization is the one confusion that would hide a real
  /// defect.
  notConfigured,

  /// Network, or the media session would not come up.
  unreachable,
}

class CallController extends ChangeNotifier {
  CallController({
    required CallsClient client,
    required CallMediaFactory mediaFactory,
  }) : _client = client,
       _mediaFactory = mediaFactory;

  final CallsClient _client;
  final CallMediaFactory _mediaFactory;

  // ---------------------------------------------------------------- state
  CallPhase _phase = CallPhase.idle;
  CallPhase get phase => _phase;

  IncomingCall? _incoming;

  /// The call ringing here, if any. Null during an active call: a second
  /// incoming call while on one is not an MVP behaviour, and ringing twice would
  /// be worse than not ringing.
  IncomingCall? get incoming => _phase == CallPhase.incoming ? _incoming : null;

  String? _callId;
  String? get callId => _callId;

  CallMedium _medium = CallMedium.voice;
  CallMedium get medium => _medium;

  bool _isInitiator = false;
  bool get isInitiator => _isInitiator;

  String? _displayName;

  /// Who is on the other end. From the server on both paths — never assembled
  /// from a connection the client happened to be looking at.
  String? get displayName => _displayName;

  CallEndReason _endReason = CallEndReason.unknown;
  CallEndReason get endReason => _endReason;

  CallFailure? _failure;
  CallFailure? get failure => _failure;

  CallMedia? _media;

  /// The media session, for the surface's video views and control states. Null
  /// outside a call.
  CallMedia? get media => _media;

  /// The counterparty's tracks have arrived. Transport, not product state: the
  /// surface uses it to stop saying "connecting", never to decide the call is
  /// live.
  bool get remoteJoined => _media?.remoteJoined ?? false;

  /// The media layer is retrying. Narrated calmly — it is not an error.
  bool get reconnecting => _media?.state == CallMediaState.reconnecting;

  /// They left the room and have not come back. The call is NOT over until the
  /// server says so, and this is the line that explains the silence meanwhile.
  bool _counterpartyAway = false;
  bool get counterpartyAway => _counterpartyAway;

  bool _busy = false;
  bool get busy => _busy;

  Timer? _incomingTimer;
  Timer? _statusTimer;
  StreamSubscription<CallMediaEvent>? _mediaEvents;
  bool _reconnectAttempted = false;
  bool _disposed = false;

  bool get inCall =>
      _phase == CallPhase.joining ||
      _phase == CallPhase.connected ||
      _phase == CallPhase.outgoing;

  // ---------------------------------------------------------------- the ring poll
  /// Starts watching for an incoming call. Idempotent.
  void watchForCalls() {
    if (_disposed || _incomingTimer != null) return;
    _incomingTimer = Timer.periodic(
      const Duration(seconds: 3),
      (_) => _pollIncoming(),
    );
    _pollIncoming();
  }

  /// Stops watching. Called when the app is backgrounded — polling a ring the
  /// person cannot see would spend their battery to no purpose, and this is one
  /// of the four CR-046 measurements.
  void stopWatching() {
    _incomingTimer?.cancel();
    _incomingTimer = null;
  }

  Future<void> _pollIncoming() async {
    // NOT WHILE IN A CALL. We already know about this call, and a ring arriving
    // over a live one would be a second concurrent call the product does not
    // have.
    if (_disposed || _phase != CallPhase.idle) return;

    final result = await _client.incoming();
    if (_disposed || _phase != CallPhase.idle) return;

    switch (result) {
      case Ok<IncomingCall?>(:final value):
        if (value == null) {
          // The ring stopped — they gave up, it timed out, or the pair stopped
          // being callable. Nothing to show and nothing to explain: the caller
          // hanging up is not an event this person needs a sentence about.
          if (_incoming != null) {
            _incoming = null;
            _notify();
          }
          return;
        }
        if (_incoming?.callId == value.callId) return;
        _incoming = value;
        _medium = value.medium;
        _displayName = value.displayName;
        _isInitiator = false;
        _callId = value.callId;
        _phase = CallPhase.incoming;
        _notify();
      case Failure<IncomingCall?>():
        // A FAILED POLL IS NOT "nobody is calling". It is silence, and the next
        // tick asks again. Clearing a ring on a dropped request would make a
        // flaky network look like a caller who hung up.
        return;
    }
  }

  // ---------------------------------------------------------------- placing
  Future<void> place({
    required String connectionId,
    required CallMedium medium,
    String? displayName,
  }) async {
    if (_busy || inCall) return;
    _busy = true;
    _failure = null;
    _endReason = CallEndReason.unknown;
    _medium = medium;
    _displayName = displayName;
    _phase = CallPhase.joining;
    _notify();

    final result = await _client.start(
      connectionId: connectionId,
      medium: medium,
    );

    switch (result) {
      case Ok<CallHandle>(:final value):
        _callId = value.callId;
        _medium = value.medium;
        // THE SERVER DECIDES WHO INITIATED. A glare collision — both tapping at
        // the same instant — returns the call already in flight, and the person
        // who tapped second is shown the incoming screen. Taking `isInitiator`
        // from the server rather than from "I pressed the button" is what makes
        // that work.
        _isInitiator = value.isInitiator;
        if (!value.isInitiator && value.state == CallState.ringing) {
          _phase = CallPhase.incoming;
          _incoming = IncomingCall(
            callId: value.callId,
            connectionId: connectionId,
            conversationId: '',
            medium: value.medium,
            counterpartyId: value.counterpartyId ?? '',
            displayName: _displayName ?? '',
          );
          _busy = false;
          _notify();
          return;
        }
        await _join(value.join);
        if (_phase != CallPhase.failed) {
          _phase = value.state == CallState.connected
              ? CallPhase.connected
              : CallPhase.outgoing;
          _watchStatus();
        }
      case Failure<CallHandle>(:final failure):
        _phase = CallPhase.failed;
        _failure = _classify(failure);
    }
    _busy = false;
    _notify();
  }

  // ---------------------------------------------------------------- answering
  Future<void> accept() async {
    final id = _callId;
    if (_busy || id == null || _phase != CallPhase.incoming) return;
    _busy = true;
    _phase = CallPhase.joining;
    _notify();

    final result = await _client.accept(callId: id);
    switch (result) {
      case Ok<CallHandle>(:final value):
        _medium = value.medium;
        _incoming = null;
        await _join(value.join);
        if (_phase != CallPhase.failed) {
          _phase = CallPhase.connected;
          _watchStatus();
        }
      case Failure<CallHandle>(:final failure):
        // `call_over` lands here, and it is the honest outcome: the pair stopped
        // being callable between the ring and the answer, or the caller gave up.
        // One line, no reason — the server has already collapsed a block with an
        // ineligible counterparty and the client must not re-split it.
        _incoming = null;
        _phase = CallPhase.ended;
        _endReason = CallEndReason.unavailable;
        _failure = _classify(failure);
        if (_failure == CallFailure.notConfigured) {
          _phase = CallPhase.failed;
        }
    }
    _busy = false;
    _notify();
  }

  /// Decline. The server derives the outcome from the state and the actor, so
  /// `decline: true` is a statement of intent and not the recorded reason.
  Future<void> decline() => _hangUp(decline: true);

  Future<void> hangUp() => _hangUp(decline: false);

  Future<void> _hangUp({required bool decline}) async {
    final id = _callId;
    if (id == null) {
      _reset();
      return;
    }
    _busy = true;
    _notify();

    // THE MEDIA GOES DOWN FIRST, and that order is deliberate: the person has
    // decided to stop, and their microphone should stop being published whether
    // or not the request to the server succeeds.
    await _teardownMedia();
    final result = await _client.end(callId: id, decline: decline);

    _phase = CallPhase.ended;
    switch (result) {
      case Ok<CallStatus>(:final value):
        _endReason = value.endReason;
        // AND THE NAME, which the first version dropped. Somebody who hangs up
        // before the status poll has ever run had no name on the ending screen
        // — the surface said "Call ended." over nothing, which reads as a bug
        // rather than as a call. Caught in the golden.
        _displayName = value.displayName ?? _displayName;
      case Failure<CallStatus>():
        // The request failed, but the call is over for this person either way —
        // their media is down. The server's own expiry will record it.
        _endReason = CallEndReason.unknown;
    }
    _busy = false;
    _stopStatus();
    _notify();
  }

  /// The ended line has been read. Returns to idle and resumes watching.
  void dismiss() {
    _reset();
  }

  // ---------------------------------------------------------------- media controls
  Future<void> toggleMic() async {
    final m = _media;
    if (m == null) return;
    await m.setMicEnabled(!m.micEnabled);
    _notify();
  }

  Future<void> toggleCamera() async {
    final m = _media;
    if (m == null) return;
    await m.setCameraEnabled(!m.cameraEnabled);
    // A voice call whose camera was turned on IS a video call from here on, and
    // the surface should say so rather than keeping a voice composition with a
    // picture in it.
    if (m.cameraEnabled) _medium = CallMedium.video;
    _notify();
  }

  Future<void> switchCamera() async {
    await _media?.switchCamera();
    _notify();
  }

  Future<void> toggleSpeaker() async {
    final m = _media;
    final on = m?.speakerOn;
    if (m == null || on == null) return;
    await m.setSpeakerOn(!on);
    _notify();
  }

  // ---------------------------------------------------------------- internals
  Future<void> _join(JoinGrant grant) async {
    final m = _mediaFactory();
    _media = m;
    _counterpartyAway = false;
    _reconnectAttempted = false;

    _mediaEvents = m.events.listen(_onMediaEvent);

    try {
      await m.connect(
        url: grant.url,
        token: grant.token,
        e2eeKey: grant.e2eeKey,
        video: _medium == CallMedium.video,
      );
    } catch (_) {
      // NO DETAIL IS KEPT. A media error can carry a signalling URL or a token
      // fragment, and this object is read by the surface. The state is what the
      // surface needs; the diagnosis is server-side, by correlation id.
      await _teardownMedia();
      _phase = CallPhase.failed;
      _failure = CallFailure.unreachable;
      _notify();
    }
  }

  void _onMediaEvent(CallMediaEvent event) {
    if (_disposed) return;
    switch (event) {
      case CallMediaEvent.remoteJoined:
        _counterpartyAway = false;
      case CallMediaEvent.remoteLeft:
        // NOT THE END OF THE CALL. They may be reconnecting; the server decides.
        _counterpartyAway = true;
      case CallMediaEvent.reconnected:
        _reconnectAttempted = false;
      case CallMediaEvent.disconnected:
        _recover();
    }
    _notify();
  }

  /// The media session dropped. Ask for a FRESH grant and rejoin, once.
  ///
  /// Once, not repeatedly: a reconnect loop against a call the server has ended
  /// would hammer the endpoint and keep a dead call on screen. If the second
  /// attempt fails, the status poll is what reports the outcome.
  Future<void> _recover() async {
    final id = _callId;
    if (id == null || _reconnectAttempted || _phase == CallPhase.ended) return;
    _reconnectAttempted = true;

    final result = await _client.token(callId: id);
    if (_disposed || _phase == CallPhase.ended) return;

    switch (result) {
      case Ok<JoinGrant>(:final value):
        await _teardownMedia();
        await _join(value);
      case Failure<JoinGrant>():
        // The grant was refused — which is what a block mid-call looks like
        // from here. The status poll carries the authoritative outcome; this
        // just stops trying.
        await _teardownMedia();
        _notify();
    }
  }

  void _watchStatus() {
    _stopStatus();
    _statusTimer = Timer.periodic(
      const Duration(seconds: 2),
      (_) => _pollStatus(),
    );
  }

  Future<void> _pollStatus() async {
    final id = _callId;
    if (_disposed || id == null) return;
    final result = await _client.status(callId: id);
    if (_disposed || _callId != id) return;

    switch (result) {
      case Ok<CallStatus>(:final value):
        _displayName = value.displayName ?? _displayName;
        if (value.isOver) {
          // THE AUTHORITATIVE END, and the only one that matters. A block takes
          // a call down through this path: the domain layer ends it inside the
          // block's transaction and both clients find out here, within one
          // interval, whatever their media sessions think.
          await _teardownMedia();
          _phase = CallPhase.ended;
          _endReason = value.endReason;
          _stopStatus();
          _notify();
          return;
        }
        if (value.state == CallState.connected &&
            _phase == CallPhase.outgoing) {
          _phase = CallPhase.connected;
          _notify();
        }
      case Failure<CallStatus>():
        // A dropped poll is not an ended call. Keep the call up and ask again.
        return;
    }
  }

  void _stopStatus() {
    _statusTimer?.cancel();
    _statusTimer = null;
  }

  Future<void> _teardownMedia() async {
    final m = _media;
    _media = null;
    await _mediaEvents?.cancel();
    _mediaEvents = null;
    await m?.dispose();
  }

  void _reset() {
    _phase = CallPhase.idle;
    _callId = null;
    _incoming = null;
    _failure = null;
    _endReason = CallEndReason.unknown;
    _counterpartyAway = false;
    _isInitiator = false;
    _stopStatus();
    _notify();
  }

  /// Maps the server's opaque code to one of three outcomes.
  ///
  /// On the CODE, not on prose: DomainFailure carries an opaque code precisely
  /// so that nothing in the UI depends on server text, which is unlocalised and
  /// which disclosure parity requires stay uninformative.
  ///
  /// Everything that means "no" collapses to [CallFailure.unavailable] — a
  /// refusal, a call that is already over, a call that cannot be joined and a
  /// call that does not exist all read the same, because distinguishing them is
  /// how a caller would learn they had been blocked.
  static CallFailure _classify(DomainFailure failure) => switch (failure.code) {
    'calling_not_configured' => CallFailure.notConfigured,
    'call_unavailable' ||
    'not_found' ||
    'call_over' ||
    'call_not_joinable' ||
    'not_the_recipient' => CallFailure.unavailable,
    _ => switch (failure.kind) {
      FailureKind.rejected => CallFailure.unavailable,
      _ => CallFailure.unreachable,
    },
  };

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    stopWatching();
    _stopStatus();
    _mediaEvents?.cancel();
    _media?.dispose();
    super.dispose();
  }
}
