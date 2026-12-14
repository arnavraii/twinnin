/// Game Now (FDD 5.5, M0 S2 baseline, M1 PL-04..PL-07, PL-10) — functional completion, 2026-11-25.
///
/// The SERVER pairs people and decides everything here; this file shows its answers:
///
/// | Server state | Surface |
/// |---|---|
/// | `searching` | PL-05: honest — a sentence, never a spinner or an estimate (M0 S2: no wait-time prediction) |
/// | `found` | PL-06: the card, two equally weighted answers |
/// | `decided` | a neutral line. NOT "waiting for them": the outcome is revealed only at a FIXED deadline, so the wait says nothing about the other person's answer (rule 29) |
/// | `started` | the session exists; the Play tab takes over with the ordinary lobby and ready check |
/// | `closed` | PL-10: one non-attributing sentence, whoever declined, or nobody |
/// | `unavailable` | PL-07: a first-class surface routing to turn-based play with a match |
///
/// Polling runs only while this screen is open and the state can change on its own.
library;

import 'dart:async';

import 'package:flutter/widgets.dart';

import '../../design/components/back.dart';
import '../../design/components/pill.dart';
import '../../design/components/screen.dart';
import '../../design/components/text.dart';
import '../../design/surface.dart';
import '../../design/theme.dart';
import '../../design/tokens/space.dart';
import '../../domain/api_transport.dart';
import '../../domain/game.dart';
import '../../domain/result.dart';
import '../../l10n/app_localizations.dart';
import '../shared/choice_row.dart';

enum GameNowState {
  idle,
  searching,
  unavailable,
  found,
  decided,
  started,
  closed,
}

class GameNowStatus {
  const GameNowStatus({
    required this.state,
    this.pairingId,
    this.game,
    this.counterpartyName,
  });

  factory GameNowStatus.fromJson(Map<String, dynamic> j) => GameNowStatus(
    state: GameNowState.values.firstWhere(
      (s) => s.name == j['state'],
      orElse: () => GameNowState.idle,
    ),
    pairingId: j['pairing_id'] as String?,
    game: j['game_type'] as String?,
    counterpartyName: j['counterparty_name'] as String?,
  );

  final GameNowState state;
  final String? pairingId;
  final String? game;
  final String? counterpartyName;
}

abstract class GameNowClient {
  Future<Result<GameNowStatus>> status();
  Future<Result<GameNowStatus>> enter(GameType game);
  Future<Result<GameNowStatus>> leave();
  Future<Result<void>> respond({
    required String pairingId,
    required bool accept,
  });
}

class HttpGameNowClient implements GameNowClient {
  HttpGameNowClient(this._api);

  final ApiTransport _api;

  Future<Result<GameNowStatus>> _call(Map<String, dynamic> body) async =>
      (await _api.callFunction(
        'games-now',
        body: body,
      )).map(GameNowStatus.fromJson);

  @override
  Future<Result<GameNowStatus>> status() => _call(const {'action': 'status'});

  @override
  Future<Result<GameNowStatus>> enter(GameType game) =>
      _call({'action': 'enter', 'game_type': game.wire});

  @override
  Future<Result<GameNowStatus>> leave() => _call(const {'action': 'leave'});

  @override
  Future<Result<void>> respond({
    required String pairingId,
    required bool accept,
  }) async => (await _api.callFunction(
    'games-now',
    body: {'action': 'respond', 'pairing_id': pairingId, 'accept': accept},
  )).map((_) {});
}

class GameNowController extends ChangeNotifier {
  GameNowController({
    required GameNowClient client,
    required this.onStarted,
    Duration? interval,
  }) : _client = client,
       _interval = interval ?? const Duration(seconds: 3);

  final GameNowClient _client;
  final Duration _interval;

  /// The session exists: the Play tab reads it from the server and takes over.
  final VoidCallback onStarted;

  GameNowStatus _status = const GameNowStatus(state: GameNowState.idle);
  GameNowStatus get status => _status;
  bool _failed = false;
  bool get failed => _failed;
  bool _busy = false;
  bool get busy => _busy;

