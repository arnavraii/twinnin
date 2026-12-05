/// The game domain — the client half of the M7 lifecycle.
///
/// **Every state here was decided by the server** (rule 6). The client holds no
/// opinion about which prompt comes next, whether a reveal has happened, whether
/// two answers matched in a way that means anything, or whether a chemistry
/// dimension may be shown. It asks, and it renders the answer.
///
/// Three things are deliberately absent from this file, and their absence is the
/// design rather than an omission:
///
/// * **No prompt selection.** [GameClient.round] sends a session id. There is no
///   field for a source, a version or a preference, so "the client never chooses
///   its own prompt" is a property of the call rather than a rule somebody has to
///   remember.
/// * **No scoring.** [answer] carries an option key and nothing else. No weight,
///   no dimension, no presentation.
/// * **No match verdict.** [Reveal] reports two option keys. Whether they are the
///   same is a question the renderer asks of two strings it was given; it is not
///   a field the server sends, because for a preference game there is no correct
///   answer and nothing is being graded (rule 24).
library;

import 'api_transport.dart';
import 'discovery.dart';
import 'result.dart';

/// The intensity level a session is played at.
///
/// Re-exported rather than redefined: discovery already models it, a second
/// enum with the same wire values would be two sources of truth, and the level a
/// game is played at IS the level the pair's ceiling was computed against.
///
/// Carried by light, pool radius and vignette — never by a badge or a bar
/// (D-M2-16) — and it also has a text label, because colour and radius alone
/// would leave a screen-reader user without it.
export 'discovery.dart' show IntensityLevel;

/// The five MVP games. The enum exists so a game type cannot be a loose string
/// at a call site, and the wire names match `app.game_type` exactly.
enum GameType {
  chemistryCards('chemistry_cards'),
  wouldYouRather('would_you_rather'),
  whoIsMoreLikely('who_is_more_likely'),
  guessMe('guess_me'),
  redGreenFlag('red_green_flag');

  const GameType(this.wire);

  final String wire;
}

class GameInvitation {
  const GameInvitation({required this.id});

  final String id;
}

class GameSession {
  const GameSession({required this.id, required this.status});

  final String id;

  /// `accepted` from the respond call; the session's own status thereafter.
  final String status;
}

/// One option on a prompt, as this participant's locale renders it.
///
/// The KEY is the answer and the LABEL is only how it was said. Two participants
/// in different locales see different labels for the same key, which is what lets
/// their answers be compared at all (D-M4-15).
class PromptOption {
  const PromptOption({required this.key, required this.label});

  final String key;
  final String label;
}

/// This participant's role in a round that HAS a subject.
///
/// Guess Me is the only game with one (M7 · G3 decision 1): one participant is
/// the round's **subject** and answers truthfully for themselves, the other is
/// the **predictor** and answers with what they think the subject said. Both
/// send an ordinary option key; the role is what the key MEANS.
///
/// **The server assigns it and the client only ever reads it.** There is no
/// request field that carries a role, so "the client never chooses who is the
/// subject" is a property of the call rather than a rule to remember. The role
/// itself is not private — both participants know whose round it is; that is
/// the game.
enum RoundRole {
  subject('subject'),
  predictor('predictor');

  const RoundRole(this.wire);

  final String wire;

  /// Null for a symmetric game, and null for a value this client does not
  /// know: an unrecognised role must never be read as one of the two.
  static RoundRole? fromWire(Object? value) {
    for (final role in RoundRole.values) {
      if (role.wire == value) return role;
    }
    return null;
  }
}

class RoundPrompt {
  const RoundPrompt({
    required this.roundIndex,
    required this.sourceId,
    required this.sourceVersion,
    required this.locale,
    required this.promptText,
    required this.options,
    this.role,
  });

  final int roundIndex;
  final String sourceId;
  final int sourceVersion;

  /// The locale actually served. Rendered, not requested: if the caller's locale
  /// had no reviewed rendering the server serves nothing at all rather than
  /// falling back to the other participant's language (rule 35).
  final String locale;
  final String promptText;
  final List<PromptOption> options;

  /// This participant's role in the round, or null for a symmetric game.
  /// Server-assigned and stable for the life of the round: a retry or a resume
  /// returns the same value.
  final RoundRole? role;
}

