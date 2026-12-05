/// Persistent chat (M8-B).
///
/// Nothing in this file decides anything. In particular:
///
/// * **Whether the composer may be used is [ConversationHeader.canSend], which
///   is the server's answer** (rule 6). A client that worked it out from "I have
///   a connection id and the conversation is not closed" would be deciding
///   eligibility, and would get it wrong in exactly the case that matters — the
///   pair was blocked, or one of them lost eligibility, while the screen was
///   already open.
/// * **The refusal reason is a stable key**, and the server has already
///   collapsed everything that would disclose the counterparty's state into one
///   word. The client renders what it is given and never widens it.
/// * **Ordering is [ChatMessage.seq]**, never a timestamp. Two messages can
///   share a `created_at`, and sorting by one then depends on a tiebreak that is
///   random.
library;

import 'result.dart';

/// A sequence number from the wire.
///
/// `seq` is a `bigint`, and a driver serialises one as a string because it does
/// not fit a JS number safely. The endpoint converts it; this is tolerant of
/// either shape so that a change on that side cannot become a parse crash in
/// the middle of someone's conversation.
int? _seq(Object? raw) => switch (raw) {
  final num n => n.toInt(),
  final String s => int.tryParse(s),
  _ => null,
};

/// One message. The body is content: it is rendered, and it is never logged,
/// never put in an analytics event and never placed in an error report.
class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.seq,
    required this.senderId,
    required this.body,
    required this.createdAt,
  });

  final String id;

  /// The monotonic order and the pagination cursor.
  final int seq;
  final String senderId;
  final String body;
  final DateTime createdAt;

  /// [seq] is parsed TOLERANTLY. It is a `bigint` server-side, and a JSON
  /// encoder that hands a bigint over as a string is a reasonable encoder —
  /// the endpoint converts it, and this does not then throw if one ever does
  /// not. A sequence that cannot be read is 0, which sorts to the start rather
  /// than silently to the end.
  factory ChatMessage.fromJson(Map<String, dynamic> json) => ChatMessage(
    id: json['id'] as String,
    seq: _seq(json['seq']) ?? 0,
    senderId: json['sender_id'] as String? ?? '',
    body: json['body'] as String? ?? '',
    createdAt:
        DateTime.tryParse(json['created_at'] as String? ?? '')?.toLocal() ??
        DateTime.now(),
  );
}

/// Why the server will not accept a message right now.
///
/// These are the server's own words. `unavailable` deliberately covers several
/// realities — the counterparty is not interaction-eligible, or the pair is
/// blocked — and the client must never try to narrow it: a caller who learned
/// which would learn that they had been blocked, which is the one thing a block
/// must not tell them.
enum SendRefusal {
  noConversation,
  notPersistent,
  conversationClosed,
  noConnection,
  senderNotInteractive,

  /// M11-A. The SENDER is restricted. Only ever the sender's own state; a restricted
  /// counterparty is `unavailable`, like every other reason.
  accountRestricted,
  unavailable,
  unknown;

  static SendRefusal fromKey(String? key) => switch (key) {
    'no_conversation' => SendRefusal.noConversation,
    'not_persistent' => SendRefusal.notPersistent,
    'conversation_closed' => SendRefusal.conversationClosed,
    'no_connection' => SendRefusal.noConnection,
    'sender_not_interactive' => SendRefusal.senderNotInteractive,
    'account_restricted' => SendRefusal.accountRestricted,
    'unavailable' => SendRefusal.unavailable,
    null => SendRefusal.unknown,
    _ => SendRefusal.unknown,
  };
}

/// The conversation's context, and the authoritative answer on sending.
class ConversationHeader {
  const ConversationHeader({
    required this.conversationId,
    required this.canSend,
    required this.closed,
    this.connectionId,
    this.counterpartyId,
    this.displayName,
    this.carriedLevel,
    this.originGameType,
    this.refusal,
    this.latestSeq,
    this.matchId,
  });

  final String conversationId;

  /// THE SERVER'S ANSWER. The composer is enabled from this and nothing else.
  final bool canSend;
  final bool closed;

  final String? connectionId;
  final String? counterpartyId;
  final String? displayName;

  /// The level carried from the originating game session (FDD C3). It drives one
  /// quiet line of context, never game chrome, never a score (rule 32).
  final String? carriedLevel;
  final String? originGameType;

  final SendRefusal? refusal;

  /// The newest sequence the server has. Used to tell "I am up to date" from "I
  /// have never loaded", which an empty list cannot distinguish.
  final int? latestSeq;

