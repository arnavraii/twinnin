/// The provider's half of the media boundary (M8-D).
///
/// **This is the ONLY file in the client that imports the calling SDK.** It
/// mirrors `supabase/functions/_shared/livekit.ts` on the server, for the same
/// reason: the provider receives decisions and never makes them, so the vendor
/// lives at one edge and everything above it speaks in microphones and cameras.
/// `tests/ci/calling_privacy.sh` holds the server half of that rule; the client
/// half is held by [CallMedia] having no provider type in its signature.
///
/// **What this file does not contain**, and the absence is the control:
///
/// * No API key and no signing secret. A join token arrives per call from
///   `calls-start`, `calls-accept` or `calls-token`, minted server-side after
///   eligibility passed, scoped to one room and one participant, expiring in
///   minutes. There is no credential in this bundle to leak.
/// * No egress, no recording, no transcription, no screen share. The token's
///   grant refuses all four, so this file could not start one if it asked —
///   which is why the control is in the grant rather than in this file's good
///   behaviour.
/// * No data channel. `canPublishData: false` server-side.
///
/// **E2EE is required, not preferred.** [connect] refuses to join without a key.
/// Connecting unencrypted because a key was missing would be the quiet failure
/// that matters: the call would work perfectly and the provider would be able to
/// read it.
library;

import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:livekit_client/livekit_client.dart' as lk;

import 'call_media.dart';

class LiveKitCallMedia implements CallMedia {
  lk.Room? _room;
  lk.EventsListener<lk.RoomEvent>? _listener;

  final _events = StreamController<CallMediaEvent>.broadcast();
  CallMediaState _state = CallMediaState.idle;
  bool _mic = true;
  bool _camera = false;
  bool _speaker = true;
  bool _speakerSupported = false;
  // Which way the camera points. Tracked here because the SDK exposes the
  // capture options as the base VideoCaptureOptions, which has no camera
  // position — reading it back would need a cast that could fail silently at
  // runtime, and a toggle that silently does nothing is worse than a field.
  bool _frontCamera = true;

  @override
  Stream<CallMediaEvent> get events => _events.stream;

  @override
  CallMediaState get state => _state;

  @override
  bool get micEnabled => _mic;

  @override
  bool get cameraEnabled => _camera;

  @override
  bool? get speakerOn => _speakerSupported ? _speaker : null;

  @override
  bool get remoteJoined => _remoteParticipant() != null;

  lk.RemoteParticipant? _remoteParticipant() {
    final participants = _room?.remoteParticipants.values;
    if (participants == null || participants.isEmpty) return null;
    return participants.first;
  }