class AnswerOutcome {
  const AnswerOutcome({required this.accepted, required this.revealed});

  final bool accepted;

  /// Both answers are committed. The server decided this; the client never infers
  /// it from having sent its own.
  final bool revealed;
}

/// The reveal, with the counterparty's key absent until the server releases it.
///
/// The shape is identical before and after, which is why [otherOptionKey] is
/// nullable rather than the field being missing: a response that changed shape on
/// reveal would make the shape itself the disclosure.
class Reveal {
  const Reveal({
    required this.revealed,
    required this.ownOptionKey,
    required this.otherOptionKey,
    this.role,
  });

  final bool revealed;
  final String? ownOptionKey;
  final String? otherOptionKey;

  /// This participant's role in the round, or null for a symmetric game. Sent
  /// before and after the reveal alike, so its presence discloses nothing.
  final RoundRole? role;

  /// The subject's truthful answer, in a round that has a subject.
  ///
  /// Null for the PREDICTOR until the server releases it — which is the
  /// privacy rule expressed as a type: there is nothing here to read early.
  String? get subjectKey => switch (role) {
    RoundRole.subject => ownOptionKey,
    RoundRole.predictor => otherOptionKey,
    null => null,
  };

  /// The predictor's prediction of the subject. Null for the SUBJECT until the
  /// server releases it, for the same reason.
  String? get predictionKey => switch (role) {
    RoundRole.subject => otherOptionKey,
    RoundRole.predictor => ownOptionKey,
    null => null,
  };

  /// Whether the two answers agree — computed here, from two strings the server
  /// gave us, and only once a reveal has happened.
  ///
  /// Not a field on the wire, and not a verdict: a match is one of two equally
  /// valid outcomes, and the only thing that varies is which choreography plays
  /// (rule 24). Null before reveal, because the question has no answer yet.
  ///
  /// **It takes the game, and the reason is Who Is More Likely.** For four of
  /// the five, both participants choose from the same shared options, so
  /// agreement is key equality. Who Is More Likely's options are the two
  /// PEOPLE, and CR-035's successor decision stores them as the relative keys
  /// `self` and `counterparty` — relative to whoever answered. So:
  ///
  /// | Alice | Bob | they both named | agree? | keys equal? |
  /// |---|---|---|---|---|
  /// | `self` | `counterparty` | Alice | **yes** | no |
  /// | `counterparty` | `self` | Bob | **yes** | no |
  /// | `self` | `self` | each other's opposite | no | yes |
  /// | `counterparty` | `counterparty` | each other | no | yes |
  ///
  /// Agreement is **key inequality** for that game, exactly inverted. A getter
  /// could be called without the game and would then be wrong in the most
  /// damaging possible way — celebrating disagreement, levelling the beam on
  /// agreement, and telling a screen-reader user the opposite of what happened.
  /// So the game is required, and there is no second way to ask.
  ///
  /// **Guess Me is role-aware** (M7 · G3 decision 2). Its agreement is
  /// *prediction key == the subject's truthful key*, which is the same
  /// arithmetic as equality and a different statement: "the prediction was
  /// accurate", defined only when the round has a subject. So a Guess Me
  /// reveal with **no role has no agreement** — it returns null rather than
  /// quietly falling back to pair-preference equality, because a renderer that
  /// celebrated "you both chose the same" on a round nobody was the subject of
  /// would be describing a different game. The result is the same for both
  /// participants: who is the subject changes whose key is the truth, never
  /// what agreement means.
  bool? agreedIn(GameType game) {
    if (!revealed || ownOptionKey == null || otherOptionKey == null) {
      return null;
    }
    if (game == GameType.guessMe) {
      if (role == null) return null;
      return predictionKey == subjectKey;
    }
    final equal = ownOptionKey == otherOptionKey;
    return game == GameType.whoIsMoreLikely ? !equal : equal;
  }
}

class SessionOutcome {
  const SessionOutcome({required this.status, required this.roundsPlayed});

  final String status;
  final int roundsPlayed;
}

/// What the server permits to be rendered for one chemistry dimension.
///
/// `presentation` is the only field the client may branch on (rule 77). The
/// evidence counts that produced it are deliberately not sent, because a client
/// holding them would eventually compute its own eligibility from them.
class ChemistryDimension {
  const ChemistryDimension({
    required this.code,
    required this.labelKey,
    required this.presentation,
    required this.unavailableReason,
    required this.band,
    required this.basisStated,
    required this.basisRounds,
  });