  /// The live match behind this pair, for the restrained Play again action
  /// (rule 32, M3 2.10). Null where no live match remains, which makes the
  /// action ABSENT rather than broken. It is the server's pairing: matching two
  /// lists by counterparty in the client would be re-deriving a server
  /// relationship, and would be wrong the first time a match ended while a
  /// connection continued.
  final String? matchId;

  factory ConversationHeader.fromJson(Map<String, dynamic> json) {
    final canSend = json['can_send'] == true;
    return ConversationHeader(
      conversationId: json['conversation_id'] as String? ?? '',
      canSend: canSend,
      closed: json['closed'] == true,
      connectionId: json['connection_id'] as String?,
      counterpartyId: json['counterparty_id'] as String?,
      displayName: json['display_name'] as String?,
      carriedLevel: json['carried_level'] as String?,
      originGameType: json['origin_game_type'] as String?,
      refusal: canSend ? null : SendRefusal.fromKey(json['reason'] as String?),
      latestSeq: _seq(json['latest_seq']),
      matchId: json['match_id'] as String?,
    );
  }
}

/// A page of history, and whether there is more behind it.
class MessagePage {
  const MessagePage({required this.messages, required this.hasMore});

  final List<ChatMessage> messages;

  /// From the server, not inferred from the page length — a page exactly as long
  /// as the limit is ambiguous on its own.
  final bool hasMore;

  factory MessagePage.fromJson(
    Map<String, dynamic> json,
    List<Map<String, dynamic>> rows,
  ) => MessagePage(
    messages: rows.map(ChatMessage.fromJson).toList(),
    hasMore: json['has_more'] == true,
  );
}

/// What a send produced.
class SendOutcome {
  const SendOutcome({
    required this.id,
    required this.seq,
    required this.createdAt,
    required this.deduped,
  });

  final String id;
  final int seq;
  final DateTime createdAt;

  /// The server already had this message under the same client token. The send
  /// SUCCEEDED — this is a retry whose first attempt got through — so the UI
  /// settles the message rather than showing it twice or reporting a failure.
  final bool deduped;

  factory SendOutcome.fromJson(Map<String, dynamic> json) => SendOutcome(
    id: json['id'] as String? ?? '',
    seq: _seq(json['seq']) ?? 0,
    createdAt:
        DateTime.tryParse(json['created_at'] as String? ?? '')?.toLocal() ??
        DateTime.now(),
    deduped: json['deduped'] == true,
  );
}

/// A conversation whose connection has ended.
///
/// **It carries no end reason**, and it never will: the server serves none, so
/// the archive cannot tell a block from any other ending, and the same rows go
/// to both participants. Which of them acted is not inferable from who can see
/// what (the blocked-history decision, 2026-11-14).
class ArchivedConversation {
  const ArchivedConversation({
    required this.conversationId,
    required this.counterpartyId,
    required this.displayName,
    required this.endedAt,
    required this.messageCount,
    this.originGameType,
  });

  final String conversationId;
  final String counterpartyId;
  final String displayName;
  final DateTime endedAt;
  final int messageCount;
  final String? originGameType;

  factory ArchivedConversation.fromJson(Map<String, dynamic> json) =>
      ArchivedConversation(
        conversationId: json['conversation_id'] as String,
        counterpartyId: json['counterparty_id'] as String? ?? '',
        displayName: json['display_name'] as String? ?? '',
        endedAt:
            DateTime.tryParse(json['ended_at'] as String? ?? '')?.toLocal() ??
            DateTime.now(),
        messageCount: (json['message_count'] as num?)?.toInt() ?? 0,
        originGameType: json['origin_game_type'] as String?,
      );
}

/// The chat half of the domain boundary.
///
/// [send] takes a `clientToken` and the caller owns it: the token is minted once
/// per MESSAGE and reused for every retry of that message. That is what makes a
/// retry idempotent rather than a second message, and it is why the token is a
/// parameter here instead of being generated inside the implementation.
abstract interface class ChatClient {
  Future<Result<ConversationHeader>> header({required String conversationId});

  /// History. Exactly one cursor at a time:
  ///
  /// * [beforeSeq] pages BACKWARD, newest-first — what the surface scrolls.
  /// * [afterSeq] is the RESUME read, oldest-first — what to ask for after a
  ///   reconnect, an auth refresh or being away.
  Future<Result<MessagePage>> messages({
    required String conversationId,
    int? beforeSeq,
    int? afterSeq,
    int? limit,
  });

  Future<Result<SendOutcome>> send({
    required String conversationId,
    required String body,
    required String clientToken,
  });

  /// Conversations whose connection has ended, and which may still be read.
  Future<Result<List<ArchivedConversation>>> archive();
}
