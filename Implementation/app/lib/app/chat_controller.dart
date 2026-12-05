/// Persistent chat state (M8-B).
///
/// Three things make this file worth reading, and each of them is a failure this
/// controller exists to prevent.
///
/// **1. A typed message is never lost.** A send that fails — offline, timeout,
/// an auth refresh, a 500 — leaves the message in the outbox with its ORIGINAL
/// client token and a visible failed state, and the person can retry it. The
/// token is minted once per message and reused, so a retry whose first attempt
/// actually got through comes back `deduped` and settles instead of sending
/// twice. Clearing the composer optimistically and dropping the text on failure
/// is the common version of this bug, and it loses what someone wrote.
///
/// **2. The server decides whether sending is permitted.** [canSend] is the
/// header's `can_send`, re-read on every poll. The controller never computes it
/// from "there is a connection id and the conversation is not closed" (rule 6) —
/// the case that matters is eligibility removed, or a block, while the screen was
/// already open.
///
/// **3. Delivery is a POLL, and the server owns what arrives.** The same pattern
/// as a game renderer waiting on a reveal (rule 79): the client asks, it never
/// simulates. The resume read asks for everything AFTER the newest sequence it
/// holds, so a gap longer than one page is filled rather than skipped.
///
/// Realtime PUSH is deliberately not here — see CR-046. It needs either the
/// `app` schema on the client-facing Data API or request-identity resolution
/// that rule 76 says is approved in direction and not built. Both are changes of
/// access path that rules 73 and 76 reserve to an approved change request, so
/// this milestone polls and the push transport is raised rather than taken.
library;

import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../domain/chat.dart';
import '../domain/result.dart';
import '../observability/analytics.dart';

/// How a message the person wrote is doing.
enum OutboxState {
  /// Sent, not yet acknowledged. Rendered, because it is what they wrote.
  sending,

  /// The server refused or could not be reached. RETRYABLE, and the text is
  /// still here.
  failed,
}

/// A message this device is trying to send.
///
/// [clientToken] is minted ONCE, at the moment the person sends, and survives
/// every retry. That is the whole idempotence contract: the same token means the
/// same message, so a retry can never become a duplicate.
class OutboxMessage {
  OutboxMessage({
    required this.clientToken,
    required this.body,
    required this.state,
    this.failure,
  });

  final String clientToken;
  final String body;
  OutboxState state;
  DomainFailure? failure;
}

class ChatController extends ChangeNotifier {
  ChatController({
    required ChatClient client,
    required Analytics analytics,
    required this.conversationId,
    Duration pollInterval = const Duration(seconds: 4),
  }) : _client = client,
       _analytics = analytics,
       _pollInterval = pollInterval;

  final ChatClient _client;
  final Analytics _analytics;
  final Duration _pollInterval;

  final String conversationId;

  final Random _random = Random();
  Timer? _poll;
  bool _polling = false;
  bool _disposed = false;

  Async<ConversationHeader> _header = const Async.loading();
  final List<ChatMessage> _messages = <ChatMessage>[];
  final List<OutboxMessage> _outbox = <OutboxMessage>[];
  bool _loadingOlder = false;
  bool _hasOlder = false;
  DomainFailure? _historyFailure;

  Async<ConversationHeader> get header => _header;

  /// Oldest first — reading order. The surface reverses for a bottom-anchored
  /// list; the model stays in the order a conversation happened.
  List<ChatMessage> get messages => List.unmodifiable(_messages);
  List<OutboxMessage> get outbox => List.unmodifiable(_outbox);

  bool get loadingOlder => _loadingOlder;
  bool get hasOlder => _hasOlder;
  DomainFailure? get historyFailure => _historyFailure;

  /// THE SERVER'S ANSWER, never a local inference.
  bool get canSend => switch (_header) {
    AsyncData<ConversationHeader>(:final value) => value.canSend,
    _ => false,
  };

  SendRefusal? get refusal => switch (_header) {
    AsyncData<ConversationHeader>(:final value) => value.refusal,
    _ => null,
  };

  int? get _newestSeq => _messages.isEmpty ? null : _messages.last.seq;

