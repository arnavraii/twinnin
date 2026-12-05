/// M8-A — the connection surface and the two safety controls.
///
/// What these tests hold, and why each one exists rather than being obvious:
///
///   * **Safety is reachable and never gated.** A fake client records what it
///     was asked; no test here passes an entitlement, because there is no
///     parameter that could carry one — which is the point being pinned.
///   * **The report sends a STABLE KEY, not a rendered label.** If a future
///     translation pass changed "Harassment or abuse", what reaches the server
///     must not change with it (rule 35's discipline).
///   * **A failed list is not an empty list.** Showing "nothing here yet" after
///     a network failure tells someone their connections are gone.
///   * **A connected pair appears once.** The same two people are a match AND a
///     connection; the list must not show both rows.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twinnin/app/connections_controller.dart';
import 'package:twinnin/domain/connections.dart';
import 'package:twinnin/domain/discovery.dart';
import 'package:twinnin/domain/result.dart';
import 'package:twinnin/features/connections/connection_screen.dart';
import 'package:twinnin/features/connections/connections_screen.dart';
import 'package:twinnin/features/connections/report_screen.dart';
import 'package:twinnin/design/components/screen.dart';
import 'package:twinnin/design/surface.dart';
import 'package:twinnin/l10n/app_localizations.dart';
import 'package:twinnin/observability/analytics.dart';

ConnectionSummary _connection({String name = 'Bo', String? game}) =>
    ConnectionSummary(
      id: 'c1',
      counterpartyId: 'u2',
      displayName: name,
      connectedAt: DateTime.utc(2026, 11, 14),
      conversationId: 'v1',
      carriedLevel: 'icebreaker',
      originGameType: game,
    );

MatchSummary _match({
  String id = 'm1',
  String counterparty = 'u3',
  bool connected = false,
}) => MatchSummary(
  id: id,
  counterpartyId: counterparty,
  displayName: 'Cy',
  matchedAt: DateTime.utc(2026, 11, 14),
  effectiveCeiling: IntensityLevel.icebreaker,
  connected: connected,
);

class _RecordingClient implements ConnectionsClient {
  _RecordingClient({this.fail = false});

  final bool fail;
  final List<ConnectionSummary> rows = [];

  String? blockedUser;
  ReportReason? reportedReason;
  String? reportedNarrative;
  bool? reportedAlsoBlock;
  int listCalls = 0;

  @override
  Future<Result<List<ConnectionSummary>>> connections() async {
    listCalls++;
    if (fail) {
      return Result.failure(
        const DomainFailure(kind: FailureKind.offline, code: 'offline'),
      );
    }
    return Result.ok(rows);
  }

  String? unmatchedUser;

  @override
  Future<Result<void>> unmatch({required String userId}) async {
    unmatchedUser = userId;
    return const Result.ok(null);
  }

  @override
  Future<Result<BlockOutcome>> block({required String userId}) async {
    blockedUser = userId;
    return const Result.ok(
      BlockOutcome(connectionEnded: true, matchEnded: true),
    );
  }

  @override
  Future<Result<void>> report({
    required String userId,
    required ReportReason reason,
    String? narrative,
    String? conversationId,
    String? sessionId,
    bool alsoBlock = false,
  }) async {
    reportedReason = reason;
    reportedNarrative = narrative;
    reportedAlsoBlock = alsoBlock;
    return const Result.ok(null);
  }
}

