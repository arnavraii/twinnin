/// The call in progress, and how it ends (M8-D).
///
/// **Class A Theatre, dark regardless of the system appearance** (D-M2-38, rule
/// 22). A call is one of the four surfaces that takes Nocturne's darkest
/// expression, and on a video call the picture is the surface — which is the
/// same rule photography follows in the Gallery, so the overlaid text sits on
/// `scrim.text` through [FullBleedMedia] rather than on raw video. Contrast over
/// a live camera feed cannot be left to the camera.
///
/// **Every line on this screen comes from the server.** The status sentence is
/// derived from [CallController.phase], which is derived from `calls-status` —
/// never from whether a media track happens to have arrived. A screen that said
/// "connected" because its own audio was up would keep saying it after a block
/// took the call down, because the provider has no idea what a TWINNIN block is.
///
/// **Three things this surface deliberately does not have:**
///
/// * **No timer.** A call duration on screen is a measurement of a private
///   conversation, and it is the one number people screenshot. Nothing in the
///   product needs it, and `log.ts` denies the field family for the same reason.
/// * **No progress indicator while waiting on the other person** (rule 29). The
///   waiting state is a sentence.
/// * **No recording control, and no affordance that could become one.** There
///   is no capability to attach it to: the join grant refuses `roomRecord` and
///   there is nowhere to store output (0053).
///
/// **Safety stays reachable from the call**, as the product owner's instruction
/// requires — but it is reached by ending the call and using the controls on the
/// connection, not by a second block control layered over live video. Blocking
/// ends the call server-side in the same transaction, so the two orders produce
/// the same outcome; what differs is that a destructive control is not sitting
/// one mis-tap away from a mute button.
library;

import 'package:flutter/widgets.dart';

import '../../app/call_controller.dart';
import '../../design/components/hit_target.dart';
import '../../design/components/media.dart';
import '../../design/components/pill.dart';
import '../../design/components/screen.dart';
import '../../design/components/text.dart';
import '../../design/surface.dart';
import '../../design/theme.dart';
import '../../design/tokens/space.dart';
import '../../domain/call_media.dart';
import '../../domain/calls.dart';
import '../../l10n/app_localizations.dart';
import 'in_call_game.dart';

class CallScreen extends StatelessWidget {
  const CallScreen({
    required this.controller,
    this.games,
    this.onGameSafety,
    super.key,
  });

  final CallController controller;

  /// In-call games (2026-11-26). Present only while the call is connected, in a build with a server.
  final InCallGameController? games;

  /// Report / Block / safety resources from an in-call game's Safety control.
  final void Function(String counterpartyId, String name, String sessionId)?
  onGameSafety;

  @override
  Widget build(BuildContext context) {
    final g = games;
    return ListenableBuilder(
      listenable: Listenable.merge([controller, ?g]),
      builder: (context, _) => switch (controller.phase) {
        CallPhase.ended => _Ended(controller: controller),
        CallPhase.failed => _Failed(controller: controller),
        // The game takes the screen; the call goes on underneath it, its controls kept in a bar below.
        _ when g != null && g.showing => InCallGameSurface(
          games: g,
          call: controller,
          onSafety: onGameSafety,
        ),
        _ => _Live(controller: controller, games: g),
      },
    );
  }
}

// ---------------------------------------------------------------- live
class _Live extends StatelessWidget {
  const _Live({required this.controller, this.games});

  final CallController controller;
  final InCallGameController? games;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final media = controller.media;
    final remote = media?.remoteVideo();

    final overlay = _Overlay(
      controller: controller,
      status: _status(l10n),
      games: games,
    );

    // THE VIDEO IS THE SURFACE when there is video to show. Where there is not —
    // a voice call, or a video call whose counterparty has not joined — the
    // screen is the name and the status, not a black rectangle pretending to be
    // a video that has not arrived.
    if (controller.medium == CallMedium.video && remote != null) {
      return TwinninScreen(
        surfaceClass: SurfaceClass.theatre,
        lightPool: false,
        mediaToTopEdge: true,
        child: FullBleedMedia(
          media: remote,
          topChrome: _SelfView(media: media),
          child: overlay,
        ),
      );
    }