  /// Whose message this is.
  ///
  /// Answered from the SERVER's `counterparty_id`, which arrives on the header
  /// and is re-read on every poll — not from a user id threaded down from the
  /// session, and never from decoding a token. A persistent conversation has
  /// exactly two participants, so "not theirs" is "mine", and the one fact this
  /// needs comes from the same authoritative call that decides whether the
  /// composer may be used.
  ///
  /// Before the header has loaded nothing is claimed as mine, which renders a
  /// thread leaning the wrong way for one frame rather than attributing a
  /// message to the wrong person.
  bool isMine(ChatMessage m) {
    final other = switch (_header) {
      AsyncData<ConversationHeader>(:final value) => value.counterpartyId,
      _ => null,
    };
    if (other == null) return false;
    return m.senderId != other;
  }

  // ------------------------------------------------------------------ loading

  Future<void> open() async {
    await _loadHeader();
    if (_disposed) return;
    await _loadFirstPage();
    _startPolling();
  }

  Future<void> _loadHeader() async {
    final result = await _client.header(conversationId: conversationId);
    if (_disposed) return;
    _header = switch (result) {
      Ok<ConversationHeader>(:final value) => Async.data(value),
      Failure<ConversationHeader>(:final failure) => Async.error(failure),
    };
    notifyListeners();
  }

  Future<void> _loadFirstPage() async {
    final result = await _client.messages(conversationId: conversationId);
    if (_disposed) return;
    switch (result) {
      case Ok<MessagePage>(:final value):
        _historyFailure = null;
        // The server returns a backward page NEWEST FIRST. Reversed once, here,
        // rather than sorted at every render.
        _messages
          ..clear()
          ..addAll(value.messages.reversed);
        _hasOlder = value.hasMore;
      case Failure<MessagePage>(:final failure):
        // A FAILED LOAD IS NOT AN EMPTY CONVERSATION. Showing "no messages yet"
        // after a network failure tells someone their conversation is gone.
        _historyFailure = failure;
    }
    notifyListeners();
  }

  /// One page further back. Keyed on the OLDEST sequence held, so the cursor is
  /// exclusive and two consecutive pages cannot overlap.
  Future<void> loadOlder() async {
    if (_loadingOlder || !_hasOlder || _messages.isEmpty) return;
    _loadingOlder = true;
    notifyListeners();

    final result = await _client.messages(
      conversationId: conversationId,
      beforeSeq: _messages.first.seq,
    );
    if (_disposed) return;
    _loadingOlder = false;
    switch (result) {
      case Ok<MessagePage>(:final value):
        _messages.insertAll(0, value.messages.reversed);
        _hasOlder = value.hasMore;
      case Failure<MessagePage>(:final failure):
        _historyFailure = failure;
    }
    notifyListeners();
  }

  // ------------------------------------------------------------------ sending

  /// Sends what the person typed.
  ///
  /// The outbox entry is created BEFORE the request and is not removed on
  /// failure. The caller may clear the composer immediately, because the text
  /// now lives here — that is the point of the outbox.
  Future<void> send(String body) async {
    final text = body.trim();
    if (text.isEmpty) return;

    final entry = OutboxMessage(
      clientToken: _uuid(),
      body: text,
      state: OutboxState.sending,
    );
    _outbox.add(entry);
    notifyListeners();

    await _attempt(entry);
  }

  /// Retries a failed message with its ORIGINAL token.
  ///
  /// If the first attempt actually reached the server, this comes back
  /// `deduped` and settles — one message, not two. That is the only safe way to
  /// offer a retry on something that may already have been delivered.
  Future<void> retry(OutboxMessage entry) async {
    if (entry.state == OutboxState.sending) return;
    entry.state = OutboxState.sending;
    entry.failure = null;
    notifyListeners();
    await _attempt(entry);
  }

  /// Abandons a failed message. Only the person who wrote it may discard it, and
  /// only deliberately — nothing here drops an outbox entry on its own.
  void discard(OutboxMessage entry) {
    if (entry.state != OutboxState.failed) return;
    _outbox.remove(entry);
    notifyListeners();
  }

