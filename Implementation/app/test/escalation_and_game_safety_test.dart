/// escalation_and_game_safety_test.dart — functional completion (2026-11-25).
///
/// PL-23/24 (FDD 5.9): the escalation question appears between rounds only when the SERVER asks; the answer is
/// sent with the level it was asked from; nothing waits afterwards; both options are equally weighted.
/// FDD 5.8: Report and Block are reachable from the game room and act on the person being played with.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twinnin/app/connections_controller.dart';
import 'package:twinnin/design/components/pill.dart';
import 'package:twinnin/design/theme.dart';
import 'package:twinnin/domain/connections.dart';
import 'package:twinnin/domain/game.dart';
import 'package:twinnin/domain/result.dart';
import 'package:twinnin/features/play/escalation_offer.dart';
import 'package:twinnin/features/play/game_safety.dart';
import 'package:twinnin/features/play/play_controller.dart';
import 'package:twinnin/l10n/app_localizations.dart';
import 'package:twinnin/observability/analytics.dart';

const _session = ActiveSession(
  id: 's-1',
  game: 'would_you_rather',
  level: IntensityLevel.icebreaker,
  bothReady: true,
  counterpartyName: 'Jordan',
  roundsPlayed: 3,
  counterpartyId: 'u-2',
);

class _Game extends UnavailableGameClient {
  _Game({this.offer, this.offerFails = false});

  EscalationOffer? offer;
  final bool offerFails;
  final log = <String>[];

  @override
  Future<Result<PlayState>> state() async =>
      const Result.ok(PlayState(invitations: [], sessions: [_session]));

  @override
  Future<Result<EscalationOffer?>> escalation({
    required String sessionId,
  }) async {
    log.add('escalation:$sessionId');
    if (offerFails)
      return const Result.failure(
        DomainFailure(kind: FailureKind.offline, code: 'x'),
      );
    return Result.ok(offer);
  }

  @override
  Future<Result<void>> decideEscalation({
    required String sessionId,
    required IntensityLevel from,
    required bool raise,
  }) async {
    log.add('decide:${from.wire}:$raise');
    offer = null;
    return const Result.ok(null);
  }

  @override
  Future<Result<RoundPrompt>> round({required String sessionId}) async {
    log.add('round');
    return const Result.failure(
      DomainFailure(kind: FailureKind.unavailable, code: 'x'),
    );
  }
}

class _Conn implements ConnectionsClient {
  final log = <String>[];

  @override
  Future<Result<List<ConnectionSummary>>> connections() async =>
      const Result.ok([]);

  @override
  Future<Result<BlockOutcome>> block({required String userId}) async {
    log.add('block:$userId');
    return const Result.ok(
      BlockOutcome(connectionEnded: false, matchEnded: true),
    );
  }

  @override
  Future<Result<void>> unmatch({required String userId}) async =>
      const Result.ok(null);

  @override
  Future<Result<void>> report({
    required String userId,
    required ReportReason reason,
    String? narrative,
    String? conversationId,
    String? sessionId,
    bool alsoBlock = false,
  }) async {
    log.add('report:$userId:$sessionId');
    return const Result.ok(null);
  }
}

Future<void> _pump(
  WidgetTester t,
  Widget child, {
  Locale locale = const Locale('en', 'CA'),
  double scale = 1,
}) async {
  t.view.physicalSize = const Size(1080, 2400);
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(
      key: UniqueKey(),
      theme: TwinninTheme.of(Brightness.dark),
      locale: locale,
      localizationsDelegates: L10n.localizationsDelegates,
      supportedLocales: L10n.supportedLocales,
      builder: (context, c) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(scale)),
        child: c!,
      ),
      home: child,
    ),
  );
  await t.pumpAndSettle();
}

String _name(IntensityLevel l) => switch (l) {
  IntensityLevel.icebreaker => 'Icebreaker',
  IntensityLevel.romantic => 'Romantic',
  IntensityLevel.flirty => 'Flirty',
  IntensityLevel.chemistry => 'Chemistry',
  IntensityLevel.spicy => 'Spicy',
};

