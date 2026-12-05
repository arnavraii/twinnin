/// Drives the M7 lifecycle from the client side.
///
///     invite -> accept -> session -> both ready -> round -> answer -> reveal
///             -> next round -> complete -> chemistry -> Keep Talking
///
/// **Every transition belongs to the server.** This controller sends an intent
/// and stores what comes back. It does not decide that a round exists, that a
/// reveal has happened, that two answers matched in a way that means anything, or
/// that a chemistry dimension may be rendered. Where it holds a value, that value
/// came from a response.
///
/// Two consequences worth naming, because they are easy to get wrong in a client:
///
/// * **It never asks for a prompt.** `games-round` takes a session id. The
///   controller cannot express a preference, so it cannot accidentally become the
///   thing that chooses.
/// * **It polls for the reveal rather than inferring it.** Having sent its own
///   answer tells it nothing about the other participant's. The server releases
///   the counterparty's key when both are committed, and not before.
library;

import 'package:flutter/foundation.dart';

import '../../domain/discovery.dart' show MatchSummary;
import '../../domain/game.dart';
import '../../domain/result.dart';
import 'answer_commit.dart';

enum PlayPhase {
  /// Nothing in flight: the lobby offers matches.
  idle,

  /// An invitation is out, or one is waiting to be accepted.
  inviting,

  /// A session exists; readiness and the first round are being established.
  resuming,

  /// A prompt is in hand and the stage is up.
  playing,

  /// The session is complete; the chemistry presentation and the Keep Talking
  /// decision follow.
  finished,
}

class PlayController extends ChangeNotifier {
  PlayController({required GameClient client}) : _client = client;

  final GameClient _client;

  /// The transport, for a surface that hosts this controller's session elsewhere (a call).
  GameClient get client => _client;

  /// In-call games (2026-11-26): when set, this controller follows ONE session — the one being played in the call —
  /// and ignores any other the person may have. Null in the Play tab, which shows the person's session.
  String? focusSessionId;

  PlayPhase _phase = PlayPhase.idle;
  PlayPhase get phase => _phase;

  ActiveSession? _session;
  ActiveSession? get session => _session;

  List<PendingInvitation> _invitations = const [];
  List<PendingInvitation> get invitations => _invitations;

  RoundPrompt? _prompt;
  RoundPrompt? get prompt => _prompt;

  List<ChemistryDimension> _chemistry = const [];
  List<ChemistryDimension> get chemistry => _chemistry;

  KeepTalkingOutcome? _keepTalking;
  KeepTalkingOutcome? get keepTalking => _keepTalking;

  bool _busy = false;
  bool get busy => _busy;

  PlayNotice? _notice;

  /// What the lobby should tell this player, as a TYPED notice — never a sentence. The Play tab turns
  /// it into localized copy (M11-D: these were English literals a French player saw in English).
  PlayNotice? get notice => _notice;

  /// The level the SERVER stored for this session. Never chosen here: comfort is
  /// a ceiling and every new pairing starts at Icebreaker (rule 15).
  IntensityLevel get level => _session?.level ?? IntensityLevel.icebreaker;

  String get counterpartyName => _session?.counterpartyName ?? '';
  String? get counterpartyId => _session?.counterpartyId;
  String? get sessionId => _session?.id;

  /// How many cards are still to come, for the deck's visible depth.
  ///
  /// A presentational count of rounds played, not a target: there is no round
  /// quota in the schema, and an on-screen "3 of 5" would be inventing one.
  int get remainingInDeck => (6 - (_session?.roundsPlayed ?? 0)).clamp(1, 6);

  Future<void> refresh() async {
    final res = await _client.state();
    switch (res) {
      case Ok(:final value):
        _invitations = value.invitations;
        final focus = focusSessionId;
        final matching = focus == null
            ? value.sessions
            : value.sessions.where((x) => x.id == focus).toList();
        _session = matching.isEmpty ? null : matching.first;
        if (_session != null && _phase == PlayPhase.idle) {
          _phase = PlayPhase.resuming;
        }
        if (_session == null && _phase == PlayPhase.resuming) {
          _phase = _invitations.isEmpty ? PlayPhase.idle : PlayPhase.inviting;
        }
      case Failure(:final failure):
        _notice = _noticeFor(failure);
    }
    notifyListeners();
  }

  /// The game the ACTIVE SESSION is playing, as the server recorded it.
  ///
  /// Read from the session rather than from what this client last invited: the
  /// invitation may have been the other participant's, and a renderer chosen
  /// from local memory would be the wrong one in exactly that case.
  GameType get game => GameType.values.firstWhere(
    (g) => g.wire == _session?.game,
    orElse: () => GameType.chemistryCards,
  );

