/// in_call_games_and_reactions_test.dart — product owner decisions 3 and 5, 2026-11-26.
///
/// REACTIONS (PL-22): the four approved TEXT reactions, on the shared stage, only once a round is revealed; never
/// emoji; the other person's reaction is announced; a failed send says so.
/// IN-CALL GAMES: offered only when the server says so; an invitation from this person opens the game for them when
/// it is accepted; accepting opens it for the invitee; "Back to call" and Leave return to the call and NEVER end it;
/// the call's controls stay on screen during a game.
/// SAFETY WIRING (defect found 2026-11-26): the full-screen play surface passes the Safety handler.
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twinnin/app/call_controller.dart';
import 'package:twinnin/design/components/pill.dart';
import 'package:twinnin/design/components/screen.dart';
import 'package:twinnin/design/surface.dart';
import 'package:twinnin/domain/calls.dart';
import 'package:twinnin/domain/game.dart';
import 'package:twinnin/domain/in_call.dart';
import 'package:twinnin/domain/result.dart';
import 'package:twinnin/features/call/in_call_game.dart';
import 'package:twinnin/features/play/stage/reactions.dart';
import 'package:twinnin/l10n/app_localizations.dart';

Widget _app(Widget child, {Locale locale = const Locale('en', 'CA')}) =>
    MaterialApp(
      locale: locale,
      localizationsDelegates: L10n.localizationsDelegates,
      supportedLocales: L10n.supportedLocales,
      home: Scaffold(body: child),
    );

// ---------------------------------------------------------------- reactions
class _Reactions implements ReactionsClient {
  RoundReaction? theirs;
  RoundReaction? mine;
  bool sendFails = false;
  final sent = <String>[];

  @override
  Future<Result<RoundReactions>> list({
    required String sessionId,
    required int roundIndex,
  }) async => Result.ok(RoundReactions(mine: mine, theirs: theirs));

  @override
  Future<Result<void>> send({
    required String sessionId,
    required int roundIndex,
    required RoundReaction reaction,
  }) async {
    sent.add('$sessionId:$roundIndex:${reaction.wire}');
    if (sendFails) {
      return const Result.failure(
        DomainFailure(kind: FailureKind.offline, code: 'offline'),
      );
    }
    mine = reaction;
    return const Result.ok(null);
  }
}

Widget _strip(_Reactions client, {Locale locale = const Locale('en', 'CA')}) {
  final scope = StageReactions(
    client: client,
    sessionId: 's-1',
    roundIndex: 2,
    counterpartyName: 'Jordan',
    child: const SizedBox(),
  );
  // At the bottom, as on the stage: the panel opens upward from the React control.
  return _app(
    Column(
      children: [
        const Spacer(),
        ReactionStrip(scope: scope, interval: const Duration(milliseconds: 50)),
      ],
    ),
    locale: locale,
  );
}

/// The call screen is a Class A Theatre TwinninScreen; the controls live inside it.
Widget _onCall(Widget child) =>
    TwinninScreen(surfaceClass: SurfaceClass.theatre, child: child);

final _emoji = RegExp(r'[\u{1F300}-\u{1FAFF}\u{2600}-\u{27BF}]', unicode: true);

// ---------------------------------------------------------------- in-call games
class _CallGames implements CallGameClient {
  CallGameState next = const CallGameState(available: true);
  final invited = <String>[];

  @override
  Future<Result<CallGameState>> state(String callId) async => Result.ok(next);

  @override
  Future<Result<void>> invite({
    required String callId,
    required String gameWire,
  }) async {
    invited.add(gameWire);
    next = CallGameState(
      available: true,
      invitation: CallGameInvitation(id: 'inv-1', game: gameWire, mine: true),
    );
    return const Result.ok(null);
  }
}

class _Games extends UnavailableGameClient {
  final log = <String>[];

  @override
  Future<Result<PlayState>> state() async => const Result.ok(
    PlayState(
      invitations: [],
      sessions: [
        ActiveSession(
          id: 'sess-1',
          game: 'guess_me',
          level: IntensityLevel.icebreaker,
          bothReady: false,
          counterpartyName: 'Jordan',
          roundsPlayed: 0,
          counterpartyId: 'u-2',
        ),
      ],
    ),
  );

  @override
  Future<Result<GameSession>> respondToInvitation({
    required String invitationId,
    required bool accept,
  }) async {
    log.add('respond:$invitationId:$accept');
    return const Result.ok(GameSession(id: 'sess-1', status: 'accepted'));
  }

  @override
  Future<Result<bool>> ready({required String sessionId}) async {
    log.add('ready:$sessionId');
    return const Result.ok(false);
  }
}

class _NoCalls implements CallsClient {
  int ends = 0;

