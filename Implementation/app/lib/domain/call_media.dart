/// The media boundary (M8-D) — provider-independent, on purpose.
///
/// Two reasons this interface exists rather than the controller talking to the
/// SDK directly, and the second is the one that earns it:
///
/// **1. The provider stays in one file.** The backend holds the vendor's name in
/// exactly one place (`_shared/livekit.ts`) and a CI gate keeps it there. The
/// client mirrors that: `livekit_media.dart` is the only file that imports the
/// SDK, and everything above it — the controller, every screen, every test —
/// speaks in terms of microphones and cameras.
///
/// **2. A controller that could only be tested against a real SFU would not be
/// tested.** Media cannot run in a widget test: there is no camera, no
/// microphone and no network. With this seam the whole call lifecycle — place,
/// ring, accept, mute, reconnect, counterparty leaves, server says the call is
/// over — is exercised against a fake, and the parts that genuinely need a real
/// room are proven on a device instead. Without it, the interesting half would
/// be proven by neither.
///
/// **What this layer is NOT allowed to be.** It reports what the media session
/// is doing; it never decides whether a call is permitted or whether it is
/// connected in the product's sense. Those come from the server
/// ([CallStatus]). A `remoteJoined` here means "their tracks arrived", not "the
/// call is live" — the difference is the whole of rule 6 applied to calling.
library;

import 'package:flutter/widgets.dart';

/// What the media session is doing. Transport state, never product state.
enum CallMediaState {
  idle,

  /// Negotiating. The product state is still whatever the server says it is.
  connecting,

  /// Our own tracks are published and we are in the room — which does NOT mean
  /// the other person is.
  connected,

  /// The SDK lost the network and is retrying. Deliberately distinct from
  /// [failed]: a reconnect is a thing to narrate calmly, not an error.
  reconnecting,

  /// Gone, and not coming back without a new grant.
  failed,
}

/// Something the media session did on its own.
enum CallMediaEvent {
  /// The counterparty's tracks arrived.
  remoteJoined,

  /// The counterparty left the room. **This is not the end of the call**: they
  /// may be reconnecting, and the server is the authority on whether the call
  /// is over. The controller narrates it and keeps polling.
  remoteLeft,

  /// Reconnected by itself.
  reconnected,

  /// The session is down. The controller asks for a fresh grant and retries
  /// once — which re-runs eligibility server-side.
  disconnected,
}

/// A live media session.
abstract interface class CallMedia {
  Stream<CallMediaEvent> get events;

  CallMediaState get state;

  /// Whether the counterparty's tracks have arrived. Transport, not product.
  bool get remoteJoined;

  bool get micEnabled;
  bool get cameraEnabled;

  /// Whether audio is routed to the loudspeaker. Null where the platform does
  /// not expose the choice — and the surface then omits the control rather than
  /// showing one that does nothing (AP-13).
  bool? get speakerOn;

  /// Joins a room with a grant minted for this call and this participant.
  ///
  /// [e2eeKey] null means the server supplied no key. The implementation must
  /// treat that as a call it cannot protect rather than silently connecting
  /// unencrypted.
  Future<void> connect({
    required String url,
    required String token,
    required String? e2eeKey,
    required bool video,
  });

  Future<void> setMicEnabled(bool enabled);
  Future<void> setCameraEnabled(bool enabled);
  Future<void> switchCamera();
  Future<void> setSpeakerOn(bool on);

  /// The rendered video surfaces, or null where there is nothing to show — a
  /// voice call, a camera that is off, a counterparty who has not joined.
  ///
  /// **These are here so that no screen has to import the SDK.** A video
  /// renderer is a provider widget; returning it through the boundary keeps the
  /// vendor in one client file, exactly as `_shared/livekit.ts` does on the
  /// server. A test's fake returns null and the call screen renders its
  /// voice-call composition, which is a real layout rather than a stub.
  Widget? localVideo();
  Widget? remoteVideo();

  /// Leaves the room. Idempotent: the controller calls it on every teardown
  /// path, including ones that overlap.
  Future<void> disconnect();

  Future<void> dispose();
}

/// Builds a media session. Injected, so a test supplies a fake and the app
/// supplies the real one — and so this file never imports an SDK.
typedef CallMediaFactory = CallMedia Function();