  Future<void> invite(MatchSummary match, GameType game) async {
    await _guard(() async {
      final res = await _client.invite(matchId: match.id, game: game);
      switch (res) {
        case Ok():
          _phase = PlayPhase.inviting;
          _notice = null;
        case Failure(:final failure):
          _notice = _noticeFor(failure);
      }
      await refresh();
    });
  }

  Future<void> accept(PendingInvitation invitation) async {
    await _guard(() async {
      final res = await _client.respondToInvitation(
        invitationId: invitation.id,
        accept: true,
      );
      switch (res) {
        case Ok():
          _phase = PlayPhase.resuming;
          _notice = null;
        case Failure(:final failure):
          _notice = _noticeFor(failure);
      }
      await refresh();
      if (_session != null) await enter();
    });
  }

  /// Confirm readiness, then take whatever round the server gives us.
  ///
  /// A round is not constructed until **both** participants are ready, so a
  /// `participants_not_ready` refusal is the normal first answer rather than an
  /// error — the lobby says so and the participant waits.
  Future<void> enter() async {
    final s = _session;
    if (s == null) return;
    await _guard(() async {
      final ready = await _client.ready(sessionId: s.id);
      switch (ready) {
        case Ok(:final value):
          if (!value) {
            _notice = PlayNotice(
              PlayNoticeKind.waitingReady,
              s.counterpartyName,
            );
            await refresh();
            return;
          }
        case Failure(:final failure):
          _notice = _noticeFor(failure);
          return;
      }
      await _takeRound();
    });
  }

  Future<void> _takeRound() async {
    final s = _session;
    if (s == null) return;
    final res = await _client.round(sessionId: s.id);
    switch (res) {
      case Ok(:final value):
        _prompt = value;
        _phase = PlayPhase.playing;
        _notice = null;
      case Failure(:final failure):
        _prompt = null;
        // `no_servable_prompt` means the catalogue has nothing servable for
        // BOTH participants' locales — the round stops rather than serving one
        // of them something the other cannot read (rule 35). It is reported as
        // itself, not as a generic failure.
        _notice = failure.code == 'no_servable_prompt'
            ? const PlayNotice(PlayNoticeKind.noMoreCards)
            : failure.code == 'participants_not_ready'
            ? PlayNotice(PlayNoticeKind.waitingReady, s.counterpartyName)
            : _noticeFor(failure);
        if (failure.code == 'no_servable_prompt') await _complete();
    }
    notifyListeners();
  }

  /// Sends the chosen option KEY. Returns whether the server accepted it.
  ///
  /// Not a local commit: if the server refuses — a locked answer, an option that
  /// is not on the prompt it served — the renderer puts the card back rather than
  /// showing an answer that does not exist.
  Future<AnswerCommit> answer(String optionKey) async {
    final s = _session;
    final p = _prompt;
    if (s == null || p == null) return AnswerCommit.failed;
    final res = await _client.answer(
      sessionId: s.id,
      roundIndex: p.roundIndex,
      optionKey: optionKey,
    );
    switch (res) {
      case Ok(:final value):
        return value.accepted ? AnswerCommit.committed : AnswerCommit.refused;
      case Failure(:final failure):
        // The lobby notice is kept for the lobby's own failures. It is NOT the
        // report of this one: the player is on the stage, and a message on a
        // screen they are not looking at is not a message (rule 5 — every
        // surface carries its own error state).
        _notice = _noticeFor(failure);
        notifyListeners();
        return switch (failure.kind) {
          // An answer locks once committed, so this says the server already
          // holds an answer from them. Authoritative state, not an error to
          // show: the stage reconciles forward to waiting.
          FailureKind.rejected when failure.code == 'answer_locked' =>
            AnswerCommit.locked,
          // Reached, and refused on its own terms. Sending it again would be
          // refused again.
          FailureKind.rejected => AnswerCommit.refused,
          // Nothing authoritative is known. The same key, sent again, is the
          // recovery — and is idempotent if the first one did land.
          _ => AnswerCommit.failed,
        };
    }
  }

  /// Asks the server whether the reveal has been released. Returns null on a
  /// transient failure so the renderer keeps waiting rather than treating a
  /// dropped poll as "no answer".
  Future<Reveal?> pollReveal() async {
    final s = _session;
    final p = _prompt;
    if (s == null || p == null) return null;
    final res = await _client.reveal(sessionId: s.id, roundIndex: p.roundIndex);
    return res.valueOrNull;
  }