  /// 0137: the SERVER refused to join because this person's profile essentials are not complete. Never a guess: set
  /// only by that refusal, cleared by the next attempt.
  bool _essentialsNeeded = false;
  bool get essentialsNeeded => _essentialsNeeded;
  Timer? _timer;
  bool _detached = false;

  /// The screen is gone (2026-11-26: found when a test tore the app down with the screen open — the route never
  /// completed, so nothing disposed the controller and it kept polling; sign-out rebuilds the app the same way).
  /// Polling stops here, and a person still SEARCHING leaves the pool: availability is presence, never a background
  /// job. Best effort — a failed leave is answered by the pool entry expiring (policy `pool_minutes`).
  void detach() {
    if (_detached) return;
    _detached = true;
    _timer?.cancel();
    if (_status.state == GameNowState.searching) unawaited(_client.leave());
  }

  void _apply(Result<GameNowStatus> r) {
    switch (r) {
      case Ok(:final value):
        _status = value;
        _failed = false;
      case Failure():
        // A failed read is not a state change. The last known state stays, and the screen says it could not check.
        _failed = true;
    }
    _schedule();
    if (_status.state == GameNowState.started) {
      onStarted();
    }
    notifyListeners();
  }

  void _schedule() {
    _timer?.cancel();
    if (_detached) return;
    final moving = switch (_status.state) {
      GameNowState.searching ||
      GameNowState.found ||
      GameNowState.decided => true,
      _ => false,
    };
    if (moving) {
      _timer = Timer(_interval, () async => _apply(await _client.status()));
    }
  }

  Future<void> load() async => _apply(await _client.status());

  Future<void> enter(GameType game) async {
    _busy = true;
    notifyListeners();
    final r = await _client.enter(game);
    _busy = false;
    _essentialsNeeded =
        r is Failure<GameNowStatus> &&
        r.failure.code == 'profile_essentials_incomplete';
    _apply(r);
  }

  /// Back to choosing a game, after `closed` or `unavailable`. Local only: the server's next state comes from the
  /// next `enter`, whose pool entry is newer than the last pairing.
  void reset() {
    _timer?.cancel();
    _status = const GameNowStatus(state: GameNowState.idle);
    _failed = false;
    notifyListeners();
  }

  Future<void> leave() async {
    _timer?.cancel();
    _apply(await _client.leave());
  }

  Future<void> respond({required bool accept}) async {
    final id = _status.pairingId;
    if (id == null) return;
    _busy = true;
    notifyListeners();
    await _client.respond(pairingId: id, accept: accept);
    _busy = false;
    _apply(await _client.status());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}

class GameNowScreen extends StatefulWidget {
  const GameNowScreen({
    required this.controller,
    required this.onBack,
    required this.gameName,
    this.onCompleteProfile,
    super.key,
  });

  final GameNowController controller;

  /// Opens the person's own profile editor, after a refusal for unfinished profile essentials (0137).
  final VoidCallback? onCompleteProfile;
  final VoidCallback onBack;
  final String Function(String wire) gameName;

  @override
  State<GameNowScreen> createState() => _GameNowScreenState();
}

class _GameNowScreenState extends State<GameNowScreen> {
  @override
  void initState() {
    super.initState();
    unawaited(widget.controller.load());
  }

