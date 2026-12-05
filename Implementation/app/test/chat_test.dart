/// Persistent chat on the client (M8-B).
///
/// The matrix the gate names, and every case is about one of three failures:
///
///   1. **A typed message is lost.** Every send failure below leaves the text
///      retryable, with its ORIGINAL token — including the auth-refresh case,
///      which is the one the gate calls out by name.
///   2. **A retry becomes a duplicate.** The token is minted once per message,
///      so a retry whose first attempt actually got through comes back
///      `deduped` and settles as one message.
///   3. **The client decides something the server decides.** The composer is
///      enabled from `can_send` and from nothing else.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twinnin/app/chat_controller.dart';
import 'package:twinnin/design/components/screen.dart';
import 'package:twinnin/design/surface.dart';
import 'package:twinnin/domain/chat.dart';
import 'package:twinnin/domain/result.dart';
import 'package:twinnin/features/chat/composer.dart';
import 'package:twinnin/features/chat/conversation_screen.dart';
import 'package:twinnin/features/chat/message_bubble.dart';
import 'package:twinnin/l10n/app_localizations.dart';
import 'package:twinnin/observability/analytics.dart';

const _conv = 'c0ffee00-0000-4000-8000-000000000001';
const _them = 'deadbeef-0000-4000-8000-000000000002';

ConversationHeader _header({
  bool canSend = true,
  SendRefusal? refusal,
  int? latestSeq,
  String? matchId,
}) => ConversationHeader(
  conversationId: _conv,
  canSend: canSend,
  closed: false,
  counterpartyId: _them,
  displayName: 'Bo',
  carriedLevel: 'romantic',
  originGameType: 'would_you_rather',
  refusal: refusal,
  latestSeq: latestSeq,
  matchId: matchId,
);

ChatMessage _msg(int seq, {String sender = _them, String body = 'hi'}) =>
    ChatMessage(
      id: 'm$seq',
      seq: seq,
      senderId: sender,
      body: body,
      createdAt: DateTime(2026, 11, 14, 10, seq),
    );

/// A chat client whose every answer is scripted, so each case below is exactly
/// one condition rather than a network.
class _FakeChat implements ChatClient {
  _FakeChat({ConversationHeader? head}) : _head = head ?? _header();

  ConversationHeader _head;
  final List<ChatMessage> stored = [];

  /// Every send attempt, in order, as (token, body). The whole idempotence
  /// contract is readable from this list.
  final List<(String, String)> attempts = [];

  /// Queued failures, consumed one per send.
  final List<DomainFailure> sendFailures = [];
  DomainFailure? headerFailure;
  DomainFailure? listFailure;

  /// The server already holds this token — the "my first attempt got through"
  /// case, which must settle rather than duplicate.
  final Set<String> alreadyHeld = {};

  int _nextSeq = 100;

  set head(ConversationHeader h) => _head = h;

  @override
  Future<Result<ConversationHeader>> header({
    required String conversationId,
  }) async {
    final f = headerFailure;
    if (f != null) return Result.failure(f);
    return Result.ok(_head);
  }

  @override
  Future<Result<MessagePage>> messages({
    required String conversationId,
    int? beforeSeq,
    int? afterSeq,
    int? limit,
  }) async {
    final f = listFailure;
    if (f != null) return Result.failure(f);
    final n = limit ?? 50;
    Iterable<ChatMessage> rows;
    if (afterSeq != null) {
      // The RESUME read: oldest-first above the cursor.
      rows =
          (stored.where((m) => m.seq > afterSeq).toList()
                ..sort((a, b) => a.seq.compareTo(b.seq)))
              .take(n);
    } else {
      // A backward page: newest-first below the cursor.
      rows =
          (stored.where((m) => beforeSeq == null || m.seq < beforeSeq).toList()
                ..sort((a, b) => b.seq.compareTo(a.seq)))
              .take(n);
    }
    final list = rows.toList();
    return Result.ok(MessagePage(messages: list, hasMore: list.length == n));
  }