  /// PL-23. The caller's own escalation question, between rounds; null when they are not being asked.
  EscalationOffer? _escalation;
  EscalationOffer? get escalation => _escalation;

  /// After a reveal. If the SERVER is asking this person whether to go up a level (FDD 5.9), the question is
  /// shown first; otherwise the next round is taken. A failed check is treated as "not asked": the game goes on
  /// at the level the server holds, which is the safe reading of a consent question nobody answered.
  Future<void> nextRound() async {
    final s = _session;
    if (s != null) {
      final offer = await _client.escalation(sessionId: s.id);
      if (offer case Ok(value: final EscalationOffer o)) {
        _escalation = o;
        notifyListeners();
        return;
      }
    }
    await refresh();
    await _takeRound();
  }

  /// PL-24. Records the PRIVATE answer and goes straight on: there is no waiting, no pending state and no
  /// outcome screen (M4 §4, rule 29). Whether the level rose is learned by both people together, from the level
  /// the next round is served at.
  Future<void> decideEscalation({required bool raise}) async {
    final s = _session;
    final o = _escalation;
    _escalation = null;
    notifyListeners();
    if (s != null && o != null) {
      await _client.decideEscalation(
        sessionId: s.id,
        from: o.from,
        raise: raise,
      );
    }
    await refresh();
    await _takeRound();
  }

  Future<void> _complete() async {
    final s = _session;
    if (s == null) return;
    final res = await _client.complete(sessionId: s.id);
    if (res.isOk) {
      _phase = PlayPhase.finished;
      final chem = await _client.chemistry(sessionId: s.id);
      _chemistry = chem.valueOrNull ?? const [];
    }
    notifyListeners();
  }

  /// The private mutual-consent decision. The outcome is the SERVER's: `mutual`
  /// only when both said yes, and one indistinguishable `closed` otherwise.
  Future<void> decideKeepTalking({required bool keep}) async {
    final s = _session;
    if (s == null) return;
    _busy = true;
    notifyListeners();
    final res = await _client.keepTalking(sessionId: s.id, keep: keep);
    _busy = false;
    // The SERVER's one word. On a failure this stays null, which is "not
    // decided" and leaves the choice on screen — never defaulted to `closed`,
    // which would tell the person an outcome the server did not give.
    _keepTalking = res.valueOrNull;
    notifyListeners();
  }

  /// Leaves the session surface, including the outcome.
  ///
  /// The outcome is CLEARED here, so returning to Play does not show a stale
  /// result for a session that has ended. The decision itself is final on the
  /// server (rule 78) and clearing a local copy does not reopen it.
  Future<void> leave() async {
    _prompt = null;
    _keepTalking = null;
    _session = null;
    _chemistry = const [];
    _phase = PlayPhase.idle;
    notifyListeners();
    await refresh();
  }

  Future<void> _guard(Future<void> Function() action) async {
    if (_busy) return;
    _busy = true;
    notifyListeners();
    try {
      await action();
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  /// Opaque code in, typed notice out. Server prose never reaches a surface: it
  /// is unlocalised, and the backend keeps refusals indistinguishable on purpose —
  /// echoing a reason would undo that at the last step.
  PlayNotice _noticeFor(DomainFailure failure) =>
      PlayNotice(switch (failure.kind) {
        FailureKind.offline => PlayNoticeKind.offline,
        FailureKind.unauthenticated => PlayNoticeKind.signInAgain,
        FailureKind.rejected => switch (failure.code) {
          'already_in_progress' => PlayNoticeKind.alreadyInProgress,
          'pair_cannot_start_game' => PlayNoticeKind.cannotStart,
          'session_not_permitted' => PlayNoticeKind.sessionNotPermitted,
          'answer_locked' => PlayNoticeKind.answerLocked,
          _ => PlayNoticeKind.notAvailable,
        },
        FailureKind.unavailable => PlayNoticeKind.didNotWork,
      });
}

/// The lobby's notices. A kind, plus the other player's display name where the sentence names them.
enum PlayNoticeKind {
  waitingReady,
  noMoreCards,
  offline,
  signInAgain,
  alreadyInProgress,
  cannotStart,
  sessionNotPermitted,
  answerLocked,
  notAvailable,
  didNotWork,
}

class PlayNotice {
  const PlayNotice(this.kind, [this.name]);
  final PlayNoticeKind kind;
  final String? name;
}
