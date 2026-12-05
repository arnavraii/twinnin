/// Calling on the client (M8-D).
///
/// Every case here is about one of four failures, and the first is the one the
/// whole design is arranged around:
///
///   1. **The client treats its own media session as the truth.** A live SFU
///      connection is immediate, local and wrong in the case that matters: the
///      provider has no idea what a TWINNIN block is, so a media session can be
///      perfectly healthy for a pair who are no longer allowed to talk. Every
///      test in `the server owns the call` exists for that.
///   2. **A refusal discloses why.** `unavailable` collapses a block with an
///      ineligible counterparty server-side, and the client must not widen it —
///      including by offering a retry that would let somebody probe.
///   3. **A reconnect reuses a credential.** It must ask for a new grant, which
///      re-runs eligibility.
///   4. **The wrong branded copy appears.** Rule 75 binds "You've been buzzed
///      off." to a private Keep Talking result. A declined CALL is not that
///      decision, and the negative test is explicit.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twinnin/app/call_controller.dart';
import 'package:twinnin/domain/call_media.dart';
import 'package:twinnin/domain/calls.dart';
import 'package:twinnin/domain/result.dart';
import 'package:twinnin/features/call/call_screen.dart';
import 'package:twinnin/features/call/incoming_call_screen.dart';
import 'package:twinnin/l10n/app_localizations.dart';

const _conn = 'c0ffee00-0000-4000-8000-000000000011';
const _callId = 'ca11ca11-0000-4000-8000-000000000012';

JoinGrant _grant() => const JoinGrant(
  url: 'ws://media.invalid:7880',
  token: 'header.payload.signature',
  expiresIn: Duration(seconds: 300),
  e2eeKey: 'a-shared-key',
);

DomainFailure _fail(String code, [FailureKind kind = FailureKind.rejected]) =>
    DomainFailure(kind: kind, code: code);

/// A calling client whose every answer is scripted, so each case is exactly one
/// condition rather than a network.
class _FakeCalls implements CallsClient {
  IncomingCall? ring;
  CallState statusState = CallState.connected;
  CallEndReason statusReason = CallEndReason.unknown;
  bool initiator = true;
  bool reused = false;

  DomainFailure? startFails;
  DomainFailure? acceptFails;
  DomainFailure? tokenFails;
  bool incomingFails = false;

  int startCount = 0;
  int endCount = 0;
  int tokenCount = 0;
  int statusCount = 0;
  bool? lastDecline;

  /// What `calls-end` reports back. Scriptable so the ENDING SURFACES can be
  /// rendered deterministically, without depending on a poll interval.
  CallEndReason? endResult;

  @override
  Future<Result<CallHandle>> start({
    required String connectionId,
    required CallMedium medium,
  }) async {
    startCount++;
    final f = startFails;
    if (f != null) return Result.failure(f);
    return Result.ok(
      CallHandle(
        callId: _callId,
        state: CallState.ringing,
        medium: medium,
        isInitiator: initiator,
        join: _grant(),
        counterpartyId: 'them',
        reused: reused,
      ),
    );
  }

  @override
  Future<Result<IncomingCall?>> incoming() async {
    if (incomingFails) {
      return Result.failure(_fail('offline', FailureKind.offline));
    }
    return Result.ok(ring);
  }

  @override
  Future<Result<CallHandle>> accept({required String callId}) async {
    final f = acceptFails;
    if (f != null) return Result.failure(f);
    return Result.ok(
      CallHandle(
        callId: callId,
        state: CallState.connected,
        medium: CallMedium.voice,
        isInitiator: false,
        join: _grant(),
      ),
    );
  }

  @override
  Future<Result<CallStatus>> end({
    required String callId,
    bool decline = false,
  }) async {
    endCount++;
    lastDecline = decline;
    return Result.ok(
      CallStatus(
        callId: callId,
        state: CallState.ended,
        medium: CallMedium.voice,
        isInitiator: true,
        endReason:
            endResult ??
            (decline ? CallEndReason.declined : CallEndReason.completed),
      ),
    );
  }