  Future<void> _attempt(OutboxMessage entry) async {
    final result = await _client.send(
      conversationId: conversationId,
      body: entry.body,
      clientToken: entry.clientToken,
    );
    if (_disposed) return;

    switch (result) {
      case Ok<SendOutcome>(:final value):
        // Settled. The outbox entry goes, and the message joins the history
        // from the SERVER's row — its id, its sequence, its timestamp. The
        // local copy is never promoted into history, because the server's
        // version is the one the other person will see.
        _outbox.remove(entry);
        _mergeSent(value, entry.body);
        // The event, never the content. A body in an analytics payload is the
        // same disclosure as a body in a log (rule 50).
        _analytics.record(
          AnalyticsEvent(
            'chat.message_sent',
            properties: {'deduped': value.deduped},
          ),
        );
      case Failure<SendOutcome>(:final failure):
        // KEPT. The text stays, with a retry — including after an auth refresh
        // failure, which is the case the gate names: a refresh must never cost
        // someone what they wrote.
        entry.state = OutboxState.failed;
        entry.failure = failure;
        // A refusal may mean the server has stopped accepting. Re-read the
        // header so the composer tells the truth rather than inviting a second
        // attempt that cannot succeed.
        if (failure.kind == FailureKind.rejected) {
          await _loadHeader();
        }
    }
    notifyListeners();
  }

  void _mergeSent(SendOutcome outcome, String body) {
    if (_messages.any((m) => m.id == outcome.id)) return;
    _insert(
      ChatMessage(
        id: outcome.id,
        seq: outcome.seq,
        // The sentinel for "this device sent it". It is never a real user id,
        // and `isMine` compares against the COUNTERPARTY, so an empty sender is
        // mine by construction rather than by a lookup that could be wrong.
        senderId: '',
        body: body,
        createdAt: outcome.createdAt,
      ),
    );
  }

  // ------------------------------------------------------------------ polling

  /// Stops polling without tearing the controller down.
  ///
  /// The screen calls this when it goes away, because the screen is what
  /// started the polling with [open]. A thread nobody is looking at should not
  /// be asking the server for messages, and a timer outliving its surface is a
  /// request nobody is waiting for.
  void pause() => _poll?.cancel();

  void _startPolling() {
    _poll?.cancel();
    _poll = Timer.periodic(_pollInterval, (_) => resume());
  }

  /// The resume read: everything after the newest sequence held.
  ///
  /// Also the reconnect path, and the foreground path. It asks for what came
  /// AFTER what it has, so a gap longer than one page is filled from the correct
  /// end rather than skipped — the failure that silently loses the middle of a
  /// conversation.
  Future<void> resume() async {
    if (_polling || _disposed) return;
    _polling = true;
    try {
      final newest = _newestSeq;
      final result = await _client.messages(
        conversationId: conversationId,
        afterSeq: newest,
      );
      if (_disposed) return;
      switch (result) {
        case Ok<MessagePage>(:final value):
          _historyFailure = null;
          // A resume page is OLDEST FIRST, so it appends in order.
          for (final m in value.messages) {
            _insert(m);
          }
          // Another page is already waiting: keep going rather than waiting for
          // the next tick, or a long absence would trickle back a page at a
          // time.
          if (value.hasMore && value.messages.isNotEmpty) {
            _polling = false;
            await resume();
            return;
          }
        case Failure<MessagePage>(:final failure):
          // A poll failure does not clear the conversation. It is recorded so
          // the surface can say it is not up to date, and the next tick tries
          // again.
          _historyFailure = failure;
      }
      // Re-read on every tick, because `can_send` can change without a message:
      // the pair is blocked, or eligibility is removed, while the screen is open.
      await _loadHeader();
    } finally {
      _polling = false;
    }
    if (!_disposed) notifyListeners();
  }

  void _insert(ChatMessage m) {
    if (_messages.any((x) => x.id == m.id)) return;
    // Ordered by SEQUENCE, never by timestamp. Inserted in place rather than
    // appended-then-sorted so a late arrival cannot land out of order.
    var i = _messages.length;
    while (i > 0 && _messages[i - 1].seq > m.seq) {
      i--;
    }
    _messages.insert(i, m);
  }

  String _uuid() {
    const hex = '0123456789abcdef';
    return List<String>.generate(36, (i) {
      if (i == 8 || i == 13 || i == 18 || i == 23) return '-';
      if (i == 14) return '4';
      if (i == 19) return hex[8 + _random.nextInt(4)];
      return hex[_random.nextInt(16)];
    }).join();
  }

  @override
  void dispose() {
    _disposed = true;
    _poll?.cancel();
    super.dispose();
  }
}