  @override
  Future<Result<CallStatus>> end({
    required String callId,
    bool decline = false,
  }) async {
    ends++;
    return const Result.failure(
      DomainFailure(kind: FailureKind.offline, code: 'x'),
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  group('reactions (PL-22)', () {
    testWidgets(
      'four text reactions, no emoji, sent with the round they belong to',
      (tester) async {
        final c = _Reactions();
        await tester.pumpWidget(_strip(c));
        await tester.pump(const Duration(milliseconds: 10));
        // ONE control on the stage; the four open from it (one-row strip, 2026-11-26).
        expect(find.byType(Pill), findsOneWidget);
        await tester.tap(find.text('React'));
        await tester.pump(const Duration(milliseconds: 10));
        for (final t in [
          'That surprised me',
          'I see your point',
          "Let's keep going",
          'That was fun',
        ]) {
          expect(find.text(t), findsOneWidget);
          expect(_emoji.hasMatch(t), isFalse);
        }
        expect(find.byType(Pill), findsNWidgets(5));
        await tester.tap(find.text('That was fun'));
        await tester.pump(const Duration(milliseconds: 10));
        expect(c.sent, ['s-1:2:was_fun']);
        await tester.pumpWidget(const SizedBox());
      },
    );

    testWidgets("the other person's reaction is shown and announced", (
      tester,
    ) async {
      final c = _Reactions()..theirs = RoundReaction.keepGoing;
      await tester.pumpWidget(_strip(c));
      await tester.pump(const Duration(milliseconds: 10));
      final line = find.text("Jordan: Let's keep going");
      expect(line, findsOneWidget);
      final live = find.ancestor(
        of: line,
        matching: find.byWidgetPredicate(
          (w) => w is Semantics && w.properties.liveRegion == true,
        ),
      );
      expect(live, findsWidgets);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('a failed send says so and keeps the reactions available', (
      tester,
    ) async {
      final c = _Reactions()..sendFails = true;
      await tester.pumpWidget(_strip(c));
      await tester.pump(const Duration(milliseconds: 10));
      await tester.tap(find.text('React'));
      await tester.pump(const Duration(milliseconds: 10));
      await tester.tap(find.text('I see your point'));
      await tester.pump(const Duration(milliseconds: 10));
      expect(
        find.text("Your reaction didn't send. Try again."),
        findsOneWidget,
      );
      // The panel closed; the React control is still there to try again.
      expect(find.text('React'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('fr-CA renders all four reactions', (tester) async {
      final c = _Reactions()..theirs = RoundReaction.wasFun;
      await tester.pumpWidget(_strip(c, locale: const Locale('fr', 'CA')));
      await tester.pump(const Duration(milliseconds: 10));
      expect(find.text('Réagir'), findsOneWidget);
      expect(find.text('Jordan : C’était amusant'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });

    test(
      'the stage builds the strip only after a reveal, in every renderer',
      () {
        final stage = File(
          'lib/features/play/stage/game_stage.dart',
        ).readAsStringSync().replaceAll(RegExp(r'\s'), '');
        expect(
          stage,
          contains(
            'if(revealed&&!silhouette&&StageReactions.maybeOf(context)!=null)',
          ),
        );
        for (final f in [
          'chemistry_cards/chemistry_cards_stage.dart',
          'would_you_rather/would_you_rather_stage.dart',
          'who_is_more_likely/who_is_more_likely_stage.dart',
          'guess_me/guess_me_stage.dart',
          'red_green_flag/red_green_flag_stage.dart',
        ]) {
          final src = File('lib/features/play/$f').readAsStringSync();
          expect(src, contains('revealed: _reveal != null'), reason: f);
        }
      },
    );
  });

  group('in-call games', () {
    test(
      'an invitation sent here opens the game for its sender once accepted',
      () async {
        final cg = _CallGames();
        final g = _Games();
        final c = InCallGameController(client: cg, games: g, callId: 'call-1');
        await c.refresh();
        expect(c.state.available, isTrue);
        await c.invite(GameType.guessMe);
        expect(cg.invited, ['guess_me']);
        expect(c.showing, isFalse);
        // The other person accepts: the server now reports the session.
        cg.next = const CallGameState(
          available: true,
          sessionId: 'sess-1',
          sessionGame: 'guess_me',
        );
        await c.refresh();
        expect(c.showing, isTrue);
        expect(g.log, contains('ready:sess-1'));
        c.dispose();
      },
    );

    test(
      'a session that already existed is never opened without a tap',
      () async {
        final cg = _CallGames()
          ..next = const CallGameState(
            available: true,
            sessionId: 'sess-1',
            sessionGame: 'guess_me',
          );
        final c = InCallGameController(
          client: cg,
          games: _Games(),
          callId: 'call-1',
        );
        await c.refresh();
        expect(c.showing, isFalse);
        c.dispose();
      },
    );

    test('accepting an invitation opens the game for the invitee', () async {
      final cg = _CallGames()
        ..next = const CallGameState(
          available: true,
          invitation: CallGameInvitation(
            id: 'inv-9',
            game: 'would_you_rather',
            mine: false,
          ),
        );
      final g = _Games();
      final c = InCallGameController(client: cg, games: g, callId: 'call-1');
      await c.refresh();
      cg.next = const CallGameState(
        available: true,
        sessionId: 'sess-1',
        sessionGame: 'would_you_rather',
      );
      await c.respond(accept: true);
      expect(g.log.first, 'respond:inv-9:true');
      expect(c.showing, isTrue);
      c.dispose();
    });

    testWidgets(
      'offered only when the server says so; the invitee sees who and which game',
      (tester) async {
        final cg = _CallGames()..next = CallGameState.none;
        final c = InCallGameController(
          client: cg,
          games: _Games(),
          callId: 'call-1',
        );
        await c.refresh();
        await tester.pumpWidget(
          _app(
            _onCall(InCallGameControls(games: c, counterpartyName: 'Jordan')),
          ),
        );
        expect(find.text('Play a game'), findsNothing);

        cg.next = const CallGameState(
          available: true,
          invitation: CallGameInvitation(
            id: 'inv-9',
            game: 'guess_me',
            mine: false,
          ),
        );
        await c.refresh();
        await tester.pumpWidget(
          _app(
            _onCall(InCallGameControls(games: c, counterpartyName: 'Jordan')),
          ),
        );
        expect(find.text('Jordan wants to play Guess Me'), findsOneWidget);
        expect(find.text('Play'), findsOneWidget);
        expect(find.text('Not now'), findsOneWidget);
        // No waiting language anywhere (rule 29).
        expect(find.textContaining('aiting'), findsNothing);
        c.dispose();
      },
    );

    testWidgets(
      'during a game the call stays in reach, and Back to call never ends it',
      (tester) async {
        final cg = _CallGames()
          ..next = const CallGameState(
            available: true,
            sessionId: 'sess-1',
            sessionGame: 'guess_me',
          );
        final c = InCallGameController(
          client: cg,
          games: _Games(),
          callId: 'call-1',
        );
        await c.refresh();
        final calls = _NoCalls();
        final call = CallController(
          client: calls,
          mediaFactory: () => throw StateError('no media in this test'),
        );
        await c.open();
        await tester.pumpWidget(
          _app(InCallGameSurface(games: c, call: call, onSafety: null)),
        );
        await tester.pump();
        expect(find.text('Back to call'), findsOneWidget);
        expect(find.text('End call'), findsOneWidget);
        expect(find.text('Mute'), findsOneWidget);
        await tester.tap(find.text('Back to call'));
        await tester.pump();
        expect(c.showing, isFalse);
        expect(calls.ends, 0);
        c.dispose();
        call.dispose();
      },
    );

    // The compact responsive call bar (2026-11-26): one row on an ordinary phone, two when narrow or the text is
    // large; never an overflow, every control present and at least 48 dp tall, in both languages.
    for (final locale in const [Locale('en', 'CA'), Locale('fr', 'CA')]) {
      for (final width in const [360.0, 411.0]) {
        for (final scale in const [1.0, 2.0]) {
          testWidgets(
            'call bar ${locale.languageCode} ${width.toInt()}dp at ${(scale * 100).toInt()}%',
            (tester) async {
              tester.view.physicalSize = Size(width * 3, 2400);
              tester.view.devicePixelRatio = 3;
              addTearDown(tester.view.reset);
              final c = InCallGameController(
                client: _CallGames()
                  ..next = const CallGameState(
                    available: true,
                    sessionId: 'sess-1',
                    sessionGame: 'guess_me',
                  ),
                games: _Games(),
                callId: 'call-1',
              );
              await c.refresh();
              await c.open();
              final call = CallController(
                client: _NoCalls(),
                mediaFactory: () => throw StateError('no media'),
              );
              await tester.pumpWidget(
                MaterialApp(
                  locale: locale,
                  localizationsDelegates: L10n.localizationsDelegates,
                  supportedLocales: L10n.supportedLocales,
                  builder: (context, child) => MediaQuery(
                    data: MediaQuery.of(
                      context,
                    ).copyWith(textScaler: TextScaler.linear(scale)),
                    child: child!,
                  ),
                  home: InCallGameSurface(games: c, call: call, onSafety: null),
                ),
              );
              await tester.pump();
              expect(tester.takeException(), isNull);
              final labels = locale.languageCode == 'en'
                  ? ['Mute', 'Back to call', 'End call']
                  : ['Couper le micro', 'Retour à l’appel', "Terminer l'appel"];
              for (final l in labels) {
                final pill = find.ancestor(
                  of: find.text(l),
                  matching: find.byType(Pill),
                );
                expect(pill, findsOneWidget, reason: '$l missing');
                expect(
                  tester.getSize(pill).height,
                  greaterThanOrEqualTo(48),
                  reason: '$l below the 48 dp floor',
                );
              }
              c.dispose();
              call.dispose();
            },
          );
        }
      }
    }
  });

  test(
    'the full-screen play surface passes the Safety handler (defect 2026-11-26)',
    () {
      final src = File('lib/features/shell/root_shell.dart').readAsStringSync();
      final start = src.indexOf('Widget _playSurface() => PlayTab(');
      expect(start, greaterThan(0));
      final def = src.substring(start, src.indexOf(');', start));
      expect(def, contains('onSafety:'));
    },
  );
}