    return TwinninScreen(
      surfaceClass: SurfaceClass.theatre,
      child: ContentColumn(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Spacer(),
            if (controller.displayName != null)
              TwinninText.displayL(controller.displayName!),
            const Spacer(),
            overlay,
            const SizedBox(height: Space.s6),
          ],
        ),
      ),
    );
  }

  /// The one sentence that says what is happening, in the server's terms.
  ///
  /// Order matters: a reconnect and an absent counterparty are more informative
  /// than "connected", so they win. Each is a complete sentence rather than a
  /// fragment assembled from a state name.
  String _status(L10n l10n) {
    if (controller.reconnecting) return l10n.callReconnecting;

    final name = controller.displayName;
    if (controller.counterpartyAway && name != null) {
      return l10n.callCounterpartyAway(name);
    }

    return switch (controller.phase) {
      CallPhase.joining => l10n.callConnecting,
      // RINGING OUT. Named if the server has told us who; "Calling." if not —
      // never "Calling null", which is what a careless interpolation gives.
      CallPhase.outgoing =>
        name == null ? l10n.callCallingUnknown : l10n.callCalling(name),
      // CONNECTED SERVER-SIDE, but their tracks may not be here yet. Saying so
      // is more honest than silence, and it is a sentence rather than a spinner
      // (rule 29).
      CallPhase.connected =>
        controller.remoteJoined || name == null
            ? l10n.callEncrypted
            : l10n.callWaitingForThem(name),
      _ => l10n.callConnecting,
    };
  }
}

/// The status line and the controls, over the scrim on video and in the column
/// on voice.
class _Overlay extends StatelessWidget {
  const _Overlay({required this.controller, required this.status, this.games});

  final CallController controller;
  final String status;
  final InCallGameController? games;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final media = controller.media;
    final speaker = media?.speakerOn;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        TwinninText.body(status, ink: InkLevel.mid, align: TextAlign.center),
        const SizedBox(height: Space.s4),

        // In-call games: offered only on a CONNECTED call, and only what the server says is available.
        if (games != null && controller.phase == CallPhase.connected)
          InCallGameControls(
            games: games!,
            counterpartyName: controller.displayName,
          ),

        // The media controls. Wrapped rather than laid out in a fixed row: at
        // 320pt with large text four controls do not fit on one line, and a
        // control that has slid off the edge of a call screen is a control
        // somebody cannot use to mute themselves.
        Wrap(
          alignment: WrapAlignment.center,
          spacing: Space.s2,
          runSpacing: Space.s2,
          children: [
            _Control(
              // The label is what the control DOES, not the state it is in:
              // "Mute" when live, "Unmute" when muted. A toggle labelled with
              // its own state is the classic screen-reader ambiguity.
              label: media?.micEnabled == false
                  ? l10n.callUnmute
                  : l10n.callMute,
              onPressed: media == null ? null : controller.toggleMic,
            ),
            _Control(
              label: media?.cameraEnabled == true
                  ? l10n.callCameraOff
                  : l10n.callCameraOn,
              onPressed: media == null ? null : controller.toggleCamera,
            ),
            if (media?.cameraEnabled == true)
              _Control(
                label: l10n.callSwitchCamera,
                onPressed: controller.switchCamera,
              ),
            // ABSENT, not disabled, where the platform does not expose the
            // audio route — a control that does nothing is worse than a surface
            // that does not claim the capability (AP-13).
            if (speaker != null)
              _Control(
                label: speaker ? l10n.callEarpiece : l10n.callSpeaker,
                onPressed: controller.toggleSpeaker,
              ),
          ],
        ),

        const SizedBox(height: Space.s4),
        // The single accent fill on this screen (rule 22). It is the screen's
        // unambiguous primary action, and it carries no danger token: ending a
        // call is not a failure (rules 24, 36).
        Pill(
          label: l10n.callEnd,
          emphasis: PillEmphasis.filled,
          expand: true,
          onPressed: controller.busy ? null : controller.hangUp,
        ),
      ],
    );
  }
}

