/// In-call games (product owner decision 5, 2026-11-26).
///
/// **The five existing games, inside an active call.** Nothing here is a game of its own: the invitation is an
/// ordinary invitation (calls-game -> app.invite_to_game), the session is an ordinary server-held session, and the
/// stage is [SessionStage] — the same renderers, lifecycle, reveal, escalation and Keep Talking the Play tab uses.
///
/// **Both people stay synchronised by the SERVER**, never by the call: each client polls `calls-game` for the pair's
/// invitation and session, enters the same session, and polls the same reveal. The media channel carries no game
/// state, so E2EE, the token grant and the call controls are exactly what M8-D shipped.
///
/// **Ending a game never ends the call.** Leave, the outcome screen and "Back to call" all return to the call; only
/// the call's own End control ends it. A call ending leaves the session where it is on the server, resumable from the
/// Play tab (turn-based, decision 4), which is also the session recovery after an app restart.
///
/// **Answer privacy is the game's own**: an answer is sent to the server and revealed only when both are in.
library;

import 'dart:async';

import 'package:flutter/material.dart' show Material, MaterialType;
import 'package:flutter/widgets.dart';

import '../../app/call_controller.dart';
import '../../design/components/pill.dart';
import '../../design/components/screen.dart';
import '../../design/components/text.dart';
import '../../design/surface.dart';
import '../../design/theme.dart';
import '../../design/tokens/space.dart';
import '../../domain/game.dart';
import '../../domain/in_call.dart';
import '../../domain/result.dart';
import '../../l10n/app_localizations.dart';
import '../play/play_controller.dart';
import '../play/play_tab.dart' show gameName, playNoticeText;
import '../play/session_outcome_screen.dart';
import '../play/session_stage.dart';

class InCallGameController extends ChangeNotifier {
  InCallGameController({
    required CallGameClient client,
    required GameClient games,
    required this.callId,
    Duration? interval,
  }) : _client = client,
       _games = games,
       play = PlayController(client: games),
       _interval = interval ?? const Duration(seconds: 3);

  final CallGameClient _client;
  final GameClient _games;
  final String callId;
  final Duration _interval;

  /// The session's own controller, focused on the session being played in this call.
  final PlayController play;

  CallGameState _state = CallGameState.none;
  CallGameState get state => _state;

  bool _choosing = false;
  bool get choosing => _choosing;

  bool _showing = false;

  /// The game is on screen (the call continues underneath it).
  bool get showing => _showing;

  bool _busy = false;
  bool get busy => _busy;

  bool _failed = false;
  bool get failed => _failed;

  /// Set when THIS person sent an invitation in this call, so the stage opens for them when it is accepted. A session
  /// that already existed is never opened without a tap.
  bool _invitedHere = false;

  Timer? _poll;
  bool _disposed = false;

  void start() {
    if (_poll != null || _disposed) return;
    _poll = Timer.periodic(_interval, (_) => refresh());
    refresh();
  }

  Future<void> refresh() async {
    final r = await _client.state(callId);
    if (_disposed) return;
    // A failed poll is silence; the last answer stands until the next one.
    if (r case Ok<CallGameState>(:final value)) {
      _state = value;
      if (_invitedHere && value.sessionId != null && !_showing) {
        _invitedHere = false;
        await open();
        return;
      }
      _notify();
    }
  }

  void choose() {
    _choosing = true;
    _failed = false;
    _notify();
  }

  void cancelChoice() {
    _choosing = false;
    _notify();
  }

  Future<void> invite(GameType game) async {
    if (_busy) return;
    _busy = true;
    _failed = false;
    _notify();
    final r = await _client.invite(callId: callId, gameWire: game.wire);
    _busy = false;
    _choosing = false;
    if (r.isOk) {
      _invitedHere = true;
    } else {
      _failed = true;
    }
    _notify();
    await refresh();
  }

  Future<void> respond({required bool accept}) async {
    final inv = _state.invitation;
    if (_busy || inv == null || inv.mine) return;
    _busy = true;
    _failed = false;
    _notify();
    final r = await _games.respondToInvitation(
      invitationId: inv.id,
      accept: accept,
    );
    _busy = false;
    if (!r.isOk) _failed = true;
    _notify();
    await refresh();
    if (accept && r.isOk) await open();
  }