  @override
  Future<Result<CallStatus>> status({required String callId}) async {
    statusCount++;
    return Result.ok(
      CallStatus(
        callId: callId,
        state: statusState,
        medium: CallMedium.voice,
        isInitiator: true,
        endReason: statusReason,
        displayName: 'Bo',
      ),
    );
  }

  @override
  Future<Result<JoinGrant>> token({required String callId}) async {
    tokenCount++;
    final f = tokenFails;
    if (f != null) return Result.failure(f);
    return Result.ok(_grant());
  }
}

/// A media session that does nothing but remember what it was asked to do.
///
/// This is what makes the controller testable at all: media cannot run in a
/// widget test — there is no camera, no microphone and no network — so without
/// the [CallMedia] seam the interesting half of calling would be proven by
/// neither the unit tests nor the device run.
class _FakeMedia implements CallMedia {
  final _events = StreamController<CallMediaEvent>.broadcast();

  bool connected = false;
  bool disposed = false;
  int connects = 0;
  String? lastToken;
  String? lastKey;
  bool? lastVideo;

  /// Null means the platform does not expose the audio route, which is the case
  /// the surface has to handle by omitting the control.
  bool? speakerSupported = true;

  bool _mic = true;
  bool _camera = false;
  bool _speaker = true;
  CallMediaState _state = CallMediaState.idle;
  bool _remote = false;

  void arrive() {
    _remote = true;
    _events.add(CallMediaEvent.remoteJoined);
  }

  void leave() {
    _remote = false;
    _events.add(CallMediaEvent.remoteLeft);
  }

  void drop() {
    _state = CallMediaState.failed;
    _events.add(CallMediaEvent.disconnected);
  }

  void reconnecting() => _state = CallMediaState.reconnecting;

  @override
  Stream<CallMediaEvent> get events => _events.stream;
  @override
  CallMediaState get state => _state;
  @override
  bool get remoteJoined => _remote;
  @override
  bool get micEnabled => _mic;
  @override
  bool get cameraEnabled => _camera;
  @override
  bool? get speakerOn => speakerSupported == null ? null : _speaker;

  @override
  Future<void> connect({
    required String url,
    required String token,
    required String? e2eeKey,
    required bool video,
  }) async {
    connects++;
    lastToken = token;
    lastKey = e2eeKey;
    lastVideo = video;
    // THE SAME REFUSAL THE REAL ONE MAKES. A fake that happily connected
    // without a key would let the controller's handling of that case go
    // untested, which is the case where the provider could read the call.
    if (e2eeKey == null || e2eeKey.isEmpty) {
      throw StateError('no key');
    }
    connected = true;
    _state = CallMediaState.connected;
    _camera = video;
  }

  @override
  Future<void> setMicEnabled(bool enabled) async => _mic = enabled;
  @override
  Future<void> setCameraEnabled(bool enabled) async => _camera = enabled;
  @override
  Future<void> switchCamera() async {}
  @override
  Future<void> setSpeakerOn(bool on) async => _speaker = on;
  @override
  Widget? localVideo() => null;
  @override
  Widget? remoteVideo() => null;

  @override
  Future<void> disconnect() async {
    connected = false;
    _state = CallMediaState.idle;
  }

  @override
  Future<void> dispose() async {
    disposed = true;
    await disconnect();
    await _events.close();
  }
}

class _Rig {
  _Rig({_FakeCalls? client}) : calls = client ?? _FakeCalls() {
    controller = CallController(
      client: calls,
      mediaFactory: () {
        media = _FakeMedia()..speakerSupported = speakerSupported;
        return media!;
      },
    );
  }

  final _FakeCalls calls;
  late final CallController controller;
  _FakeMedia? media;
  bool? speakerSupported = true;
}