class _Control extends StatelessWidget {
  const _Control({required this.label, required this.onPressed});

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    // CR-031: the hit and semantic target floor, measured rather than trusted.
    return HitTarget(
      child: Pill(
        label: label,
        emphasis: PillEmphasis.outlined,
        onPressed: onPressed,
      ),
    );
  }
}

/// The self-view, inset at the top. Small, and absent when the camera is off.
class _SelfView extends StatelessWidget {
  const _SelfView({required this.media});

  final CallMedia? media;

  @override
  Widget build(BuildContext context) {
    final local = media?.localVideo();
    if (local == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.all(Layout.gutter),
      child: Align(
        alignment: Alignment.topRight,
        child: SizedBox(
          width: 96,
          height: 128,
          // `radius.object` is permitted for exactly four content types and a
          // self-view is not one of them (rule 22), so this is a bleed-radius
          // rectangle — the same shape rule media follows everywhere else.
          child: local,
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- ended
class _Ended extends StatelessWidget {
  const _Ended({required this.controller});

  final CallController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);

    // ONE SENTENCE PER OUTCOME, and `unavailable` is the collapsed one: it
    // covers a block in either direction and a loss of eligibility on either
    // side, and both participants see the identical line. Naming the cause here
    // would undo work done server-side specifically to prevent it (rules 64,
    // 78).
    //
    // NONE of these is the branded disclosed-ending string. Rule 75 binds "You
    // have been buzzed off." to a private Keep Talking result, and a declined
    // call is not that decision — borrowing the sentence here would attach a
    // brand moment to the wrong event and make a refused call read as a verdict.
    final line = switch (controller.endReason) {
      CallEndReason.declined => l10n.callEndedDeclined,
      CallEndReason.missed => l10n.callEndedMissed,
      CallEndReason.cancelled => l10n.callEndedCancelled,
      CallEndReason.unavailable => l10n.callEndedUnavailable,
      _ => l10n.callEndedTitle,
    };

    return TwinninScreen(
      surfaceClass: SurfaceClass.theatre,
      child: ContentColumn(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (controller.displayName != null)
              TwinninText.title(controller.displayName!),
            const SizedBox(height: Space.s2),
            TwinninText.body(line, ink: InkLevel.mid),
            const SizedBox(height: Space.s6),
            Align(
              alignment: Alignment.centerLeft,
              child: Pill(
                label: l10n.callEndedDone,
                onPressed: controller.dismiss,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- failed
class _Failed extends StatelessWidget {
  const _Failed({required this.controller});

  final CallController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);

    // THREE OUTCOMES, KEPT DISTINCT. `notConfigured` is the honest development
    // state — production calling is behind a contractual gate — and showing it
    // as "unavailable" would make an open vendor question look like an
    // authorization failure, which is the one confusion that would hide a real
    // defect. `unavailable` is the collapsed refusal and says nothing further.
    final (headline, body, retry) = switch (controller.failure) {
      CallFailure.notConfigured => (
        l10n.callNotConfiguredTitle,
        l10n.callNotConfiguredBody,
        false,
      ),
      CallFailure.unavailable => (
        l10n.callUnavailableTitle,
        l10n.callUnavailableBody,
        false,
      ),
      _ => (l10n.callUnreachableTitle, l10n.callUnreachableBody, true),
    };

    return TwinninScreen(
      surfaceClass: SurfaceClass.theatre,
      child: ContentColumn(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            TwinninText.title(headline),
            const SizedBox(height: Space.s2),
            TwinninText.body(body, ink: InkLevel.mid),
            const SizedBox(height: Space.s6),
            Align(
              alignment: Alignment.centerLeft,
              child: Pill(
                // A RETRY ONLY WHERE RETRYING COULD WORK. Offering "Try again"
                // on a refusal would invite somebody to keep tapping a control
                // that will never succeed, and the repeated attempt is itself a
                // probe of the counterparty's state.
                label: retry ? l10n.callRetry : l10n.callEndedDone,
                onPressed: controller.dismiss,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