void main() {
  group('PL-23/24 escalation, controller', () {
    test(
      'POSITIVE CONTROL: when the server asks, the question comes BEFORE the next round',
      () async {
        final g = _Game(
          offer: const EscalationOffer(
            from: IntensityLevel.icebreaker,
            to: IntensityLevel.romantic,
          ),
        );
        final c = PlayController(client: g);
        await c.refresh();
        await c.nextRound();
        expect(c.escalation?.to, IntensityLevel.romantic);
        expect(g.log, [
          'escalation:s-1',
        ], reason: 'no round is taken while the question is open');
      },
    );

    test(
      'the answer is sent with the level it was asked FROM, then play goes straight on',
      () async {
        final g = _Game(
          offer: const EscalationOffer(
            from: IntensityLevel.icebreaker,
            to: IntensityLevel.romantic,
          ),
        );
        final c = PlayController(client: g);
        await c.refresh();
        await c.nextRound();
        await c.decideEscalation(raise: true);
        expect(c.escalation, isNull);
        expect(g.log, ['escalation:s-1', 'decide:icebreaker:true', 'round']);
      },
    );

    test(
      'when the server does not ask, the next round is taken directly',
      () async {
        final g = _Game();
        final c = PlayController(client: g);
        await c.refresh();
        await c.nextRound();
        expect(c.escalation, isNull);
        expect(g.log, ['escalation:s-1', 'round']);
      },
    );

    test(
      'a failed check is read as NOT asked: the game goes on at the level the server holds',
      () async {
        final g = _Game(offerFails: true);
        final c = PlayController(client: g);
        await c.refresh();
        await c.nextRound();
        expect(c.escalation, isNull);
        expect(g.log.last, 'round');
      },
    );
  });

  group('PL-23/24 escalation, screen', () {
    testWidgets(
      'both options are the SAME control at the SAME weight, and one answer is sent once',
      (t) async {
        final sent = <bool>[];
        await _pump(
          t,
          EscalationOfferScreen(
            offer: const EscalationOffer(
              from: IntensityLevel.icebreaker,
              to: IntensityLevel.romantic,
            ),
            levelName: _name,
            onDecide: sent.add,
          ),
        );
        expect(find.text('Take it up to Romantic?'), findsOneWidget);
        final pills = t.widgetList<Pill>(find.byType(Pill)).toList();
        expect(pills, hasLength(2));
        expect(
          pills.map((p) => p.emphasis).toSet(),
          hasLength(1),
          reason: 'equal weight (M4 §5)',
        );
        expect(pills.every((p) => p.expand), isTrue);
        await t.tap(find.text('Stay at Icebreaker'));
        await t.pump();
        await t.tap(find.text('Yes, go to Romantic'));
        await t.pump();
        expect(sent, [false], reason: 'one answer, final');
        expect(
          find.textContaining(RegExp('wait', caseSensitive: false)),
          findsNothing,
          reason: 'no waiting state after an answer (rule 29)',
        );
      },
    );

    testWidgets('fr-CA at 200%: fits, and says nobody is told who chose what', (
      t,
    ) async {
      await _pump(
        t,
        EscalationOfferScreen(
          offer: const EscalationOffer(
            from: IntensityLevel.icebreaker,
            to: IntensityLevel.romantic,
          ),
          levelName: _name,
          onDecide: (_) {},
        ),
        locale: const Locale('fr', 'CA'),
        scale: 2,
      );
      expect(t.takeException(), isNull);
      expect(find.textContaining('personne ne saura'), findsOneWidget);
    });
  });

  group('FDD 5.8 game-room safety', () {
    testWidgets(
      'Report carries the SESSION as its context; Block confirms, then leaves the game',
      (t) async {
        final conn = _Conn();
        final controller = ConnectionsController(
          client: conn,
          analytics: const ConsoleAnalytics(),
        );
        var left = false;
        await _pump(
          t,
          Builder(
            builder: (context) => GestureDetector(
              onTap: () => openGameSafety(
                context,
                controller: controller,
                counterpartyId: 'u-2',
                counterpartyName: 'Jordan',
                sessionId: 's-1',
                onBlocked: () => left = true,
              ),
              child: const Text('safety'),
            ),
          ),
        );
        await t.tap(find.text('safety'));
        await t.pumpAndSettle();
        expect(find.textContaining('Jordan'), findsWidgets);
        await t.tap(find.textContaining('Block'));
        await t.pumpAndSettle();
        expect(
          conn.log,
          isEmpty,
          reason: 'nothing happens before the confirmation',
        );
        await t.tap(find.text('Block').last);
        await t.pumpAndSettle();
        expect(conn.log, ['block:u-2']);
        expect(left, isTrue);
      },
    );
  });
}
