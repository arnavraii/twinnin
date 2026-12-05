/// Voice and video calls (M8-D).
///
/// Nothing in this file decides anything, and for calls that matters more than
/// anywhere else in the client — because the client is holding a live media
/// session and is therefore the one component that could "know better" than the
/// server:
///
/// * **Whether a call is connected is [CallStatus.state], which is the
///   server's answer** (rule 6). A controller that marked a call connected
///   because its own media track arrived would show a call in progress after a
///   block had taken it down — the provider has no idea what a TWINNIN block is,
///   so the media session says nothing about whether the call is permitted.
/// * **Whether a call may start at all is the server's**, via an active
///   connection + a persistent conversation + both participants
///   interaction-eligible. The client has no parameter that could assert any of
///   the three.
/// * **The refusal is one word.** `unavailable` already collapses a blocked pair
///   with an ineligible counterparty server-side, and the client never widens
///   it: a caller who learned which would have learned they were blocked.
/// * **The join credential is not configuration.** [JoinGrant] arrives per call,
///   scoped to one room and one participant, and expires in minutes. There is no
///   provider key in this bundle and no code here that could hold one.
library;

import 'result.dart';

/// Voice or video. Separate entry points, because answering with video is a
/// decision and not a setting to discover mid-ring.
enum CallMedium {
  voice,
  video;

  String get wire => name;

  static CallMedium fromKey(String? key) =>
      key == 'video' ? CallMedium.video : CallMedium.voice;
}

/// The lifecycle, as the server reports it.
enum CallState {
  ringing,
  connected,
  ended;

  static CallState fromKey(String? key) => switch (key) {
    'ringing' => CallState.ringing,
    'connected' => CallState.connected,
    _ => CallState.ended,
  };
}

/// Why a call is over.
///
/// `unavailable` is the COLLAPSED reason and covers a block in either direction
/// and a loss of eligibility on either side. The surface renders it as a single
/// neutral sentence and never tries to say more — which of them acted is the one
/// thing a block must not disclose.
enum CallEndReason {
  completed,
  declined,
  cancelled,
  missed,
  unavailable,
  unknown;

  static CallEndReason fromKey(String? key) => switch (key) {
    'completed' => CallEndReason.completed,
    'declined' => CallEndReason.declined,
    'cancelled' => CallEndReason.cancelled,
    'missed' => CallEndReason.missed,
    'unavailable' => CallEndReason.unavailable,
    _ => CallEndReason.unknown,
  };
}

/// How to join one call.
///
/// Short-lived by design. [expiresIn] is the reason `calls-token` exists: a call
/// that outlasts the grant, or a client that loses its network and comes back,
/// asks for another one — and asking re-runs every server-side check, so a block
/// placed mid-call stops the next reconnect.
class JoinGrant {
  const JoinGrant({
    required this.url,
    required this.token,
    required this.expiresIn,
    required this.e2eeKey,
  });

  /// The provider's signalling endpoint. Configuration, not a secret.
  final String url;

  /// A JWT scoped to ONE room and ONE participant. Never logged, never stored,
  /// never written to analytics or an error report.
  final String token;

  final Duration expiresIn;

  /// The shared media key. Both participants receive the same one; the provider
  /// never does, which is what makes the media end-to-end encrypted against it.
  ///
  /// Null is not "encryption off by preference" — it means the server did not
  /// supply one, and the controller treats that as a call it cannot protect.
  final String? e2eeKey;

  factory JoinGrant.fromJson(Map<String, dynamic> json) => JoinGrant(
    url: json['url'] as String? ?? '',
    token: json['token'] as String? ?? '',
    expiresIn: Duration(seconds: (json['expires_in'] as num?)?.toInt() ?? 300),
    e2eeKey: json['e2ee_key'] as String?,
  );
}

/// What placing or answering a call produced.
class CallHandle {
  const CallHandle({
    required this.callId,
    required this.state,
    required this.medium,
    required this.isInitiator,
    required this.join,
    this.counterpartyId,
    this.ringExpiresAt,
    this.reused = false,
  });

  final String callId;
  final CallState state;
  final CallMedium medium;
  final bool isInitiator;
  final JoinGrant join;
  final String? counterpartyId;
  final DateTime? ringExpiresAt;

  /// The server returned a call that was ALREADY in flight. Either this was a
  /// double tap, or the counterparty tapped first — and in the second case
  /// [isInitiator] is false and the surface shows the incoming screen rather
  /// than the outgoing one. Two simultaneous taps must produce one call.
  final bool reused;