  final String code;
  final String labelKey;

  /// `unavailable` · `qualitative` · `numeric`.
  final String presentation;

  /// `insufficient_evidence` · `no_approved_rule` · `no_approved_bands`.
  ///
  /// **No relevant evidence is not zero compatibility**, and the reason is how
  /// the two stay distinguishable in the copy.
  final String? unavailableReason;

  final int? band;
  final bool basisStated;
  final int? basisRounds;

  bool get isUnavailable => presentation == 'unavailable';
}

/// The private mutual-consent decision after a session (PL-27).
///
/// Two values, and `closed` covers four realities: they declined, both declined,
/// I declined, and they have not decided yet. The client cannot tell them apart
/// because the server does not tell it — the length of a wait on a private
/// decision is the answer (rule 29).
/// PL-23/24 (FDD 5.9). What the SERVER says about the caller's OWN escalation question. It never depends on the
/// other participant's decision: their yes, their no and their silence all look identical from here (TDD E2).
class EscalationOffer {
  const EscalationOffer({required this.from, required this.to});

  final IntensityLevel from;
  final IntensityLevel to;
}

enum KeepTalkingOutcome {
  mutual,
  closed;

  static KeepTalkingOutcome fromWire(String? value) =>
      value == 'mutual' ? KeepTalkingOutcome.mutual : KeepTalkingOutcome.closed;
}

/// A pending invitation, as this participant sees it.
class PendingInvitation {
  const PendingInvitation({
    required this.id,
    required this.game,
    required this.isInvitee,
    required this.counterpartyName,
  });

  final String id;
  final String game;

  /// Which side of the invitation this participant is on. The inviter cannot
  /// accept their own (0027), so the client offers the right control rather than
  /// inferring it from a timestamp.
  final bool isInvitee;
  final String counterpartyName;
}

/// An active session, enough of it to resume.
///
/// No readiness or decision timestamps, and nothing about the counterparty's
/// answer: both would be the material a progress indicator is built from.
class ActiveSession {
  const ActiveSession({
    required this.id,
    required this.game,
    required this.level,
    required this.bothReady,
    required this.counterpartyName,
    required this.roundsPlayed,
    this.counterpartyId,
  });

  final String id;
  final String game;
  final IntensityLevel level;
  final bool bothReady;
  final String counterpartyName;
  final int roundsPlayed;

  /// FDD 5.8: whom report and block act on from the game room. Null from an older server.
  final String? counterpartyId;
}

class PlayState {
  const PlayState({required this.invitations, required this.sessions});

  final List<PendingInvitation> invitations;
  final List<ActiveSession> sessions;
}

abstract interface class GameClient {
  /// What this participant can currently do. The only way an invitee learns its
  /// invitation id, and the only way a returning participant finds the session
  /// it is already in.
  Future<Result<PlayState>> state();

  Future<Result<GameInvitation>> invite({
    required String matchId,
    required GameType game,
  });

  Future<Result<GameSession>> respondToInvitation({
    required String invitationId,
    required bool accept,
  });

  /// Returns whether BOTH are ready. Never the other participant's timestamp:
  /// who arrived first is not information either player needs, and it is the
  /// material a progress indicator would be built from.
  Future<Result<bool>> ready({required String sessionId});

  /// The current round, in the caller's own locale.
  ///
  /// Idempotent server-side: the second participant receives the round the first
  /// one opened rather than a new one.
  Future<Result<RoundPrompt>> round({required String sessionId});

  Future<Result<AnswerOutcome>> answer({
    required String sessionId,
    required int roundIndex,
    required String optionKey,
  });

  Future<Result<Reveal>> reveal({
    required String sessionId,
    required int roundIndex,
  });

  Future<Result<SessionOutcome>> complete({required String sessionId});

  Future<Result<List<ChemistryDimension>>> chemistry({
    required String sessionId,
  });

  Future<Result<KeepTalkingOutcome>> keepTalking({
    required String sessionId,
    required bool keep,
  });

  /// The caller's own escalation question, or null when they are not being asked.
  Future<Result<EscalationOffer?>> escalation({required String sessionId});

