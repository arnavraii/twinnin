/// Connections and the two safety controls (M8-A).
///
/// A connection is **not** a match (CN-03). A match grants play; a connection
/// grants the persistent conversation, and later calls and date plans. They are
/// separate requests because they are separate capabilities, and a client that
/// inferred one from the other would be wrong the first time the server changed
/// its mind about either.
///
/// Nothing here decides anything. A connection exists because the server created
/// one on an authoritative mutual outcome; whether a call is permitted is the
/// server's answer, never computed from the fields below (rule 6).
library;

import 'result.dart';

/// One live connection, summarised for the list.
///
/// **No distance.** A connection is a relationship with someone already known,
/// and the server does not serve a band here — so there is no field to render
/// and none to invent (rule 43).
class ConnectionSummary {
  const ConnectionSummary({
    required this.id,
    required this.counterpartyId,
    required this.displayName,
    required this.connectedAt,
    this.conversationId,
    this.carriedLevel,
    this.originGameType,
    this.callsAvailable = true,
  });

  final String id;
  final String counterpartyId;
  final String displayName;
  final DateTime connectedAt;

  /// The persistent conversation. Chat itself is M8-B; this is the id the
  /// conversation surface will open, and it is carried now so that the surface
  /// does not have to re-derive which conversation belongs to a connection.
  final String? conversationId;

  /// The level carried from the originating session (FDD C3). It drives the
  /// quiet context line, never game chrome (rule 32).
  final String? carriedLevel;
  final String? originGameType;

  /// R-1 (M11-G decision 4). Whether calls are offered AT ALL in this environment — the server's word, read from
  /// `connections-list`. The call action is absent when false; the server refuses a call start regardless.
  /// Defaults to true only for locally constructed fixtures; over HTTP an absent field reads as false (fail closed).
  final bool callsAvailable;

  factory ConnectionSummary.fromJson(
    Map<String, dynamic> json, {
    bool callsAvailable = false,
  }) => ConnectionSummary(
    id: json['id'] as String,
    counterpartyId: json['counterparty_id'] as String? ?? '',
    displayName: json['display_name'] as String? ?? '',
    connectedAt:
        DateTime.tryParse(json['connected_at'] as String? ?? '') ??
        DateTime.now(),
    conversationId: json['conversation_id'] as String?,
    carriedLevel: json['carried_level'] as String?,
    originGameType: json['origin_game_type'] as String?,
    callsAvailable: callsAvailable,
  );
}

/// The report reasons, as stable keys.
///
/// The wire value is the key, never the rendered label: a translation change
/// must not alter what was reported (the discipline of rule 35). The label is
/// looked up per locale at render time.
enum ReportReason {
  harassment,
  inappropriateContent,
  fakeOrImpersonation,
  underage,
  spamOrScam,
  offPlatformPressure,
  safetyConcern,
  other;

  String get key => switch (this) {
    ReportReason.harassment => 'harassment',
    ReportReason.inappropriateContent => 'inappropriate_content',
    ReportReason.fakeOrImpersonation => 'fake_or_impersonation',
    ReportReason.underage => 'underage',
    ReportReason.spamOrScam => 'spam_or_scam',
    ReportReason.offPlatformPressure => 'off_platform_pressure',
    ReportReason.safetyConcern => 'safety_concern',
    ReportReason.other => 'other',
  };
}

/// What a block changed for the CALLER. Never a fact about the other person.
class BlockOutcome {
  const BlockOutcome({required this.connectionEnded, required this.matchEnded});

  final bool connectionEnded;
  final bool matchEnded;

  factory BlockOutcome.fromJson(Map<String, dynamic> json) => BlockOutcome(
    connectionEnded: json['connection_ended'] == true,
    matchEnded: json['match_ended'] == true,
  );
}

/// The connection and safety half of the domain boundary.
///
/// `block` and `report` take no entitlement and have no paid variant. There is
/// no parameter here that could carry one.
abstract interface class ConnectionsClient {
  Future<Result<List<ConnectionSummary>>> connections();

  Future<Result<BlockOutcome>> block({required String userId});

  /// FDD 5.4 / CN-13. Ends the pairing for both people; irreversible. One answer whatever existed.
  Future<Result<void>> unmatch({required String userId});

  Future<Result<void>> report({
    required String userId,
    required ReportReason reason,
    String? narrative,
    String? conversationId,
    String? sessionId,
    bool alsoBlock,
  });
}