  /// M8-C. Ended conversations, which this fake has none of unless a test adds
  /// one — the archive is a separate surface and is tested in its own right.
  final List<ArchivedConversation> archived = [];

  @override
  Future<Result<List<ArchivedConversation>>> archive() async =>
      Result.ok(archived);

  @override
  Future<Result<SendOutcome>> send({
    required String conversationId,
    required String body,
    required String clientToken,
  }) async {
    attempts.add((clientToken, body));
    if (sendFailures.isNotEmpty) {
      return Result.failure(sendFailures.removeAt(0));
    }
    final deduped = alreadyHeld.contains(clientToken);
    alreadyHeld.add(clientToken);
    final seq = _nextSeq++;
    final m = ChatMessage(
      id: 'sent-$clientToken',
      seq: seq,
      senderId: 'me',
      body: body,
      createdAt: DateTime(2026, 11, 14, 11),
    );
    if (!deduped) stored.add(m);
    return Result.ok(
      SendOutcome(id: m.id, seq: seq, createdAt: m.createdAt, deduped: deduped),
    );
  }
}

ChatController _controller(_FakeChat client) {
  final c = ChatController(
    client: client,
    analytics: const ConsoleAnalytics(),
    conversationId: _conv,
    // Long enough that no test races the timer. Resume is driven explicitly.
    pollInterval: const Duration(hours: 1),
  );
  // The controller owns a poll timer, and in the app the conversation ROUTE
  // disposes it (`whenComplete(controller.dispose)` in connections_tab) — a
  // poll left running behind a closed thread is a request nobody is waiting
  // for. The teardown here is the same ownership, so a widget test does not
  // leave a pending timer behind.
  addTearDown(c.dispose);
  return c;
}

Widget _wrap(Widget child) => MaterialApp(
  localizationsDelegates: L10n.localizationsDelegates,
  supportedLocales: L10n.supportedLocales,
  locale: const Locale('en', 'CA'),
  home: child,
);

