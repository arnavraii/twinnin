/// In-call games and round reactions (product owner decisions, 2026-11-26).
///
/// Both are thin clients over server state. Neither decides anything: whether a game may be offered, whose
/// invitation it is, which session the pair is playing and whether a round is revealed all come back from the
/// server, and the client renders them.
library;

import 'api_transport.dart';
import 'result.dart';

// ---------------------------------------------------------------- reactions (PL-22)

/// The four approved TEXT reactions. Keys on the wire; each reader sees them in their own language. No emoji
/// (rule 29), and none of them is negative (rules 24, 36).
enum RoundReaction {
  surprised('surprised'),
  seeYourPoint('see_your_point'),
  keepGoing('keep_going'),
  wasFun('was_fun');

  const RoundReaction(this.wire);
  final String wire;

  static RoundReaction? parse(Object? wire) {
    for (final r in values) {
      if (r.wire == wire) return r;
    }
    return null;
  }
}

class RoundReactions {
  const RoundReactions({this.mine, this.theirs});
  final RoundReaction? mine;
  final RoundReaction? theirs;
}

abstract class ReactionsClient {
  Future<Result<RoundReactions>> list({
    required String sessionId,
    required int roundIndex,
  });
  Future<Result<void>> send({
    required String sessionId,
    required int roundIndex,
    required RoundReaction reaction,
  });
}

class HttpReactionsClient implements ReactionsClient {
  HttpReactionsClient(this._api);
  final ApiTransport _api;

  @override
  Future<Result<RoundReactions>> list({
    required String sessionId,
    required int roundIndex,
  }) async =>
      (await _api.callFunction(
        'games-reactions',
        body: {
          'action': 'list',
          'session_id': sessionId,
          'round_index': roundIndex,
        },
      )).map(
        (j) => RoundReactions(
          mine: RoundReaction.parse(j['mine']),
          theirs: RoundReaction.parse(j['theirs']),
        ),
      );

  @override
  Future<Result<void>> send({
    required String sessionId,
    required int roundIndex,
    required RoundReaction reaction,
  }) async => (await _api.callFunction(
    'games-reactions',
    body: {
      'action': 'send',
      'session_id': sessionId,
      'round_index': roundIndex,
      'reaction': reaction.wire,
    },
  )).map((_) {});
}

// ---------------------------------------------------------------- in-call games

class CallGameInvitation {
  const CallGameInvitation({
    required this.id,
    required this.game,
    required this.mine,
  });
  final String id;
  final String game;

  /// True when the caller sent it; false when it is theirs to answer.
  final bool mine;
}

class CallGameState {
  const CallGameState({
    required this.available,
    this.invitation,
    this.sessionId,
    this.sessionGame,
  });

  static const none = CallGameState(available: false);

  /// Whether a game may be offered now. One false for every refusal (rule 64).
  final bool available;
  final CallGameInvitation? invitation;
  final String? sessionId;
  final String? sessionGame;

  factory CallGameState.fromJson(Map<String, dynamic> j) {
    final inv = j['invitation'];
    final s = j['session'];
    return CallGameState(
      available: j['available'] == true,
      invitation: inv is Map<String, dynamic> && inv['id'] is String
          ? CallGameInvitation(
              id: inv['id'] as String,
              game: (inv['game_type'] as String?) ?? '',
              mine: inv['mine'] == true,
            )
          : null,
      sessionId: s is Map<String, dynamic> ? s['id'] as String? : null,
      sessionGame: s is Map<String, dynamic> ? s['game_type'] as String? : null,
    );
  }
}

abstract class CallGameClient {
  Future<Result<CallGameState>> state(String callId);
  Future<Result<void>> invite({
    required String callId,
    required String gameWire,
  });
}

class HttpCallGameClient implements CallGameClient {
  HttpCallGameClient(this._api);
  final ApiTransport _api;

  @override
  Future<Result<CallGameState>> state(String callId) async =>
      (await _api.callFunction(
        'calls-game',
        body: {'action': 'state', 'call_id': callId},
      )).map(CallGameState.fromJson);

  @override
  Future<Result<void>> invite({
    required String callId,
    required String gameWire,
  }) async => (await _api.callFunction(
    'calls-game',
    body: {'action': 'invite', 'call_id': callId, 'game_type': gameWire},
  )).map((_) {});
}