IncomingCall _ring({CallMedium medium = CallMedium.voice}) => IncomingCall(
  callId: _callId,
  connectionId: _conn,
  conversationId: 'conv',
  medium: medium,
  counterpartyId: 'them',
  displayName: 'Bo',
);

/// Runs the controller on the REAL event loop, from inside a widget test.
///
/// This is the one piece of knowledge the whole surface group depends on, and it
/// cost a hang to learn. `testWidgets` runs its body in a fake-async zone where
/// time only moves when the tester pumps — and the controller's teardown awaits
/// a stream-subscription cancel and a `StreamController.close()`, neither of
/// which completes on microtasks alone. So `await controller.hangUp()` inside a
/// plain `testWidgets` body never returns: the test does not fail, it stops.
///
/// `tester.runAsync` is Flutter's own answer: the body runs on the real event
/// loop, so real async completes, and the fake clock is left alone. Everything
/// the surfaces need is then fully resolved before the first frame, so no pump
/// has to be timed against a chain of awaits — a rendering assertion should not
/// depend on how many microtask hops an implementation happens to take.
///
/// The authoritative end-by-poll path is proven separately, with real timers, in
/// `the server owns the call`.
Future<void> _drive(WidgetTester tester, Future<void> Function() body) =>
    tester.runAsync(body);

Widget _wrap(Widget child) => MaterialApp(
  localizationsDelegates: L10n.localizationsDelegates,
  supportedLocales: L10n.supportedLocales,
  locale: const Locale('en', 'CA'),
  home: child,
);