  /// Records the caller's PRIVATE, final answer. The result says only that it was recorded: never whether the
  /// level rose, which the next round's level shows to both people at once.
  Future<Result<void>> decideEscalation({
    required String sessionId,
    required IntensityLevel from,
    required bool raise,
  });
}

class HttpGameClient implements GameClient {
  const HttpGameClient(this._transport);

  final ApiTransport _transport;

  @override
  Future<Result<PlayState>> state() async {
    final res = await _transport.callFunction('games-state', body: const {});
    return res.map(
      (json) => PlayState(
        invitations: [
          for (final i in (json['invitations'] as List<dynamic>? ?? const []))
            PendingInvitation(
              id: (i as Map<String, dynamic>)['id'] as String,
              game: i['game_type'] as String,
              isInvitee: i['is_invitee'] == true,
              counterpartyName: (i['counterparty_name'] as String?) ?? '',
            ),
        ],
        sessions: [
          for (final x in (json['sessions'] as List<dynamic>? ?? const []))
            ActiveSession(
              id: (x as Map<String, dynamic>)['id'] as String,
              game: x['game_type'] as String,
              level: IntensityLevel.parse(x['intensity_level'] as String?),
              bothReady: x['both_ready'] == true,
              counterpartyName: (x['counterparty_name'] as String?) ?? '',
              roundsPlayed: (x['rounds_played'] as int?) ?? 0,
              counterpartyId: x['counterparty_id'] as String?,
            ),
        ],
      ),
    );
  }

  @override
  Future<Result<GameInvitation>> invite({
    required String matchId,
    required GameType game,
  }) async {
    final res = await _transport.callFunction(
      'games-invite',
      body: {'match_id': matchId, 'game_type': game.wire},
    );
    return res.map(
      (json) => GameInvitation(id: json['invitation_id'] as String),
    );
  }

  @override
  Future<Result<GameSession>> respondToInvitation({
    required String invitationId,
    required bool accept,
  }) async {
    final res = await _transport.callFunction(
      'games-invitation-respond',
      body: {'invitation_id': invitationId, 'accept': accept},
    );
    return res.map(
      (json) => GameSession(
        id: (json['session_id'] as String?) ?? '',
        status: (json['status'] as String?) ?? 'unknown',
      ),
    );
  }

  @override
  Future<Result<bool>> ready({required String sessionId}) async {
    final res = await _transport.callFunction(
      'games-ready',
      body: {'session_id': sessionId},
    );
    return res.map((json) => json['both_ready'] == true);
  }

  @override
  Future<Result<RoundPrompt>> round({required String sessionId}) async {
    final res = await _transport.callFunction(
      'games-round',
      body: {'session_id': sessionId},
    );
    return res.map(
      (json) => RoundPrompt(
        roundIndex: json['round_index'] as int,
        sourceId: json['source_id'] as String,
        sourceVersion: json['source_version'] as int,
        locale: json['locale'] as String,
        promptText: json['prompt_text'] as String,
        options: [
          for (final o in (json['options'] as List<dynamic>? ?? const []))
            PromptOption(
              key: (o as Map<String, dynamic>)['option_key'] as String,
              label: o['label'] as String,
            ),
        ],
        role: RoundRole.fromWire(json['role']),
      ),
    );
  }

  @override
  Future<Result<AnswerOutcome>> answer({
    required String sessionId,
    required int roundIndex,
    required String optionKey,
  }) async {
    final res = await _transport.callFunction(
      'games-answer',
      body: {
        'session_id': sessionId,
        'round_index': roundIndex,
        'option_key': optionKey,
      },
    );
    return res.map(
      (json) => AnswerOutcome(
        accepted: json['accepted'] == true,
        revealed: json['revealed'] == true,
      ),
    );
  }

  @override
  Future<Result<Reveal>> reveal({
    required String sessionId,
    required int roundIndex,
  }) async {
    final res = await _transport.callFunction(
      'games-reveal',
      body: {'session_id': sessionId, 'round_index': roundIndex},
    );
    return res.map(
      (json) => Reveal(
        revealed: json['revealed'] == true,
        ownOptionKey: json['own_option_key'] as String?,
        otherOptionKey: json['other_option_key'] as String?,
        role: RoundRole.fromWire(json['role']),
      ),
    );
  }