/// Every screen declares its surface class, so a test pumps one the way the
/// app does rather than dropping the widget into a bare MaterialApp.
Future<void> _pump(WidgetTester tester, Widget child) async {
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: L10n.localizationsDelegates,
      supportedLocales: L10n.supportedLocales,
      home: TwinninScreen(surfaceClass: SurfaceClass.gallery, child: child),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('a connection row opens, and carries no Play pill', (t) async {
    ConnectionSummary? opened;

    await _pump(
      t,
      ConnectionsScreen(
        matches: const [],
        connections: [_connection(game: 'would_you_rather')],
        onPlay: (_) {},
        onOpen: (c) => opened = c,
      ),
    );

    // The context line is the game it came from — not a message preview, which
    // would claim a capability that does not exist until M8-B.
    expect(find.text('From Would You Rather'), findsOneWidget);
    expect(find.text('Play'), findsNothing);

    await t.tap(find.text('Bo'));
    await t.pumpAndSettle();
    expect(opened?.counterpartyId, 'u2');
  });

  testWidgets('a connected pair is listed once, not twice', (t) async {
    await _pump(
      t,
      ConnectionsScreen(
        matches: [
          _match(counterparty: 'u2', connected: true),
          _match(id: 'm2', counterparty: 'u9'),
        ],
        connections: [_connection()],
        onPlay: (_) {},
        onOpen: (_) {},
      ),
    );

    // Bo once as a connection; Cy once as a match that is not one.
    expect(find.text('Bo'), findsOneWidget);
    expect(find.text('Play'), findsOneWidget);
  });

  testWidgets('a failed list is not an empty list', (t) async {
    var retried = false;

    await _pump(
      t,
      ConnectionsScreen(
        matches: const [],
        connections: const [],
        loadFailed: true,
        onRetry: () => retried = true,
        onPlay: (_) {},
        onOpen: (_) {},
      ),
    );

    expect(find.text('We could not load this'), findsOneWidget);
    expect(find.text('Nothing here yet'), findsNothing);

    await t.tap(find.text('Try again'));
    expect(retried, isTrue);
  });

  testWidgets('the connection surface offers block and report, named', (
    t,
  ) async {
    var blocked = false;
    var reported = false;

    await _pump(
      t,
      ConnectionScreen(
        connection: _connection(),
        onBack: () {},
        onBlock: () => blocked = true,
        onReport: () => reported = true,
      ),
    );

    // NAMED, so a mis-tap on a list is obvious before anything is confirmed.
    expect(find.text('Block Bo'), findsOneWidget);
    expect(find.text('Report Bo'), findsOneWidget);
    expect(find.text('Safety'), findsOneWidget);

    await t.tap(find.text('Block Bo'));
    await t.tap(find.text('Report Bo'));
    expect(blocked && reported, isTrue);
  });

  testWidgets('a report cannot be sent without a reason, and sends the KEY', (
    t,
  ) async {
    ReportReason? sent;
    String? sentNarrative;
    bool? sentAlsoBlock;

    await _pump(
      t,
      ReportScreen(
        displayName: 'Bo',
        onBack: () {},
        onSubmit:
            ({
              required ReportReason reason,
              String? narrative,
              required bool alsoBlock,
            }) {
              sent = reason;
              sentNarrative = narrative;
              sentAlsoBlock = alsoBlock;
            },
      ),
    );

    // Nothing chosen: pressing submit does nothing. A report with no reason is
    // an unactionable row in a safety queue.
    await t.tap(find.text('Send report'));
    await t.pumpAndSettle();
    expect(sent, isNull);

    await t.tap(find.text('Harassment or abuse'));
    await t.pumpAndSettle();
    await t.tap(find.text('Send report'));
    await t.pumpAndSettle();

    expect(sent, ReportReason.harassment);
    // THE WIRE VALUE IS THE KEY. The label above is English; this is what the
    // server receives in every locale.
    expect(sent!.key, 'harassment');
    // The narrative is optional and defaults to nothing, not to an empty
    // promise that something was written.
    expect(sentNarrative, anyOf(isNull, isEmpty));
    expect(sentAlsoBlock, isFalse);
  });

  test(
    'the controller re-reads the list after a block, never edits it',
    () async {
      final client = _RecordingClient();
      final controller = ConnectionsController(
        client: client,
        analytics: const ConsoleAnalytics(),
      );

      await controller.load();
      expect(client.listCalls, 1);

      await controller.block(userId: 'u2');

      expect(client.blockedUser, 'u2');
      // Re-read, not edited locally: a block ends the connection, closes its
      // conversation and ends the match in ONE server transaction, and a client
      // that removed the row itself would be asserting an outcome it did not
      // witness (rule 6).
      expect(client.listCalls, 2);
    },
  );

  test('a failed read reaches the controller as an error state', () async {
    final client = _RecordingClient(fail: true);
    final controller = ConnectionsController(
      client: client,
      analytics: const ConsoleAnalytics(),
    );

    await controller.load();

    // An error, NOT an empty data state. The surface renders a different thing
    // for each, and conflating them is how a network blip reads as a loss.
    expect(controller.connections, isA<AsyncError<List<ConnectionSummary>>>());
  });

  test('a report does not block unless asked', () async {
    final client = _RecordingClient();
    final controller = ConnectionsController(
      client: client,
      analytics: const ConsoleAnalytics(),
    );

    await controller.report(
      userId: 'u2',
      reason: ReportReason.spamOrScam,
      narrative: 'something happened',
    );
    expect(client.reportedAlsoBlock, isFalse);

    await controller.report(
      userId: 'u2',
      reason: ReportReason.spamOrScam,
      alsoBlock: true,
    );
    expect(client.reportedAlsoBlock, isTrue);
  });
}