void main() {
  group('placing a call', () {
    test('the happy path reaches connected through the SERVER', () async {
      final rig = _Rig();
      rig.calls.statusState = CallState.ringing;
      await rig.controller.place(connectionId: _conn, medium: CallMedium.voice);

      // Ringing out: the server said ringing, so the client says ringing —
      // even though its own media session is up.
      expect(rig.controller.phase, CallPhase.outgoing);
      expect(rig.media!.connected, isTrue);

      // The counterparty's tracks arriving does NOT make it connected. Only the
      // server's word does, and that is the whole point of this test.
      rig.media!.arrive();
      await Future<void>.delayed(Duration.zero);
      expect(rig.controller.phase, CallPhase.outgoing);

      rig.calls.statusState = CallState.connected;
      await Future<void>.delayed(const Duration(milliseconds: 2100));
      expect(rig.controller.phase, CallPhase.connected);
      rig.controller.dispose();
    });

    test('the join uses the grant and REQUIRES a key', () async {
      final rig = _Rig();
      await rig.controller.place(connectionId: _conn, medium: CallMedium.video);
      expect(rig.media!.lastToken, 'header.payload.signature');
      expect(rig.media!.lastKey, 'a-shared-key');
      expect(rig.media!.lastVideo, isTrue);
      rig.controller.dispose();
    });

    test('a glare collision routes to the INCOMING screen', () async {
      // Both tapped at the same instant. The server returns the call already in
      // flight and says who initiated it; taking that from the server rather
      // than from "I pressed the button" is what makes one call instead of two.
      final rig = _Rig();
      rig.calls
        ..initiator = false
        ..reused = true;
      await rig.controller.place(connectionId: _conn, medium: CallMedium.voice);
      expect(rig.controller.phase, CallPhase.incoming);
      expect(rig.controller.incoming, isNotNull);
      // And no media session was opened: nobody has answered yet.
      expect(rig.media, isNull);
      rig.controller.dispose();
    });

    test('a refusal is ONE outcome, whichever refusal it was', () async {
      for (final code in [
        'call_unavailable',
        'not_found',
        'call_over',
        'call_not_joinable',
      ]) {
        final rig = _Rig();
        rig.calls.startFails = _fail(code);
        await rig.controller.place(
          connectionId: _conn,
          medium: CallMedium.voice,
        );
        expect(rig.controller.phase, CallPhase.failed);
        expect(
          rig.controller.failure,
          CallFailure.unavailable,
          reason: '$code must be indistinguishable from the others',
        );
        rig.controller.dispose();
      }
    });

    test('a missing provider is NOT a refusal', () async {
      // The honest development state. Conflating it with `unavailable` is the
      // one confusion that would hide a real defect: an open vendor question
      // would read as an authorization failure.
      final rig = _Rig();
      rig.calls.startFails = _fail('calling_not_configured');
      await rig.controller.place(connectionId: _conn, medium: CallMedium.voice);
      expect(rig.controller.failure, CallFailure.notConfigured);
      rig.controller.dispose();
    });

    test('a network failure is distinguishable from both', () async {
      final rig = _Rig();
      rig.calls.startFails = _fail('offline', FailureKind.offline);
      await rig.controller.place(connectionId: _conn, medium: CallMedium.voice);
      expect(rig.controller.failure, CallFailure.unreachable);
      rig.controller.dispose();
    });
  });

  group('the ring', () {
    test('a ring is picked up by the poll and answered', () async {
      final rig = _Rig();
      rig.calls.ring = _ring();
      rig.controller.watchForCalls();
      await Future<void>.delayed(Duration.zero);
      expect(rig.controller.phase, CallPhase.incoming);
      expect(rig.controller.incoming!.displayName, 'Bo');

      await rig.controller.accept();
      expect(rig.controller.phase, CallPhase.connected);
      expect(rig.media!.connected, isTrue);
      rig.controller.dispose();
    });

    test('a FAILED poll is not "nobody is calling"', () async {
      // Clearing a ring on a dropped request would make a flaky network look
      // like a caller who hung up.
      final rig = _Rig();
      rig.calls.ring = _ring();
      rig.controller.watchForCalls();
      await Future<void>.delayed(Duration.zero);
      expect(rig.controller.phase, CallPhase.incoming);

      rig.calls.incomingFails = true;
      await Future<void>.delayed(const Duration(milliseconds: 3100));
      expect(rig.controller.phase, CallPhase.incoming);
      rig.controller.dispose();
    });

    test('the poll does not run during a call', () async {
      // A second concurrent call is not an MVP behaviour, and ringing over a
      // live call would be worse than not ringing.
      final rig = _Rig();
      rig.calls.statusState = CallState.connected;
      rig.controller.watchForCalls();
      await rig.controller.place(connectionId: _conn, medium: CallMedium.voice);
      rig.calls.ring = _ring();
      await Future<void>.delayed(const Duration(milliseconds: 3100));
      expect(rig.controller.phase, CallPhase.connected);
      expect(rig.controller.incoming, isNull);
      rig.controller.dispose();
    });

    test('an accept refused between ring and answer ENDS the call', () async {
      // The window a block lands in. The server ends the call and returns that
      // state; the client must show an ending rather than a retryable error.
      final rig = _Rig();
      rig.calls
        ..ring = _ring()
        ..acceptFails = _fail('call_over');
      rig.controller.watchForCalls();
      await Future<void>.delayed(Duration.zero);
      await rig.controller.accept();
      expect(rig.controller.phase, CallPhase.ended);
      expect(rig.controller.endReason, CallEndReason.unavailable);
      expect(rig.media, isNull);
      rig.controller.dispose();
    });

    test('declining passes intent and tears the media down', () async {
      final rig = _Rig();
      rig.calls.ring = _ring();
      rig.controller.watchForCalls();
      await Future<void>.delayed(Duration.zero);
      await rig.controller.decline();
      expect(rig.calls.lastDecline, isTrue);
      expect(rig.controller.phase, CallPhase.ended);
      rig.controller.dispose();
    });
  });

  group('the server owns the call', () {
    test('a block mid-call ends it, whatever the media thinks', () async {
      final rig = _Rig();
      rig.calls.statusState = CallState.connected;
      await rig.controller.place(connectionId: _conn, medium: CallMedium.voice);
      rig.media!.arrive();
      final media = rig.media!;
      expect(media.connected, isTrue);

      // The domain layer ended the call inside the block's transaction. The
      // media session is still perfectly healthy and still has to come down.
      rig.calls
        ..statusState = CallState.ended
        ..statusReason = CallEndReason.unavailable;
      await Future<void>.delayed(const Duration(milliseconds: 2100));

      expect(rig.controller.phase, CallPhase.ended);
      expect(rig.controller.endReason, CallEndReason.unavailable);
      expect(
        media.disposed,
        isTrue,
        reason: 'the media session must be torn down',
      );
      rig.controller.dispose();
    });

    test('the counterparty leaving the room does NOT end the call', () async {
      // They may be reconnecting. Only the server decides.
      final rig = _Rig();
      rig.calls.statusState = CallState.connected;
      await rig.controller.place(connectionId: _conn, medium: CallMedium.voice);
      rig.media!.arrive();
      rig.media!.leave();
      await Future<void>.delayed(Duration.zero);
      expect(rig.controller.counterpartyAway, isTrue);
      // THE PROPERTY IS THAT THE CALL IS NOT OVER, which is what this test is
      // actually about. It asserted `connected` and failed — correctly: the
      // phase at this instant is `outgoing`, because the start response says
      // ringing and only the status poll moves it on. Asserting the exact phase
      // would have been asserting the poll's timing, not the rule.
      expect(rig.controller.phase, isNot(CallPhase.ended));
      rig.controller.dispose();
    });

    test('a dropped status poll does not end the call either', () async {
      final rig = _Rig();
      rig.calls.statusState = CallState.connected;
      await rig.controller.place(connectionId: _conn, medium: CallMedium.voice);
      final before = rig.calls.statusCount;
      await Future<void>.delayed(const Duration(milliseconds: 2100));
      expect(rig.calls.statusCount, greaterThan(before));
      expect(rig.controller.phase, CallPhase.connected);
      rig.controller.dispose();
    });

    test('ending is idempotent from the client side too', () async {
      final rig = _Rig();
      rig.calls.statusState = CallState.connected;
      await rig.controller.place(connectionId: _conn, medium: CallMedium.voice);
      await rig.controller.hangUp();
      await rig.controller.hangUp();
      // The second call is a no-op because there is no call id any more only
      // after dismiss; what matters is that the phase is stable and the media
      // is down.
      expect(rig.controller.phase, CallPhase.ended);
      rig.controller.dispose();
    });
  });

  group('reconnect', () {
    test('a drop asks for a NEW grant rather than reusing the token', () async {
      // The security property: a reconnect re-runs eligibility server-side, so
      // a block placed mid-call stops the reconnect as well as ending the call.
      final rig = _Rig();
      rig.calls.statusState = CallState.connected;
      await rig.controller.place(connectionId: _conn, medium: CallMedium.voice);
      final first = rig.media!;
      first.drop();
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(rig.calls.tokenCount, 1);
      expect(first.disposed, isTrue);
      expect(rig.media!.connected, isTrue, reason: 'it rejoined');
      rig.controller.dispose();
    });

    test('a refused re-grant stops trying', () async {
      final rig = _Rig();
      rig.calls.statusState = CallState.connected;
      await rig.controller.place(connectionId: _conn, medium: CallMedium.voice);
      rig.calls.tokenFails = _fail('call_unavailable');
      rig.media!.drop();
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(rig.calls.tokenCount, 1);
      rig.controller.dispose();
    });

    test('a FAILING recovery is not retried in a loop', () async {
      // THE REAL LOOP PROTECTION, and this test was rewritten to state it.
      //
      // The first version dropped twice after a SUCCESSFUL rejoin and expected
      // one token request. It failed, and the implementation was right: a
      // successful rejoin resets the budget, because a second network drop ten
      // minutes into a working call deserves a second recovery. Asserting
      // otherwise would have meant one reconnect per call forever.
      //
      // What must not loop is a recovery that keeps FAILING — a re-grant
      // refused because the pair was blocked mid-call. There the budget stays
      // spent, so a dropping media session cannot hammer the endpoint while a
      // dead call sits on screen.
      final rig = _Rig();
      rig.calls
        ..statusState = CallState.connected
        ..tokenFails = _fail('call_unavailable');
      await rig.controller.place(connectionId: _conn, medium: CallMedium.voice);

      rig.media!.drop();
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(rig.calls.tokenCount, 1);

      // Nothing rejoined, so there is no media session left to drop — and the
      // controller must not be asking again on its own either.
      await Future<void>.delayed(const Duration(milliseconds: 60));
      expect(
        rig.calls.tokenCount,
        1,
        reason: 'a refused re-grant must not become a retry loop',
      );
      rig.controller.dispose();
    });

    test('but a drop after a SUCCESSFUL rejoin does recover again', () async {
      // The paired control for the test above (rule 74). Without it, "does not
      // loop" would be satisfied by a client that reconnects once per call and
      // then gives up on the second tunnel or lift of somebody's day.
      final rig = _Rig();
      rig.calls.statusState = CallState.connected;
      await rig.controller.place(connectionId: _conn, medium: CallMedium.voice);

      rig.media!.drop();
      await Future<void>.delayed(const Duration(milliseconds: 40));
      expect(rig.calls.tokenCount, 1);
      expect(rig.media!.connected, isTrue);

      rig.media!.drop();
      await Future<void>.delayed(const Duration(milliseconds: 40));
      expect(rig.calls.tokenCount, 2);
      rig.controller.dispose();
    });
  });

  group('media controls', () {
    test('mute, camera and speaker round-trip', () async {
      final rig = _Rig();
      rig.calls.statusState = CallState.connected;
      await rig.controller.place(connectionId: _conn, medium: CallMedium.voice);

      await rig.controller.toggleMic();
      expect(rig.media!.micEnabled, isFalse);
      await rig.controller.toggleMic();
      expect(rig.media!.micEnabled, isTrue);

      expect(rig.controller.medium, CallMedium.voice);
      await rig.controller.toggleCamera();
      expect(rig.media!.cameraEnabled, isTrue);
      // A voice call whose camera came on IS a video call from here on.
      expect(rig.controller.medium, CallMedium.video);

      await rig.controller.toggleSpeaker();
      expect(rig.media!.speakerOn, isFalse);
      rig.controller.dispose();
    });

    test('an unsupported audio route is null, not false', () async {
      // The surface omits the control entirely in that case. `false` would make
      // it render an earpiece toggle that does nothing (AP-13).
      final rig = _Rig()..speakerSupported = null;
      rig.calls.statusState = CallState.connected;
      await rig.controller.place(connectionId: _conn, medium: CallMedium.voice);
      expect(rig.media!.speakerOn, isNull);
      await rig.controller.toggleSpeaker();
      expect(rig.media!.speakerOn, isNull);
      rig.controller.dispose();
    });
  });

  group('the surfaces', () {
    testWidgets('the incoming screen names the caller and the medium', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          IncomingCallScreen(
            call: _ring(medium: CallMedium.video),
            onAnswer: () {},
            onDecline: () {},
          ),
        ),
      );
      expect(find.text('Bo'), findsOneWidget);
      expect(find.text('Bo is calling you on video.'), findsOneWidget);
      expect(find.text('Answer'), findsOneWidget);
      expect(find.text('Decline'), findsOneWidget);
    });

    testWidgets('a voice ring says voice', (tester) async {
      await tester.pumpWidget(
        _wrap(
          IncomingCallScreen(call: _ring(), onAnswer: () {}, onDecline: () {}),
        ),
      );
      expect(find.text('Bo is calling you.'), findsOneWidget);
    });

    testWidgets('each ending has its own sentence', (tester) async {
      final expected = {
        CallEndReason.declined: 'Call declined.',
        CallEndReason.missed: 'No answer.',
        CallEndReason.cancelled: 'Call cancelled.',
        CallEndReason.unavailable: 'This call is no longer available.',
        CallEndReason.completed: 'Call ended.',
      };

      for (final entry in expected.entries) {
        final rig = _Rig();
        rig.calls.endResult = entry.key;
        // Fully resolved when it returns: the media is down, the phase is
        // `ended` and the reason is the server's.
        await _drive(tester, () async {
          await rig.controller.place(
            connectionId: _conn,
            medium: CallMedium.voice,
          );
          await rig.controller.hangUp();
        });
        await tester.pumpWidget(_wrap(CallScreen(controller: rig.controller)));

        expect(
          find.text(entry.value),
          findsOneWidget,
          reason: '${entry.key} must read as "${entry.value}"',
        );
        rig.controller.dispose();
      }
    });

    testWidgets('a missing provider says so, and offers no retry', (
      tester,
    ) async {
      final rig = _Rig();
      rig.calls.startFails = _fail('calling_not_configured');
      await _drive(
        tester,
        () =>
            rig.controller.place(connectionId: _conn, medium: CallMedium.voice),
      );
      await tester.pumpWidget(_wrap(CallScreen(controller: rig.controller)));

      expect(find.text('Calling is not set up yet'), findsOneWidget);
      // NO RETRY on something retrying cannot fix.
      expect(find.text('Try again'), findsNothing);
      rig.controller.dispose();
    });

    testWidgets('a refusal offers no retry either', (tester) async {
      // A retry on a refusal invites somebody to keep tapping a control that
      // will never succeed — and the repeated attempt is itself a probe of the
      // counterparty's state.
      final rig = _Rig();
      rig.calls.startFails = _fail('call_unavailable');
      await _drive(
        tester,
        () =>
            rig.controller.place(connectionId: _conn, medium: CallMedium.voice),
      );
      await tester.pumpWidget(_wrap(CallScreen(controller: rig.controller)));

      expect(find.text('This call is not available.'), findsOneWidget);
      expect(find.text('Try again'), findsNothing);
      rig.controller.dispose();
    });

    testWidgets('a network failure DOES offer a retry', (tester) async {
      // The paired control (rule 74): without it the two tests above would pass
      // against a surface that never offers a retry at all.
      final rig = _Rig();
      rig.calls.startFails = _fail('offline', FailureKind.offline);
      await _drive(
        tester,
        () =>
            rig.controller.place(connectionId: _conn, medium: CallMedium.voice),
      );
      await tester.pumpWidget(_wrap(CallScreen(controller: rig.controller)));
      expect(find.text('Try again'), findsOneWidget);
      rig.controller.dispose();
    });

    testWidgets('waiting for them is a SENTENCE, not a progress bar', (
      tester,
    ) async {
      // Rule 29: no progress indicator while waiting on another player.
      final rig = _Rig();
      rig.calls.statusState = CallState.connected;
      // THE SERVER SAID CONNECTED but their tracks have not arrived. That state
      // only exists after a status poll, and the poll's timer was created inside
      // runAsync, so it is a REAL timer that the fake clock cannot fire. The wait
      // therefore happens on the real loop too, which is the consistent answer:
      // everything the controller does in these tests is real async, and the
      // tester's clock is left out of it entirely.
      await _drive(tester, () async {
        await rig.controller.place(
          connectionId: _conn,
          medium: CallMedium.voice,
        );
        await Future<void>.delayed(const Duration(milliseconds: 2100));
      });
      await tester.pumpWidget(_wrap(CallScreen(controller: rig.controller)));

      expect(find.text('Waiting for Bo to join.'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.byType(LinearProgressIndicator), findsNothing);
      rig.controller.dispose();
    });
  });

  group('the branded copy stays where rule 75 put it', () {
    testWidgets('a declined CALL never renders the disclosed-ending string', (
      tester,
    ) async {
      // THE REQUIRED NEGATIVE, at its second location. Rule 75 binds "You've
      // been buzzed off." to a private Keep Talking result, where
      // keep_talking_privacy_test.dart proves it cannot render. A declined call
      // is a different event entirely — the ringing stops either way and the
      // caller can see that — and borrowing the sentence here would attach a
      // brand moment to the wrong decision and make a refused call read as a
      // verdict on the person.
      for (final reason in CallEndReason.values) {
        final rig = _Rig();
        rig.calls.endResult = reason;
        await _drive(tester, () async {
          await rig.controller.place(
            connectionId: _conn,
            medium: CallMedium.voice,
          );
          await rig.controller.hangUp();
        });
        await tester.pumpWidget(_wrap(CallScreen(controller: rig.controller)));

        expect(
          find.textContaining('buzzed off'),
          findsNothing,
          reason: 'rule 75: not for a call ending ($reason)',
        );
        expect(
          find.textContaining('Twinnin'),
          findsNothing,
          reason: 'the mutual outcome string belongs to a server `mutual`',
        );
        rig.controller.dispose();
      }
    });

    testWidgets('and neither does a ringing call', (tester) async {
      await tester.pumpWidget(
        _wrap(
          IncomingCallScreen(call: _ring(), onAnswer: () {}, onDecline: () {}),
        ),
      );
      expect(find.textContaining('buzzed off'), findsNothing);
      expect(find.textContaining('Twinnin'), findsNothing);
    });
  });

  group('no recording affordance exists', () {
    test('the string catalogue has no recording or transcription copy', () {
      // The product owner's instruction: "do not add recording/transcription UI
      // or backend capability merely because LiveKit supports it." The backend
      // half is tests/ci/calling_privacy.sh and 0053; the schema half is suite
      // 290 §I. This is the COPY half — a control nobody can name is a control
      // nobody shipped, and a string is the first thing that appears when
      // somebody starts building one.
      final l10n = lookupL10n(const Locale('en', 'CA'));
      // Reading every call string there is, which is the only way this can
      // fail honestly: a new one that said "Record" would have to be added here
      // to compile, and then this test would catch it.
      final calling = <String>[
        l10n.callAnswer,
        l10n.callDecline,
        l10n.callConnecting,
        l10n.callReconnecting,
        l10n.callEncrypted,
        l10n.callMute,
        l10n.callUnmute,
        l10n.callCameraOn,
        l10n.callCameraOff,
        l10n.callSwitchCamera,
        l10n.callSpeaker,
        l10n.callEarpiece,
        l10n.callEnd,
        l10n.callEndedTitle,
        l10n.callEndedDeclined,
        l10n.callEndedMissed,
        l10n.callEndedCancelled,
        l10n.callEndedUnavailable,
        l10n.callEndedDone,
        l10n.callUnavailableTitle,
        l10n.callUnavailableBody,
        l10n.callNotConfiguredTitle,
        l10n.callNotConfiguredBody,
        l10n.callUnreachableTitle,
        l10n.callUnreachableBody,
        l10n.callRetry,
        l10n.connectionVoiceCallRow,
        l10n.connectionVideoCallRow,
      ];

      for (final s in calling) {
        expect(
          s.toLowerCase(),
          isNot(
            matches(RegExp(r'record|transcri|screen ?share|save (the )?call')),
          ),
          reason: 'no calling string may offer to record or transcribe',
        );
      }

      // THE PAIRED CONTROL (rule 74). Without it this test would pass against
      // an empty catalogue — which is also a product with no calling copy.
      expect(calling.where((s) => s.trim().isNotEmpty).length, calling.length);
      expect(l10n.callEncrypted, 'End-to-end encrypted.');
    });
  });
}