void main() {
  group('the ordinary path', () {
    test('history loads oldest-first regardless of the page order', () async {
      final client = _FakeChat()..stored.addAll([_msg(3), _msg(1), _msg(2)]);
      final c = _controller(client);
      await c.open();

      // The model keeps the order a conversation HAPPENED in. The surface
      // reverses for a bottom-anchored list; the controller does not.
      expect(c.messages.map((m) => m.seq), [1, 2, 3]);
      expect(c.canSend, isTrue);
    });

    test('a send settles into history from the server row', () async {
      final client = _FakeChat();
      final c = _controller(client);
      await c.open();

      await c.send('see you at eight');

      expect(c.outbox, isEmpty, reason: 'a settled send leaves the outbox');
      expect(c.messages.single.body, 'see you at eight');
      // The SERVER's sequence, not a local guess: the other person sees the
      // server's row, so the local copy is never the one promoted.
      expect(c.messages.single.seq, 100);
    });

    test('an empty or whitespace send does nothing at all', () async {
      final client = _FakeChat();
      final c = _controller(client);
      await c.open();

      await c.send('   ');
      await c.send('');

      expect(client.attempts, isEmpty);
      expect(c.outbox, isEmpty);
    });

    test('messages are ordered by sequence, never by arrival', () async {
      final client = _FakeChat();
      final c = _controller(client);
      await c.open();

      // A late arrival with a LOWER sequence. Inserted in place; a list that
      // appended and sorted later would render it at the bottom for a frame.
      client.stored.addAll([_msg(9), _msg(4)]);
      await c.resume();

      expect(c.messages.map((m) => m.seq), [4, 9]);
    });
  });

  group('a typed message is never lost', () {
    test('an offline send keeps the text, retryable', () async {
      final client = _FakeChat()
        ..sendFailures.add(
          const DomainFailure(kind: FailureKind.offline, code: 'offline'),
        );
      final c = _controller(client);
      await c.open();

      await c.send('the text I wrote');

      expect(c.outbox.single.body, 'the text I wrote');
      expect(c.outbox.single.state, OutboxState.failed);
      expect(c.messages, isEmpty);
    });

    test('AN AUTH REFRESH DOES NOT COST THE MESSAGE', () async {
      // The case the gate names. The transport refreshes and retries once
      // behind a 401; when even that fails, the failure arrives here as
      // `unauthenticated` — and the text must still be in hand.
      final client = _FakeChat()
        ..sendFailures.add(
          const DomainFailure(
            kind: FailureKind.unauthenticated,
            code: 'session_expired',
          ),
        );
      final c = _controller(client);
      await c.open();

      await c.send('do not lose me');

      expect(c.outbox.single.body, 'do not lose me');
      expect(c.outbox.single.state, OutboxState.failed);

      // And the retry afterwards uses the SAME token, so the attempt that may
      // have reached the server before the token expired is not duplicated.
      await c.retry(c.outbox.single);
      expect(client.attempts.map((a) => a.$1).toSet(), hasLength(1));
      expect(c.outbox, isEmpty);
      expect(c.messages.single.body, 'do not lose me');
    });

    test('a failed message is discarded only on an explicit choice', () async {
      final client = _FakeChat()
        ..sendFailures.add(
          const DomainFailure(kind: FailureKind.offline, code: 'offline'),
        );
      final c = _controller(client);
      await c.open();
      await c.send('mine');

      // A resume does not sweep it away: polling is about what arrived, never
      // about discarding what someone wrote.
      await c.resume();
      expect(c.outbox, hasLength(1));

      c.discard(c.outbox.single);
      expect(c.outbox, isEmpty);
    });

    test('a sending message cannot be discarded mid-flight', () async {
      final client = _FakeChat();
      final c = _controller(client);
      await c.open();
      final entry = OutboxMessage(
        clientToken: 't',
        body: 'x',
        state: OutboxState.sending,
      );
      // Discarding something that may already be on the server would leave the
      // other person holding a message the sender believes they cancelled.
      c.discard(entry);
      expect(entry.state, OutboxState.sending);
    });
  });

  group('a retry never becomes a duplicate', () {
    test('the token is minted once per message and reused', () async {
      final client = _FakeChat()
        ..sendFailures.addAll([
          const DomainFailure(kind: FailureKind.offline, code: 'offline'),
          const DomainFailure(kind: FailureKind.offline, code: 'offline'),
        ]);
      final c = _controller(client);
      await c.open();

      await c.send('once');
      await c.retry(c.outbox.single);
      await c.retry(c.outbox.single);

      expect(client.attempts, hasLength(3));
      expect(
        client.attempts.map((a) => a.$1).toSet(),
        hasLength(1),
        reason:
            'three attempts, ONE token — otherwise a retry is a new message',
      );
      expect(client.attempts.map((a) => a.$2).toSet(), {'once'});
    });

    test('a deduped answer settles as ONE message', () async {
      // "My first attempt actually got through." The server returns the
      // original with deduped = true, and the UI must settle rather than show
      // it twice or report a failure.
      final client = _FakeChat();
      final c = _controller(client);
      await c.open();

      await c.send('hello');
      final token = client.attempts.single.$1;

      // The same token again, as a retry of the same message would.
      final again = await client.send(
        conversationId: _conv,
        body: 'hello',
        clientToken: token,
      );
      expect((again as Ok<SendOutcome>).value.deduped, isTrue);

      await c.resume();
      expect(
        c.messages.where((m) => m.body == 'hello'),
        hasLength(1),
        reason: 'an idempotent retry must not produce a second bubble',
      );
    });

    test('two different messages get two different tokens', () async {
      final client = _FakeChat();
      final c = _controller(client);
      await c.open();

      await c.send('one');
      await c.send('two');

      expect(client.attempts.map((a) => a.$1).toSet(), hasLength(2));
    });
  });

  group('history, pagination and resume', () {
    test('paging backward prepends without a gap or an overlap', () async {
      final client = _FakeChat()
        ..stored.addAll([for (var i = 1; i <= 120; i++) _msg(i)]);
      final c = _controller(client);
      await c.open();

      final firstPage = c.messages.map((m) => m.seq).toList();
      expect(firstPage.last, 120);
      expect(firstPage, hasLength(50));
      expect(c.hasOlder, isTrue);

      await c.loadOlder();
      final seqs = c.messages.map((m) => m.seq).toList();

      expect(seqs, hasLength(100));
      expect(seqs, equals([for (var i = 21; i <= 120; i++) i]));
      expect(
        seqs.toSet(),
        hasLength(100),
        reason: 'an overlapping page would render a message twice',
      );
    });

    test('a resume fills a gap larger than one page', () async {
      // The failure this guards: taking the NEWEST above the cursor instead of
      // the oldest looks identical in a two-message test and silently drops
      // the middle of a conversation.
      final client = _FakeChat()..stored.add(_msg(1));
      final c = _controller(client);
      await c.open();

      client.stored.addAll([for (var i = 2; i <= 130; i++) _msg(i)]);
      await c.resume();

      expect(c.messages.map((m) => m.seq), [for (var i = 1; i <= 130; i++) i]);
    });

    test('a failed load is NOT an empty conversation', () async {
      final client = _FakeChat()
        ..stored.add(_msg(1))
        ..listFailure = const DomainFailure(
          kind: FailureKind.offline,
          code: 'offline',
        );
      final c = _controller(client);
      await c.open();

      expect(c.messages, isEmpty);
      expect(
        c.historyFailure,
        isNotNull,
        reason:
            'the surface must be able to say it failed rather than show '
            '"nothing here yet", which reads as an emptied conversation',
      );
    });

    test('a failed poll keeps what is already on screen', () async {
      final client = _FakeChat()..stored.addAll([_msg(1), _msg(2)]);
      final c = _controller(client);
      await c.open();
      expect(c.messages, hasLength(2));

      client.listFailure = const DomainFailure(
        kind: FailureKind.unavailable,
        code: 'unavailable',
      );
      await c.resume();

      expect(c.messages, hasLength(2));
      expect(c.historyFailure, isNotNull);
    });
  });

  group('the server decides whether sending is permitted', () {
    test('canSend comes from the header and nothing else', () async {
      final client = _FakeChat(
        head: _header(canSend: false, refusal: SendRefusal.unavailable),
      );
      final c = _controller(client);
      await c.open();

      expect(c.canSend, isFalse);
      expect(c.refusal, SendRefusal.unavailable);
    });

    test(
      'a block mid-conversation closes the composer on the next poll',
      () async {
        final client = _FakeChat();
        final c = _controller(client);
        await c.open();
        expect(c.canSend, isTrue);

        // The pair is blocked while the screen is open. The server collapses
        // "they are ineligible" and "you are blocked" into one word, and the
        // client renders it without widening it.
        client.head = _header(canSend: false, refusal: SendRefusal.unavailable);
        await c.resume();

        expect(c.canSend, isFalse);
        expect(c.refusal, SendRefusal.unavailable);
      },
    );

    test('a refused send re-reads the header', () async {
      final client = _FakeChat()
        ..sendFailures.add(
          const DomainFailure(kind: FailureKind.rejected, code: 'cannot_send'),
        )
        ..head = _header(
          canSend: false,
          refusal: SendRefusal.conversationClosed,
        );
      final c = _controller(client);
      await c.open();

      await c.send('too late');

      // Otherwise the composer stays enabled and invites a second attempt that
      // cannot succeed.
      expect(c.canSend, isFalse);
      expect(c.refusal, SendRefusal.conversationClosed);
      expect(c.outbox.single.state, OutboxState.failed);
    });

    test('a header failure is a failure, never a permissive default', () async {
      final client = _FakeChat()
        ..headerFailure = const DomainFailure(
          kind: FailureKind.offline,
          code: 'offline',
        );
      final c = _controller(client);
      await c.open();

      expect(c.header, isA<AsyncError<ConversationHeader>>());
      expect(
        c.canSend,
        isFalse,
        reason: 'an unknown eligibility must never read as permitted (rule 6)',
      );
    });
  });

  group('whose message is whose', () {
    test('attribution comes from the server counterparty id', () async {
      final client = _FakeChat()
        ..stored.addAll([
          _msg(1, sender: _them),
          _msg(2, sender: 'someone-else'),
        ]);
      final c = _controller(client);
      await c.open();

      expect(c.isMine(c.messages.first), isFalse);
      // Anything that is not theirs is mine: a persistent conversation has
      // exactly two participants.
      expect(c.isMine(c.messages.last), isTrue);
    });

    test('nothing is claimed as mine before the header loads', () async {
      final client = _FakeChat()
        ..headerFailure = const DomainFailure(
          kind: FailureKind.offline,
          code: 'offline',
        );
      final c = _controller(client);
      await c.open();

      // Leaning the wrong way for a frame is better than attributing a message
      // to the wrong person.
      expect(c.isMine(_msg(1, sender: 'anyone')), isFalse);
    });
  });

  group('the surface', () {
    testWidgets('chat is not a game surface', (tester) async {
      final client = _FakeChat()..stored.add(_msg(1, body: 'hello'));
      final c = _controller(client);
      await tester.pumpWidget(
        _wrap(ConversationScreen(controller: c, onBack: () {})),
      );
      await tester.pumpAndSettle();

      // Rule 32: no stage, no score, no game chrome. A conversation is Class B
      // Gallery; a game stage is Class A Theatre and stays dark regardless of
      // system appearance.
      final screen = tester.widget<TwinninScreen>(find.byType(TwinninScreen));
      expect(screen.surfaceClass, SurfaceClass.gallery);

      // The quiet context line, stated once.
      expect(find.textContaining('You connected after'), findsOneWidget);
      expect(find.text('Bo'), findsOneWidget);
      expect(find.byType(MessageBubble), findsOneWidget);
    });

    testWidgets('the composer clears only on a hand-off', (tester) async {
      final client = _FakeChat()
        ..sendFailures.add(
          const DomainFailure(kind: FailureKind.offline, code: 'offline'),
        );
      final c = _controller(client);
      await tester.pumpWidget(
        _wrap(ConversationScreen(controller: c, onBack: () {})),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(EditableText), 'my message');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Send'));
      await tester.pumpAndSettle();

      // The field is clear BECAUSE the text is in the outbox, where it survives
      // the failure — and the thread shows it with a retry.
      expect(
        tester.widget<EditableText>(find.byType(EditableText)).controller.text,
        '',
      );
      expect(c.outbox.single.body, 'my message');
      expect(find.text('Not sent'), findsOneWidget);
      expect(find.text('Try again'), findsOneWidget);
    });

    // CR-051: a server throttle reads as one, the message is kept with a retry, and any other
    // failure still reads "Not sent" (the paired control above).
    testWidgets('a throttled send says so and keeps the message', (
      tester,
    ) async {
      final client = _FakeChat()
        ..sendFailures.add(
          const DomainFailure(
            kind: FailureKind.unavailable,
            code: 'rate_limited',
          ),
        );
      final c = _controller(client);
      await tester.pumpWidget(
        _wrap(ConversationScreen(controller: c, onBack: () {})),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(EditableText), 'quick one');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Send'));
      await tester.pumpAndSettle();

      expect(c.outbox.single.body, 'quick one');
      expect(
        find.text('Sending too quickly. Wait a moment, then retry.'),
        findsOneWidget,
      );
      expect(find.text('Not sent'), findsNothing);
      expect(find.text('Try again'), findsOneWidget);
    });

    testWidgets('a refused conversation shows a non-attributing notice', (
      tester,
    ) async {
      final client = _FakeChat(
        head: _header(canSend: false, refusal: SendRefusal.unavailable),
      )..stored.add(_msg(1));
      final c = _controller(client);
      await tester.pumpWidget(
        _wrap(ConversationScreen(controller: c, onBack: () {})),
      );
      await tester.pumpAndSettle();

      expect(
        find.text('You cannot send messages here right now.'),
        findsOneWidget,
      );
      // NOT attributed, and not narrowed. The copy must not distinguish a
      // block from an ineligible counterparty, because a person who learned
      // which would learn they had been blocked.
      expect(find.textContaining('blocked'), findsNothing);
      expect(find.textContaining('Bo cannot'), findsNothing);
    });

    testWidgets('an empty conversation is not a failed one', (tester) async {
      final client = _FakeChat();
      final c = _controller(client);
      await tester.pumpWidget(
        _wrap(ConversationScreen(controller: c, onBack: () {})),
      );
      await tester.pumpAndSettle();

      expect(find.text('No messages yet.'), findsOneWidget);
      expect(find.textContaining('could not load'), findsNothing);
    });

    testWidgets('a failed header is its own surface, with a retry', (
      tester,
    ) async {
      final client = _FakeChat()
        ..headerFailure = const DomainFailure(
          kind: FailureKind.offline,
          code: 'offline',
        );
      final c = _controller(client);
      await tester.pumpWidget(
        _wrap(ConversationScreen(controller: c, onBack: () {})),
      );
      await tester.pumpAndSettle();

      expect(find.text('We could not load this conversation'), findsOneWidget);
      expect(find.text('Try again'), findsOneWidget);
      expect(find.byType(Composer), findsNothing);
    });

    testWidgets('Play again appears only with a live match', (tester) async {
      final client = _FakeChat(head: _header(matchId: null));
      final c = _controller(client);
      await tester.pumpWidget(
        _wrap(
          ConversationScreen(controller: c, onBack: () {}, onPlayAgain: (_) {}),
        ),
      );
      await tester.pumpAndSettle();
      // Absent rather than disabled: a control that does nothing is worse than
      // a surface that does not claim it.
      expect(find.text('Play again'), findsNothing);

      client.head = _header(matchId: 'aaaaaaaa-0000-4000-8000-00000000000a');
      await c.resume();
      await tester.pumpAndSettle();
      expect(find.text('Play again'), findsOneWidget);
    });

    testWidgets('every message carries a screen-reader sentence', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final client = _FakeChat()
        ..stored.addAll([
          _msg(1, sender: _them, body: 'their line'),
          _msg(2, sender: 'me', body: 'my line'),
        ]);
      final c = _controller(client);
      await tester.pumpWidget(
        _wrap(ConversationScreen(controller: c, onBack: () {})),
      );
      await tester.pumpAndSettle();

      // ONE sentence per bubble, with the speaker inside it. Not a name glued
      // to a body: who is speaking changes the grammar of the sentence in
      // French.
      expect(find.bySemanticsLabel('Bo said: their line'), findsOneWidget);
      expect(find.bySemanticsLabel('You said: my line'), findsOneWidget);
      // And the composer is labelled: an unlabelled field is announced as
      // "edit box".
      expect(find.bySemanticsLabel('Write a message'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('the surface holds at 180% text', (tester) async {
      tester.view.physicalSize = const Size(390 * 3, 844 * 3);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.reset);

      final client = _FakeChat()
        ..stored.addAll([
          for (var i = 1; i <= 6; i++) _msg(i, body: 'line $i'),
        ]);
      final c = _controller(client);
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(1.8)),
          child: _wrap(ConversationScreen(controller: c, onBack: () {})),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    });
  });
}