  /// Puts the pair's session on screen and enters it (ready, then the round the server gives).
  Future<void> open() async {
    final session = _state.sessionId;
    if (session == null) return;
    play.focusSessionId = session;
    _showing = true;
    _notify();
    await play.refresh();
    await play.enter();
  }

  /// Back to the call. Changes nothing on the server: the session stays where it is.
  Future<void> backToCall() async {
    _showing = false;
    _notify();
    await play.leave();
    await refresh();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _poll?.cancel();
    play.dispose();
    super.dispose();
  }
}

/// The call's game controls, shown above the media controls while connected.
class InCallGameControls extends StatelessWidget {
  const InCallGameControls({
    required this.games,
    required this.counterpartyName,
    super.key,
  });

  final InCallGameController games;
  final String? counterpartyName;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final s = games.state;
    if (!s.available) return const SizedBox.shrink();

    final children = <Widget>[];
    final inv = s.invitation;
    if (s.sessionId != null) {
      children.add(
        Pill(
          label: l10n.callGameContinue(gameName(s.sessionGame ?? '')),
          onPressed: games.busy ? null : games.open,
        ),
      );
    } else if (inv != null && !inv.mine) {
      children.addAll([
        Semantics(
          liveRegion: true,
          child: TwinninText.body(
            l10n.callGameInvited(counterpartyName ?? '', gameName(inv.game)),
            align: TextAlign.center,
          ),
        ),
        const SizedBox(height: Space.s2),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: Space.s2,
          children: [
            Pill(
              label: l10n.callGameAccept,
              onPressed: games.busy ? null : () => games.respond(accept: true),
            ),
            Pill(
              label: l10n.callGameDecline,
              emphasis: PillEmphasis.quiet,
              onPressed: games.busy ? null : () => games.respond(accept: false),
            ),
          ],
        ),
      ]);
    } else if (inv != null && inv.mine) {
      // Factual, no waiting state and no elapsed time (rule 29).
      children.add(
        TwinninText.caption(
          l10n.callGameSent(gameName(inv.game)),
          align: TextAlign.center,
        ),
      );
    } else if (games.choosing) {
      children.addAll([
        TwinninText.caption(l10n.callGameChoose, align: TextAlign.center),
        const SizedBox(height: Space.s2),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: Space.s2,
          runSpacing: Space.s2,
          children: [
            for (final g in const [
              GameType.chemistryCards,
              GameType.wouldYouRather,
              GameType.whoIsMoreLikely,
              GameType.guessMe,
              GameType.redGreenFlag,
            ])
              Pill(
                label: gameName(g.wire),
                onPressed: games.busy ? null : () => games.invite(g),
              ),
            Pill(
              label: l10n.callGameCancel,
              emphasis: PillEmphasis.quiet,
              onPressed: games.cancelChoice,
            ),
          ],
        ),
      ]);
    } else {
      children.add(Pill(label: l10n.callGamePlay, onPressed: games.choose));
    }

    if (games.failed) {
      children.add(
        Padding(
          padding: const EdgeInsets.only(top: Space.s2),
          child: Semantics(
            liveRegion: true,
            child: TwinninText.caption(
              l10n.callGameFailed,
              align: TextAlign.center,
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: Space.s4),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
  }
}

/// The game, on screen during the call, with the call's own controls kept within reach beneath it.
class InCallGameSurface extends StatelessWidget {
  const InCallGameSurface({
    required this.games,
    required this.call,
    required this.onSafety,
    super.key,
  });

  final InCallGameController games;
  final CallController call;

  /// Report / Block / safety resources for the other person, from the stage's Safety control.
  final void Function(String counterpartyId, String name, String sessionId)?
  onSafety;

  void _safety() {
    final p = games.play;
    final id = p.counterpartyId;
    final s = p.sessionId;
    if (id != null && s != null) onSafety?.call(id, p.counterpartyName, s);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: games.play,
      builder: (context, _) {
        final p = games.play;
        final Widget body;
        if (p.escalation != null ||
            (p.phase == PlayPhase.playing && p.prompt != null)) {
          body = SessionStage(
            controller: p,
            onSafety: _safety,
            onLeave: games.backToCall,
          );
        } else if (p.phase == PlayPhase.finished) {
          body = SessionOutcomeScreen(
            counterpartyName: p.counterpartyName,
            outcome: p.keepTalking,
            busy: p.busy,
            onDecide: p.decideKeepTalking,
            onOpenConnections: games.backToCall,
            onBackToPlay: games.backToCall,
          );
        } else {
          body = _Waiting(games: games);
        }
        return Column(
          children: [
            Expanded(child: body),
            _CallBar(call: call, games: games),
          ],
        );
      },
    );
  }
}

/// Before the first round: the play notice (for example, waiting for both to be ready) as a sentence, never a
/// spinner (rule 29), with the way back to the call.
class _Waiting extends StatelessWidget {
  const _Waiting({required this.games});

  final InCallGameController games;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final notice = games.play.notice;
    return TwinninScreen(
      surfaceClass: SurfaceClass.theatre,
      child: ContentColumn(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TwinninText.title(gameName(games.state.sessionGame ?? '')),
            const SizedBox(height: Space.s2),
            Semantics(
              liveRegion: true,
              child: TwinninText.body(
                notice == null
                    ? l10n.playStarting
                    : playNoticeText(l10n, notice),
                ink: InkLevel.mid,
              ),
            ),
            const SizedBox(height: Space.s6),
            Align(
              alignment: Alignment.centerLeft,
              child: Pill(
                label: l10n.playRetry,
                onPressed: games.play.busy ? null : games.play.enter,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The call, kept within reach under the game: who, mute, back to the call, end. Ending the call is the only control
/// here that ends anything; it is outlined, because the stage above may hold the screen's one accent fill (rule 22).
class _CallBar extends StatelessWidget {
  const _CallBar({required this.call, required this.games});

  final CallController call;
  final InCallGameController games;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    return ListenableBuilder(
      listenable: call,
      builder: (context, _) {
        final media = call.media;
        final name = call.displayName;
        final surface = Surface.resolve(
          surfaceClass: SurfaceClass.theatre,
          systemBrightness: MediaQuery.platformBrightnessOf(context),
        );
        return SurfaceScope(
          surface: surface,
          child: DecoratedBox(
            decoration: BoxDecoration(color: surface.ground),
            child: Material(
              type: MaterialType.transparency,
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    Space.s4,
                    Space.s2,
                    Space.s4,
                    Space.s4,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (name != null)
                        TwinninText.caption(
                          l10n.callGameOnCall(name),
                          align: TextAlign.center,
                        ),
                      const SizedBox(height: Space.s2),
                      _CallControls(
                        mute: Pill(
                          label: media?.micEnabled == false
                              ? l10n.callUnmute
                              : l10n.callMute,
                          expand: true,
                          onPressed: media == null ? null : call.toggleMic,
                        ),
                        back: Pill(
                          label: l10n.callGameBackToCall,
                          expand: true,
                          onPressed: games.backToCall,
                        ),
                        end: Pill(
                          label: l10n.callEnd,
                          expand: true,
                          onPressed: call.busy ? null : call.hangUp,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// The call's three controls under a game, in as little height as the screen allows (product owner, 2026-11-26:
/// "compact responsive layout without reducing accessibility or usability").
///
/// * ONE ROW — Mute · Back to call · End call — on an ordinary phone at ordinary text sizes: about a third of the height
///   the stacked version took from the game.
/// * TWO ROWS — Mute · End call, then Back to call — when the screen is narrow or the text is large (or both), because
///   three labels in thirds would wrap to three lines each at 200 % in French.
///
/// Every control keeps the 48 dp floor (CR-031) and its full label: a label wraps, never truncates (Pill), and nothing
/// is moved behind a menu. End call keeps its own place at the row's end, away from Mute.
class _CallControls extends StatelessWidget {
  const _CallControls({
    required this.mute,
    required this.back,
    required this.end,
  });

  final Widget mute;
  final Widget back;
  final Widget end;

  @override
  Widget build(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).scale(1);
    return LayoutBuilder(
      builder: (context, c) {
        final oneRow = c.maxWidth / scale >= 340;
        if (oneRow) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: mute),
              const SizedBox(width: Space.s2),
              Expanded(child: back),
              const SizedBox(width: Space.s2),
              Expanded(child: end),
            ],
          );
        }
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: mute),
                const SizedBox(width: Space.s2),
                Expanded(child: end),
              ],
            ),
            const SizedBox(height: Space.s2),
            back,
          ],
        );
      },
    );
  }
}
