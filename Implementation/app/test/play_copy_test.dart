/// M11-D: the Play tab's copy lives in the catalogue, not in the widget.
///
/// The French emulator pass found the Play tab speaking English to a French player: 21 sentences were
/// literals in `play_tab.dart` and `play_controller.dart`, so no catalogue-based check could see them.
/// They now come from the catalogue with product-owner-approved French, as do the three refusal
/// notices found on the way (24 in all). This test fails if any user-facing literal appears in these
/// files again; [_pending] is empty and anything added to it needs its own approval.
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twinnin/design/components/screen.dart';
import 'package:twinnin/design/surface.dart';
import 'package:twinnin/design/theme.dart';
import 'package:twinnin/domain/discovery.dart';
import 'package:twinnin/domain/game.dart';
import 'package:twinnin/domain/result.dart';
import 'package:twinnin/features/play/play_controller.dart';
import 'package:twinnin/features/play/play_tab.dart';
import 'package:twinnin/l10n/app_localizations.dart';

/// Awaiting approved fr-CA. EMPTY since M11-D closed (2026-11-19): all 24 Play strings are catalogued
/// with approved French. Anything added here is a regression that needs its own approval.
const _pending = <String>{};

/// Game TITLES in `gameName()`: not translated until approved fr-CA game names exist (product owner,
/// 2026-11-19). Not copy awaiting French — a decision.
const _titles = {
  'Chemistry Cards',
  'Would You Rather',
  'Who Is More Likely',
  'Guess Me',
  'Red Flag, Green Flag',
};

/// A single-quoted literal that reads as copy: two words, an ellipsis, or an uppercase caption.
final _copy = RegExp(
  r"'([^'\\\n]*(?:[A-Za-z]{2,} [A-Za-z]{2,}|…)[^'\\\n]*|[A-Z]{3,}(?: [A-Z]+)*)'",
);

List<String> _literals(String path) {
  final out = <String>[];
  for (final line in File(path).readAsLinesSync()) {
    final t = line.trimLeft();
    if (t.startsWith('//') || t.startsWith('*') || t.startsWith('import ')) {
      continue;
    }
    for (final m in _copy.allMatches(line)) {
      out.add(m.group(1)!);
    }
  }
  return out;
}

class _Lobby extends UnavailableGameClient {
  const _Lobby({this.sessions = const []});
  final List<ActiveSession> sessions;
  @override
  Future<Result<PlayState>> state() async =>
      Result.ok(PlayState(invitations: const [], sessions: sessions));
}

Future<void> _pump(
  WidgetTester t,
  PlayController c,
  Locale locale, {
  List<MatchSummary> matches = const [],
}) async {
  t.view.physicalSize = const Size(390 * 3, 844 * 3);
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(
      key: UniqueKey(),
      theme: TwinninTheme.of(Brightness.light),
      locale: locale,
      localizationsDelegates: L10n.localizationsDelegates,
      supportedLocales: L10n.supportedLocales,
      home: TwinninScreen(
        surfaceClass: SurfaceClass.workshop,
        child: PlayTab(controller: c, matches: () async => Result.ok(matches)),
      ),
    ),
  );
  await t.pump(const Duration(milliseconds: 200));
}

void main() {
  test(
    'no user-facing English literal is left in the Play files, beyond the pending three',
    () {
      final found = [
        ..._literals('lib/features/play/play_tab.dart'),
        ..._literals('lib/features/play/play_controller.dart'),
      ];
      final unexpected = found
          .where((s) => !_pending.contains(s) && !_titles.contains(s))
          .toList();
      expect(
        unexpected,
        isEmpty,
        reason:
            'move these into the catalogue with approved French: $unexpected',
      );
      // Positive control: the scanner DOES see literals — the game titles, which stay English by
      // decision — so an empty result above cannot come from a scanner that sees nothing.
      expect(found.toSet(), containsAll(_titles));
    },
  );

  testWidgets('the lobby is French for a French player', (t) async {
    final c = PlayController(client: const _Lobby());
    await c.refresh();
    await _pump(t, c, const Locale('fr', 'CA'));
    expect(find.text('Des jeux pensés pour deux'), findsOneWidget);
    expect(
      find.textContaining('avec qui vous avez fait un match'),
      findsOneWidget,
    );
    expect(
      find.text(
        'Personne avec qui jouer pour l\'instant. Vos matchs apparaîtront ici.',
      ),
      findsOneWidget,
    );
    expect(find.text('Games built for two'), findsNothing);
    await t.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'positive control: the same lobby is English for an English player',
    (t) async {
      final c = PlayController(client: const _Lobby());
      await c.refresh();
      await _pump(t, c, const Locale('en', 'CA'));
      expect(find.text('Games built for two'), findsOneWidget);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'an in-progress game reads in French, game name and player intact',
    (t) async {
      final c = PlayController(
        client: const _Lobby(
          sessions: [
            ActiveSession(
              id: 's',
              game: 'would_you_rather',
              level: IntensityLevel.icebreaker,
              bothReady: false,
              counterpartyName: 'Gabrielle',
              roundsPlayed: 0,
            ),
          ],
        ),
      );
      await c.refresh();
      await _pump(t, c, const Locale('fr', 'CA'));
      expect(find.text('EN COURS'), findsOneWidget);
      expect(
        find.text('Would You Rather avec Gabrielle'),
        findsOneWidget,
        reason: 'titles are not translated',
      );
      expect(find.text('Touchez quand vous voulez commencer'), findsOneWidget);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('notices are typed and rendered in the reader\'s language', (
    t,
  ) async {
    late L10n fr;
    await t.pumpWidget(
      Localizations(
        locale: const Locale('fr', 'CA'),
        delegates: L10n.localizationsDelegates,
        child: Builder(
          builder: (context) {
            fr = L10n.of(context);
            return const SizedBox();
          },
        ),
      ),
    );
    expect(
      playNoticeText(
        fr,
        const PlayNotice(PlayNoticeKind.waitingReady, 'Gabrielle'),
      ),
      'En attente que Gabrielle soit disponible pour jouer',
    );
    expect(
      playNoticeText(fr, const PlayNotice(PlayNoticeKind.notAvailable)),
      'Ce n\'est pas disponible.',
    );
    expect(
      playNoticeText(fr, const PlayNotice(PlayNoticeKind.offline)),
      'Vous êtes hors ligne.',
    );
    // The three approved last (M11-D close).
    expect(
      playNoticeText(fr, const PlayNotice(PlayNoticeKind.alreadyInProgress)),
      'Vous avez déjà une partie en cours avec cette personne.',
    );
    expect(
      playNoticeText(fr, const PlayNotice(PlayNoticeKind.sessionNotPermitted)),
      'Cette partie ne peut pas continuer.',
    );
    expect(
      playNoticeText(fr, const PlayNotice(PlayNoticeKind.answerLocked)),
      'Vous avez déjà déposé votre carte.',
    );
    // Every notice kind renders from the French catalogue.
    for (final k in PlayNoticeKind.values) {
      expect(
        playNoticeText(fr, PlayNotice(k, 'Gabrielle')),
        isNotEmpty,
        reason: '$k',
      );
    }
  });
}
