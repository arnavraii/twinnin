/// M11-F device-QA finding: the Play tab's invitation row was hard-coded English
/// and read "Chemistry Cards — accept" for an invitation to ANY game. It now names
/// the invitation's own game and is localised.
///
/// The Chemistry Cards case is the positive control: a row that always printed
/// one name could pass the Would You Rather case only by printing the wrong game.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twinnin/domain/game.dart';
import 'package:twinnin/domain/discovery.dart';
import 'package:twinnin/domain/result.dart';
import 'package:twinnin/features/play/play_controller.dart';
import 'package:twinnin/features/play/play_tab.dart';
import 'package:twinnin/l10n/app_localizations.dart';
import 'package:twinnin/design/surface.dart';
import 'package:twinnin/design/components/screen.dart';
import 'package:twinnin/design/theme.dart';

class _Lobby extends UnavailableGameClient {
  const _Lobby(this.invitation);

  final PendingInvitation invitation;

  @override
  Future<Result<PlayState>> state() async =>
      Result.ok(PlayState(invitations: [invitation], sessions: const []));
}

Future<void> _pump(
  WidgetTester tester,
  PendingInvitation invitation, {
  Locale locale = const Locale('en', 'CA'),
}) async {
  final controller = PlayController(client: _Lobby(invitation));
  await controller.refresh();
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: L10n.localizationsDelegates,
      supportedLocales: L10n.supportedLocales,
      locale: locale,
      theme: TwinninTheme.of(Brightness.light),
      // The Play tab's own surface class in the shell (root_shell.dart).
      home: TwinninScreen(
        surfaceClass: SurfaceClass.workshop,
        child: PlayTab(
          controller: controller,
          matches: () async => const Result.ok(<MatchSummary>[]),
        ),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 100));
}

PendingInvitation _invite(String game, {bool invitee = true}) =>
    PendingInvitation(
      id: 'inv-1',
      game: game,
      isInvitee: invitee,
      counterpartyName: 'Bo',
    );

Future<void> _done(WidgetTester tester) async {
  // Unmount so the lobby's poll timer is cancelled before the test ends.
  await tester.pumpWidget(const SizedBox.shrink());
}

void main() {
  testWidgets('a received invitation names ITS game, not Chemistry Cards', (
    tester,
  ) async {
    await _pump(tester, _invite('would_you_rather'));
    expect(find.text('Bo invited you to play'), findsOneWidget);
    expect(find.text('Would You Rather — accept'), findsOneWidget);
    expect(find.textContaining('Chemistry Cards'), findsNothing);
    await _done(tester);
  });

  testWidgets('positive control: a Chemistry Cards invitation says so', (
    tester,
  ) async {
    await _pump(tester, _invite('chemistry_cards'));
    expect(find.text('Chemistry Cards — accept'), findsOneWidget);
    await _done(tester);
  });

  testWidgets('a sent invitation names its game too', (tester) async {
    await _pump(tester, _invite('guess_me', invitee: false));
    expect(find.text('Invited Bo'), findsOneWidget);
    expect(find.text('Guess Me — waiting for them to join'), findsOneWidget);
    await _done(tester);
  });

  testWidgets('the row is localised (fr-CA)', (tester) async {
    await _pump(
      tester,
      _invite('would_you_rather'),
      locale: const Locale('fr', 'CA'),
    );
    expect(find.text('Bo vous invite à jouer'), findsOneWidget);
    expect(find.text('Would You Rather — accepter'), findsOneWidget);
    expect(find.text('Bo invited you to play'), findsNothing);
    await _done(tester);
  });
}