  @override
  Future<void> connect({
    required String url,
    required String token,
    required String? e2eeKey,
    required bool video,
  }) async {
    // REFUSED, NOT DEGRADED. A missing key means the server did not supply one,
    // and joining anyway would produce a call that works and that the provider
    // can read — the failure nobody would notice.
    if (e2eeKey == null || e2eeKey.isEmpty) {
      throw StateError('refusing to join a call with no end-to-end key');
    }

    _state = CallMediaState.connecting;

    final room = lk.Room(
      roomOptions: lk.RoomOptions(
        // Both on: the SFU drops layers nobody is watching and picks a
        // resolution for the view that is actually on screen. On a two-person
        // call this is mostly about not publishing a 1080p layer to a phone.
        adaptiveStream: true,
        dynacast: true,
        encryption: await lk.E2EEOptions.sharedKey(e2eeKey),
      ),
    );
    _room = room;

    final listener = room.createListener();
    _listener = listener;

    listener
      ..on<lk.ParticipantConnectedEvent>((_) {
        // THEY ARE IN THE ROOM. Not "the call is live" — that is the server's
        // word, and the controller keeps polling for it.
        _events.add(CallMediaEvent.remoteJoined);
      })
      // AND THEIR TRACKS, WHICH ARRIVE LATER AND SEPARATELY.
      //
      // Found on a device, and it was the whole of a video call being invisible:
      // the SFU reported two published video tracks while the handset showed a
      // black screen. Listening only for ParticipantConnected means the UI
      // rebuilds when somebody JOINS — before any of their media exists — and
      // then never again, so `remoteVideo()` is asked exactly once, at the only
      // moment it is guaranteed to return null.
      //
      // Mute and unmute are here for the same reason: a counterparty turning
      // their camera off must take the picture down, and that is a track event
      // rather than a participant one.
      ..on<lk.TrackSubscribedEvent>((_) {
        _events.add(CallMediaEvent.remoteJoined);
      })
      ..on<lk.TrackUnsubscribedEvent>((_) {
        _events.add(CallMediaEvent.remoteJoined);
      })
      ..on<lk.TrackMutedEvent>((_) {
        _events.add(CallMediaEvent.remoteJoined);
      })
      ..on<lk.TrackUnmutedEvent>((_) {
        _events.add(CallMediaEvent.remoteJoined);
      })
      ..on<lk.ParticipantDisconnectedEvent>((_) {
        // AND THIS IS NOT THE END OF THE CALL. They may be reconnecting. The
        // controller narrates it and waits for the server.
        _events.add(CallMediaEvent.remoteLeft);
      })
      ..on<lk.RoomReconnectingEvent>((_) {
        _state = CallMediaState.reconnecting;
      })
      ..on<lk.RoomReconnectedEvent>((_) {
        _state = CallMediaState.connected;
        _events.add(CallMediaEvent.reconnected);
      })
      ..on<lk.RoomDisconnectedEvent>((_) {
        _state = CallMediaState.failed;
        _events.add(CallMediaEvent.disconnected);
      });

    await room.connect(url, token);

    final me = room.localParticipant;
    await me?.setMicrophoneEnabled(true);
    _mic = true;
    if (video) {
      await me?.setCameraEnabled(true);
      _camera = true;
    }

    // Loudspeaker by default on a video call, earpiece on a voice call — which
    // is what a phone does and what a hand near a face expects. Asked rather
    // than assumed: where the platform does not expose the choice the control is
    // omitted from the surface entirely rather than shown doing nothing (AP-13).
    _speakerSupported = lk.AudioManager.instance.canSwitchSpeakerphone;
    if (_speakerSupported) {
      _speaker = video;
      await lk.AudioManager.instance.setSpeakerOutputPreferred(_speaker);
    }

    _state = CallMediaState.connected;
  }

  @override
  Future<void> setMicEnabled(bool enabled) async {
    await _room?.localParticipant?.setMicrophoneEnabled(enabled);
    _mic = enabled;
  }

  @override
  Future<void> setCameraEnabled(bool enabled) async {
    await _room?.localParticipant?.setCameraEnabled(enabled);
    _camera = enabled;
  }

  @override
  Future<void> switchCamera() async {
    final track = _localVideoTrack();
    if (track == null) return;
    _frontCamera = !_frontCamera;
    await track.setCameraPosition(
      _frontCamera ? lk.CameraPosition.front : lk.CameraPosition.back,
    );
  }

  @override
  Future<void> setSpeakerOn(bool on) async {
    if (!_speakerSupported) return;
    await lk.AudioManager.instance.setSpeakerOutputPreferred(on);
    _speaker = on;
  }

  lk.LocalVideoTrack? _localVideoTrack() {
    for (final pub
        in _room?.localParticipant?.videoTrackPublications ??
            const <lk.LocalTrackPublication<lk.LocalVideoTrack>>[]) {
      final t = pub.track;
      if (t is lk.LocalVideoTrack) return t;
    }
    return null;
  }

  @override
  Widget? localVideo() {
    final track = _localVideoTrack();
    if (track == null || !_camera) return null;
    return lk.VideoTrackRenderer(
      track,
      // COVER, and mirrored, because a self-view is a mirror — a front camera
      // shown un-mirrored makes people reach the wrong way.
      fit: lk.VideoViewFit.cover,
      mirrorMode: lk.VideoViewMirrorMode.auto,
    );
  }

  @override
  Widget? remoteVideo() {
    for (final pub
        in _remoteParticipant()?.videoTrackPublications ??
            const <lk.RemoteTrackPublication<lk.RemoteVideoTrack>>[]) {
      final t = pub.track;
      if (t is lk.RemoteVideoTrack && !pub.muted) {
        return lk.VideoTrackRenderer(t, fit: lk.VideoViewFit.cover);
      }
    }
    return null;
  }

  @override
  Future<void> disconnect() async {
    // IDEMPOTENT. The controller calls this on every teardown path — the user
    // hung up, the server said the call is over, the screen was disposed — and
    // more than one of those can happen at once.
    final room = _room;
    _room = null;
    await _listener?.dispose();
    _listener = null;
    _state = CallMediaState.idle;
    if (room != null) {
      await room.disconnect();
      await room.dispose();
    }
  }

  @override
  Future<void> dispose() async {
    await disconnect();
    await _events.close();
  }
}