  @override
  void dispose() {
    widget.controller.detach();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.controller,
    builder: (context, _) {
      final c = widget.controller;
      final l10n = L10n.of(context);
      final game = c.status.game == null ? '' : widget.gameName(c.status.game!);
      return TwinninScreen(
        surfaceClass: SurfaceClass.workshop,
        chrome: BackChrome(onBack: widget.onBack),
        child: ContentColumn(
          child: ListView(
            children: [
              const SizedBox(height: Space.s6),
              ...switch (c.status.state) {
                GameNowState.idle => [
                  TwinninText.displayL(l10n.gameNowTitle),
                  const SizedBox(height: Space.s2),
                  TwinninText.body(l10n.gameNowIntro, ink: InkLevel.mid),
                  const SizedBox(height: Space.s8),
                  for (final g in const [
                    GameType.chemistryCards,
                    GameType.wouldYouRather,
                    GameType.whoIsMoreLikely,
                    GameType.guessMe,
                    GameType.redGreenFlag,
                  ])
                    ChoiceRow(
                      title: widget.gameName(g.wire),
                      detail: l10n.gameNowChoose,
                      onTap: c.busy ? null : () => c.enter(g),
                    ),
                ],
                GameNowState.searching => [
                  TwinninText.displayL(l10n.gameNowSearching(game)),
                  const SizedBox(height: Space.s2),
                  TwinninText.body(
                    l10n.gameNowSearchingBody,
                    ink: InkLevel.mid,
                  ),
                  const SizedBox(height: Space.s8),
                  Pill(
                    label: l10n.gameNowStop,
                    expand: true,
                    onPressed: c.leave,
                  ),
                ],
                GameNowState.found => [
                  Semantics(
                    liveRegion: true,
                    child: TwinninText.displayL(
                      l10n.gameNowFound(game, c.status.counterpartyName ?? ''),
                    ),
                  ),
                  const SizedBox(height: Space.s2),
                  TwinninText.body(l10n.gameNowFoundBody, ink: InkLevel.mid),
                  const SizedBox(height: Space.s8),
                  // EQUAL WEIGHT: declining is never the lesser choice, and is never attributed (PL-10).
                  Pill(
                    label: l10n.gameNowPlay,
                    expand: true,
                    onPressed: c.busy ? null : () => c.respond(accept: true),
                  ),
                  const SizedBox(height: Space.s4),
                  Pill(
                    label: l10n.gameNowNotThisTime,
                    expand: true,
                    onPressed: c.busy ? null : () => c.respond(accept: false),
                  ),
                ],
                GameNowState.decided => [
                  TwinninText.displayL(l10n.gameNowDecided),
                  const SizedBox(height: Space.s2),
                  TwinninText.body(l10n.gameNowDecidedBody, ink: InkLevel.mid),
                ],
                GameNowState.started => [
                  TwinninText.displayL(l10n.gameNowStarted),
                ],
                GameNowState.closed => [
                  TwinninText.displayL(l10n.gameNowClosed),
                  const SizedBox(height: Space.s2),
                  TwinninText.body(l10n.gameNowClosedBody, ink: InkLevel.mid),
                  const SizedBox(height: Space.s8),
                  Pill(
                    label: l10n.gameNowTryAgain,
                    expand: true,
                    onPressed: c.reset,
                  ),
                ],
                GameNowState.unavailable => [
                  TwinninText.displayL(l10n.gameNowUnavailable),
                  const SizedBox(height: Space.s2),
                  TwinninText.body(
                    l10n.gameNowUnavailableBody,
                    ink: InkLevel.mid,
                  ),
                  const SizedBox(height: Space.s8),
                  ChoiceRow(
                    title: l10n.gameNowInviteMatch,
                    detail: l10n.gameNowInviteMatchDetail,
                    onTap: widget.onBack,
                  ),
                  ChoiceRow(title: l10n.gameNowTryAgain, onTap: c.reset),
                ],
              },
              if (c.essentialsNeeded) ...[
                const SizedBox(height: Space.s6),
                Semantics(
                  key: const ValueKey('game-now-essentials'),
                  liveRegion: true,
                  child: TwinninText.title(l10n.essentialsGateTitle),
                ),
                const SizedBox(height: Space.s2),
                TwinninText.body(l10n.essentialsGateBody, ink: InkLevel.mid),
                if (widget.onCompleteProfile != null)
                  ChoiceRow(
                    title: l10n.essentialsGateAction,
                    onTap: widget.onCompleteProfile,
                  ),
              ] else if (c.failed) ...[
                const SizedBox(height: Space.s6),
                Semantics(
                  liveRegion: true,
                  child: TwinninText.body(
                    l10n.gameNowCheckFailed,
                    ink: InkLevel.mid,
                  ),
                ),
              ],
            ],
          ),
        ),
      );
    },
  );
}