  @override
  Future<Result<SessionOutcome>> complete({required String sessionId}) async {
    final res = await _transport.callFunction(
      'games-complete',
      body: {'session_id': sessionId},
    );
    return res.map(
      (json) => SessionOutcome(
        status: (json['status'] as String?) ?? 'unknown',
        roundsPlayed: (json['rounds_played'] as int?) ?? 0,
      ),
    );
  }

  @override
  Future<Result<List<ChemistryDimension>>> chemistry({
    required String sessionId,
  }) async {
    final res = await _transport.callFunction(
      'chemistry-summary',
      body: {'session_id': sessionId},
    );
    return res.map(
      (json) => [
        for (final d in (json['dimensions'] as List<dynamic>? ?? const []))
          ChemistryDimension(
            code: (d as Map<String, dynamic>)['dimension_code'] as String,
            labelKey: d['label_key'] as String,
            presentation: d['presentation'] as String,
            unavailableReason: d['unavailable_reason'] as String?,
            band: d['band'] as int?,
            basisStated: d['basis_stated'] == true,
            basisRounds: d['basis_rounds'] as int?,
          ),
      ],
    );
  }

  @override
  Future<Result<KeepTalkingOutcome>> keepTalking({
    required String sessionId,
    required bool keep,
  }) async {
    final res = await _transport.callFunction(
      'games-keep-talking',
      body: {'session_id': sessionId, 'keep': keep},
    );
    return res.map(
      (json) => KeepTalkingOutcome.fromWire(json['outcome'] as String?),
    );
  }

  @override
  Future<Result<EscalationOffer?>> escalation({
    required String sessionId,
  }) async {
    final res = await _transport.callFunction(
      'games-escalation',
      body: {'session_id': sessionId, 'action': 'state'},
    );
    return res.map(
      (json) => json['offered'] == true
          ? EscalationOffer(
              from: IntensityLevel.parse(json['from_level'] as String?),
              to: IntensityLevel.parse(json['to_level'] as String?),
            )
          : null,
    );
  }

  @override
  Future<Result<void>> decideEscalation({
    required String sessionId,
    required IntensityLevel from,
    required bool raise,
  }) async {
    final res = await _transport.callFunction(
      'games-escalation',
      body: {
        'session_id': sessionId,
        'action': 'decide',
        'from_level': from.wire,
        'raise': raise,
      },
    );
    return res.map((_) {});
  }
}

/// The offline build's game client: every call reports `unavailable`.
///
/// There is deliberately **no fixture that simulates a game.** A fixture could
/// show the renderer but could not show that the authoritative path works, and
/// the second is the whole point of the checkpoint — a convincing fake would make
/// the one thing worth proving unprovable. So the offline build says so plainly
/// and the lobby renders its unavailable state.
class UnavailableGameClient implements GameClient {
  const UnavailableGameClient();

  Result<T> _no<T>() => Result.failure(
    const DomainFailure(kind: FailureKind.unavailable, code: 'offline_build'),
  );

  @override
  Future<Result<PlayState>> state() async => _no();

  @override
  Future<Result<GameInvitation>> invite({
    required String matchId,
    required GameType game,
  }) async => _no();

  @override
  Future<Result<GameSession>> respondToInvitation({
    required String invitationId,
    required bool accept,
  }) async => _no();

  @override
  Future<Result<bool>> ready({required String sessionId}) async => _no();

  @override
  Future<Result<RoundPrompt>> round({required String sessionId}) async => _no();

  @override
  Future<Result<AnswerOutcome>> answer({
    required String sessionId,
    required int roundIndex,
    required String optionKey,
  }) async => _no();

  @override
  Future<Result<Reveal>> reveal({
    required String sessionId,
    required int roundIndex,
  }) async => _no();

  @override
  Future<Result<SessionOutcome>> complete({required String sessionId}) async =>
      _no();

  @override
  Future<Result<List<ChemistryDimension>>> chemistry({
    required String sessionId,
  }) async => _no();

  @override
  Future<Result<KeepTalkingOutcome>> keepTalking({
    required String sessionId,
    required bool keep,
  }) async => _no();

  @override
  Future<Result<EscalationOffer?>> escalation({
    required String sessionId,
  }) async => _no();

  @override
  Future<Result<void>> decideEscalation({
    required String sessionId,
    required IntensityLevel from,
    required bool raise,
  }) async => _no();
}
