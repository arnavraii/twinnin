/// game_now_test.dart — FDD 5.5 / M1 PL-04..07, PL-10 (functional completion, 2026-11-25).
///
/// The client shows the server's state and decides nothing: it never names the other person on `closed`, never says
/// it is waiting for them after an answer, offers the two card answers at equal weight, and hands a started session
/// to the Play tab.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twinnin/design/components/pill.dart';
import 'package:twinnin/design/theme.dart';
import 'package:twinnin/domain/game.dart';
import 'package:twinnin/domain/result.dart';
import 'package:twinnin/features/play/game_now.dart';
import 'package:twinnin/l10n/app_localizations.dart';

class _Server implements GameNowClient {
  _Server(this.next);

  GameNowStatus next;
  final log = <String>[];

  @override
  Future<Result<GameNowStatus>> status() async => Result.ok(next);

  @override
  Future<Result<GameNowStatus>> enter(GameType game) async {
    log.add('enter:${game.wire}');
    return Result.ok(next);
  }

  @override
  Future<Result<GameNowStatus>> leave() async {
    log.add('leave');
    return const Result.ok(GameNowStatus(state: GameNowState.idle));
  }

  @override
  Future<Result<void>> respond({
    required String pairingId,
    required bool accept,
  }) async {
    log.add('respond:$pairingId:$accept');
    return const Result.ok(null);
  }
}

Future<void> _pump(
  WidgetTester t,
  GameNowController c, {
  Locale locale = const Locale('en', 'CA'),
  double scale = 1,
}) async {
  t.view.physicalSize = const Size(1080, 2400);
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(
      theme: TwinninTheme.of(Brightness.light),
      locale: locale,
      localizationsDelegates: L10n.localizationsDelegates,
      supportedLocales: L10n.supportedLocales,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(scale)),
        child: child!,
      ),
      home: GameNowScreen(
        controller: c,
        onBack: () {},
        gameName: (w) => w == 'guess_me' ? 'Guess Me' : w,
      ),
    ),
  );
  await t.pump();
  await t.pump();
}