  factory CallHandle.fromJson(Map<String, dynamic> json) => CallHandle(
    callId: json['call_id'] as String,
    state: CallState.fromKey(json['state'] as String?),
    medium: CallMedium.fromKey(json['medium'] as String?),
    // Absent on the accept response, where the answerer is never the initiator.
    isInitiator: json['is_initiator'] == true,
    join: JoinGrant.fromJson(
      (json['join'] as Map<String, dynamic>?) ?? const <String, dynamic>{},
    ),
    counterpartyId: json['counterparty_id'] as String?,
    ringExpiresAt: DateTime.tryParse(
      json['ring_expires_at'] as String? ?? '',
    )?.toLocal(),
    reused: json['reused'] == true,
  );
}

/// A call ringing for this user, from the poll.
class IncomingCall {
  const IncomingCall({
    required this.callId,
    required this.connectionId,
    required this.conversationId,
    required this.medium,
    required this.counterpartyId,
    required this.displayName,
    this.ringExpiresAt,
  });

  final String callId;
  final String connectionId;
  final String conversationId;
  final CallMedium medium;
  final String counterpartyId;
  final String displayName;
  final DateTime? ringExpiresAt;

  factory IncomingCall.fromJson(Map<String, dynamic> json) => IncomingCall(
    callId: json['call_id'] as String,
    connectionId: json['connection_id'] as String? ?? '',
    conversationId: json['conversation_id'] as String? ?? '',
    medium: CallMedium.fromKey(json['medium'] as String?),
    counterpartyId: json['counterparty_id'] as String? ?? '',
    displayName: json['counterparty_name'] as String? ?? '',
    ringExpiresAt: DateTime.tryParse(
      json['ring_expires_at'] as String? ?? '',
    )?.toLocal(),
  );
}

/// The authoritative state of a call, polled while one is in progress.
///
/// This is the path that carries a block to the other participant's screen: the
/// domain layer ends a live call inside the block's transaction, and both
/// clients learn about it here, within one poll interval. It is also why the
/// client never infers `connected` from its own media state.
class CallStatus {
  const CallStatus({
    required this.callId,
    required this.state,
    required this.medium,
    required this.isInitiator,
    this.endReason = CallEndReason.unknown,
    this.displayName,
    this.counterpartyId,
    this.connectedAt,
    this.endedAt,
  });

  final String callId;
  final CallState state;
  final CallMedium medium;
  final bool isInitiator;
  final CallEndReason endReason;
  final String? displayName;
  final String? counterpartyId;
  final DateTime? connectedAt;
  final DateTime? endedAt;

  bool get isOver => state == CallState.ended;

  factory CallStatus.fromJson(Map<String, dynamic> json) => CallStatus(
    callId: json['call_id'] as String,
    state: CallState.fromKey(json['state'] as String?),
    medium: CallMedium.fromKey(json['medium'] as String?),
    isInitiator: json['is_initiator'] == true,
    endReason: CallEndReason.fromKey(json['end_reason'] as String?),
    displayName: json['counterparty_name'] as String?,
    counterpartyId: json['counterparty_id'] as String?,
    connectedAt: DateTime.tryParse(
      json['connected_at'] as String? ?? '',
    )?.toLocal(),
    endedAt: DateTime.tryParse(json['ended_at'] as String? ?? '')?.toLocal(),
  );
}

/// The calling half of the domain boundary.
///
/// Six calls, one per server-side transition, and deliberately no "join" —
/// joining is what the media layer does with a [JoinGrant], and separating the
/// two is what keeps the provider out of the decision.
abstract interface class CallsClient {
  Future<Result<CallHandle>> start({
    required String connectionId,
    required CallMedium medium,
  });

  /// Polled. There is no push (C17 X5 is open), so a ring has to be asked for.
  Future<Result<IncomingCall?>> incoming();

  Future<Result<CallHandle>> accept({required String callId});

  /// [decline] is a statement of intent. The server derives the actual outcome
  /// from the state and the actor, so a client cannot record a decline against a
  /// call it placed itself.
  Future<Result<CallStatus>> end({
    required String callId,
    bool decline = false,
  });

  Future<Result<CallStatus>> status({required String callId});

  /// A fresh grant for a call already in progress. Not a refresh: nothing about
  /// the old token is presented or trusted, and every server-side check runs
  /// again.
  Future<Result<JoinGrant>> token({required String callId});
}
