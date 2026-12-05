/// push_routing_test.dart — where a TAPPED notification lands (2026-11-26).
///
/// FDD 5.14: a Game Now "player found" push opens Play and the Game Now screen, which reads the card from the server —
/// the push names nobody and carries no pairing, so the screen is the only place the card can come from. The paired
/// control: a chat push still opens Connections, as M8-C shipped it.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twinnin/app/account_scope.dart';
import 'package:twinnin/app/discovery_controller.dart';
import 'package:twinnin/app/push_controller.dart';
import 'package:twinnin/app/push_offer_memory.dart';
import 'package:twinnin/design/theme.dart';
import 'package:twinnin/domain/discovery_fixtures.dart';
import 'package:twinnin/domain/eligibility.dart';
import 'package:twinnin/domain/game.dart';
import 'package:twinnin/domain/notifications.dart';
import 'package:twinnin/domain/push.dart';
import 'package:twinnin/domain/result.dart';
import 'package:twinnin/features/play/game_now.dart';
import 'package:twinnin/features/play/play_controller.dart';
import 'package:twinnin/features/shell/root_shell.dart';
import 'package:twinnin/l10n/app_localizations.dart';
import 'package:twinnin/observability/analytics.dart';

class _Tokens implements PushTokens {
  final _opens = StreamController<PushOpen>.broadcast();
  void tap(PushOpen o) => _opens.add(o);
  @override
  Future<PushPermission> requestPermission() async => PushPermission.granted;
  @override
  Future<PushPermission> currentPermission() async => PushPermission.granted;
  @override
  Future<String?> token() async => 'tok-1';
  @override
  Stream<String> get tokenRefreshes => const Stream.empty();
  @override
  Stream<PushOpen> get opens => _opens.stream;
  @override
  Stream<PushOpen> get foregroundMessages => const Stream.empty();
  @override
  Future<void> discard() async {}
}

class _Memory implements PushOfferMemory {
  @override
  Future<bool> wasOffered() async => true;
  @override
  Future<void> markOffered() async {}
}

class _Notifications implements NotificationsClient {
  @override
  Future<Result<void>> registerDevice({
    required String token,
    required String platform,
  }) async => const Result.ok(null);
  @override
  Future<Result<int>> revokeDevice({String? token}) async => const Result.ok(1);
  @override
  Future<Result<NotificationPreferences>> preferences() =>
      throw UnimplementedError();
  @override
  Future<Result<NotificationPreferences>> updatePreferences({
    bool? pushEnabled,
    String? quietStart,
    String? quietEnd,
    String? timezone,
    bool clearQuietHours = false,
  }) => throw UnimplementedError();
}

class _GameNow implements GameNowClient {
  int reads = 0;
  @override
  Future<Result<GameNowStatus>> status() async {
    reads++;
    return const Result.ok(
      GameNowStatus(
        state: GameNowState.found,
        pairingId: 'p-1',
        game: 'guess_me',
        counterpartyName: 'Jordan',
      ),
    );
  }

  @override
  Future<Result<GameNowStatus>> enter(GameType game) => status();
  @override
  Future<Result<GameNowStatus>> leave() => status();
  @override
  Future<Result<void>> respond({
    required String pairingId,
    required bool accept,
  }) async => const Result.ok(null);
}

const _eligible = EligibilityStatus(
  ageEligibility: AgeEligibilityState.eligible,
  accountVerified: true,
  photoVerification: Capability.unavailable('not_implemented_in_mvp'),
  identityVerification: Capability.unavailable('not_implemented_in_mvp'),
);

Future<(_Tokens, _GameNow)> _shell(WidgetTester t) async {
  t.view.physicalSize = const Size(1080, 2400);
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
  final tokens = _Tokens();
  final push = PushController(
    client: _Notifications(),
    factory: () async => tokens,
    offerMemory: _Memory(),
  );
  await push.enable(prompt: false);
  final discovery = DiscoveryController(
    client: FixtureDiscoveryClient(),
    analytics: const ConsoleAnalytics(),
  );
  addTearDown(discovery.dispose);
  final gameNow = _GameNow();
  await t.pumpWidget(
    AccountScope(
      client: null,
      locale: LocaleChoice(),
      signOut: () async {},
      gameNow: gameNow,
      child: MaterialApp(
        theme: TwinninTheme.of(Brightness.light),
        locale: const Locale('en', 'CA'),
        localizationsDelegates: L10n.localizationsDelegates,
        supportedLocales: L10n.supportedLocales,
        home: RootShell(
          play: PlayController(client: const UnavailableGameClient()),
          status: _eligible,
          discovery: discovery,
          onContinueSetup: () {},
          push: push,
        ),
      ),
    ),
  );
  await t.pumpAndSettle();
  return (tokens, gameNow);
}

void main() {
  testWidgets(
    'a tapped Game Now push opens Play and the Game Now card, read from the server',
    (t) async {
      final (tokens, gameNow) = await _shell(t);
      tokens.tap(const PushOpen(notificationClass: 'game_now.found'));
      await t.pump();
      for (var i = 0; i < 10; i++) {
        await t.pump(const Duration(milliseconds: 200));
      }
      expect(find.byType(GameNowScreen), findsOneWidget);
      expect(find.text('Play Guess Me with Jordan?'), findsOneWidget);
      expect(
        gameNow.reads,
        greaterThan(0),
        reason: 'the card comes from the server, never from the push',
      );
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 5));
    },
  );

  testWidgets(
    'PAIRED CONTROL: a chat push still opens Connections, not Game Now',
    (t) async {
      final (tokens, _) = await _shell(t);
      tokens.tap(
        const PushOpen(
          notificationClass: 'chat.message',
          conversationId: 'conv-1',
        ),
      );
      await t.pump();
      for (var i = 0; i < 10; i++) {
        await t.pump(const Duration(milliseconds: 200));
      }
      expect(find.byType(GameNowScreen), findsNothing);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 5));
    },
  );
}