void main() {
  test(
    'torn down while searching: polling stops and the person leaves the pool, once',
    () async {
      // 2026-11-26: a screen torn down without its route completing (sign-out rebuilds the app this way) left the
      // controller polling with nobody to dispose it.
      final s = _Server(
        const GameNowStatus(state: GameNowState.searching, game: 'guess_me'),
      );
      var polls = 0;
      final c = GameNowController(
        client: s,
        onStarted: () {},
        interval: const Duration(milliseconds: 20),
      );
      c.addListener(() => polls++);
      await c.load();
      c.detach();
      c.detach();
      final after = polls;
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(polls, after, reason: 'no polling after detach');
      expect(
        s.log.where((e) => e == 'leave').length,
        1,
        reason: 'left the pool exactly once',
      );
      c.dispose();
    },
  );

  test(
    'PAIRED CONTROL: a found card is not withdrawn from the pool by detach (it is already paired)',
    () async {
      final s = _Server(
        const GameNowStatus(
          state: GameNowState.found,
          pairingId: 'p',
          game: 'guess_me',
        ),
      );
      final c = GameNowController(
        client: s,
        onStarted: () {},
        interval: const Duration(hours: 1),
      );
      await c.load();
      c.detach();
      expect(s.log, isNot(contains('leave')));
      c.dispose();
    },
  );

  testWidgets(
    'idle: choosing a game enters the pool; searching says so honestly, with a way to stop',
    (t) async {
      final s = _Server(const GameNowStatus(state: GameNowState.idle));
      final c = GameNowController(
        client: s,
        onStarted: () {},
        interval: const Duration(hours: 1),
      );
      await _pump(t, c);
      s.next = const GameNowStatus(
        state: GameNowState.searching,
        game: 'guess_me',
      );
      await t.tap(find.text('Guess Me'));
      await t.pump();
      expect(s.log, ['enter:guess_me']);
      expect(find.text('Looking for someone to play Guess Me'), findsOneWidget);
      expect(find.text('Stop looking'), findsOneWidget);
      await t.tap(find.text('Stop looking'));
      await t.pump();
      expect(s.log.last, 'leave');
      c.dispose();
    },
  );

  testWidgets(
    'found: the card names the game and the person; both answers are the SAME control',
    (t) async {
      final s = _Server(
        const GameNowStatus(
          state: GameNowState.found,
          pairingId: 'p-1',
          game: 'guess_me',
          counterpartyName: 'Sam',
        ),
      );
      final c = GameNowController(
        client: s,
        onStarted: () {},
        interval: const Duration(hours: 1),
      );
      await _pump(t, c);
      expect(find.text('Play Guess Me with Sam?'), findsOneWidget);
      final pills = t.widgetList<Pill>(find.byType(Pill)).toList();
      expect(pills, hasLength(2));
      expect(
        pills.map((p) => p.emphasis).toSet(),
        hasLength(1),
        reason: 'declining is never the lesser choice',
      );
      s.next = const GameNowStatus(
        state: GameNowState.decided,
        pairingId: 'p-1',
        game: 'guess_me',
        counterpartyName: 'Sam',
      );
      await t.tap(find.text('Not this time'));
      await t.pump();
      await t.pump();
      expect(s.log, ['respond:p-1:false']);
      expect(
        find.textContaining(RegExp(r'wait|Sam', caseSensitive: false)),
        findsNothing,
        reason:
            'after an answer: no waiting state and no mention of the other person (rule 29)',
      );
      c.dispose();
    },
  );

  testWidgets(
    'closed: one non-attributing sentence, no name; try again returns to the game choice',
    (t) async {
      final s = _Server(
        const GameNowStatus(
          state: GameNowState.closed,
          pairingId: 'p-1',
          game: 'guess_me',
        ),
      );
      final c = GameNowController(
        client: s,
        onStarted: () {},
        interval: const Duration(hours: 1),
      );
      await _pump(t, c);
      expect(find.text("This game didn't start"), findsOneWidget);
      expect(find.textContaining('Nobody is told why'), findsOneWidget);
      await t.tap(find.text('Try again'));
      await t.pump();
      expect(find.text('Play now'), findsOneWidget);
      c.dispose();
    },
  );

  testWidgets(
    'unavailable (PL-07): a first-class surface that routes to turn-based play with a match',
    (t) async {
      final s = _Server(
        const GameNowStatus(state: GameNowState.unavailable, game: 'guess_me'),
      );
      final c = GameNowController(
        client: s,
        onStarted: () {},
        interval: const Duration(hours: 1),
      );
      await _pump(t, c, locale: const Locale('fr', 'CA'), scale: 2);
      // The product owner's FINAL fr-CA (2026-11-26) replaced the drafts this asserted; the check is unchanged —
      // the French surface renders at 200% text with nothing overflowing — and now uses the approved, longer copy.
      expect(
        find.text('Personne n’est disponible pour jouer en ce moment'),
        findsOneWidget,
      );
      expect(
        find.text('Inviter une personne avec qui vous avez un match'),
        findsOneWidget,
      );
      expect(t.takeException(), isNull);
      c.dispose();
    },
  );

  test(
    'started hands over to the Play tab exactly when the server says so',
    () async {
      var started = 0;
      final s = _Server(
        const GameNowStatus(state: GameNowState.decided, pairingId: 'p-1'),
      );
      final c = GameNowController(
        client: s,
        onStarted: () => started++,
        interval: const Duration(hours: 1),
      );
      await c.load();
      expect(started, 0);
      s.next = const GameNowStatus(
        state: GameNowState.started,
        pairingId: 'p-1',
      );
      await c.load();
      expect(started, 1);
      c.dispose();
    },
  );
}
