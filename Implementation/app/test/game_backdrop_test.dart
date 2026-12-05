/// The backdrop slots: one per game, supplied rather than designed.
///
/// Backdrop art is dropped into `assets/backdrops/` and picked up by the build
/// (product owner, 2026-11-11). Three things have to stay true for that to be a
/// slot rather than a new way to break the renderers:
///
/// * **One slot per game.** A single shared backdrop would put the same room
///   behind all five and erase the composition axis the four-axis test reads
///   (rule 4, rule 79, M2 §2.6).
/// * **An empty slot says so, and says nothing to a screen reader.** The marker
///   is for whoever is supplying the art; a player is not being told that a file
///   is missing.
/// * **Geometry is never scenery.** A renderer steps its *room* aside for
///   supplied art and keeps the axis, the seam and the light the gesture is
///   aimed at. A backdrop that could take the mirror line away with it would
///   make the game unplayable by dropping in a photograph.
library;

import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twinnin/features/play/stage/game_backdrop.dart';

/// The slot resolves against the real asset bundle, so nothing is stubbed here:
/// what these tests see is what a build sees.
Widget wrap(Widget child) => Directionality(
  textDirection: TextDirection.ltr,
  child: MediaQuery(data: const MediaQueryData(), child: child),
);

void main() {
  test('every game has its own slot, and no two share a path', () {
    final paths = {for (final slot in BackdropSlot.values) slot.path};
    expect(paths.length, BackdropSlot.values.length);
    expect(
      BackdropSlot.values.length,
      5,
      reason: 'five MVP games, five slots (FDD 5.7)',
    );
    for (final path in paths) {
      expect(path, startsWith('assets/backdrops/'));
      expect(path, endsWith('.png'));
    }
  });

  testWidgets('an empty slot is marked, names its path, and is not announced', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      wrap(
        const GameBackdrop(
          slot: BackdropSlot.guessMe,
          child: Text('the game', textDirection: TextDirection.ltr),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.textContaining('assets/backdrops/guess_me.png'),
      findsOneWidget,
    );
    // The marker is for the person supplying art, so it carries no semantics —
    // and the game underneath keeps its own.
    expect(
      find.bySemanticsLabel(RegExp('backdrops')),
      findsNothing,
      reason: 'an absent art file is not something a player is told about',
    );
    expect(find.text('the game'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('with no art supplied, a renderer paints its own room', (
    tester,
  ) async {
    late bool hasImage;
    await tester.pumpWidget(
      wrap(
        GameBackdrop(
          slot: BackdropSlot.guessMe,
          child: Builder(
            builder: (context) {
              hasImage = GameBackdropScope.of(context);
              return const SizedBox.shrink();
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      hasImage,
      isFalse,
      reason:
          'the slots ship empty; the renderers are unchanged until art lands',
    );
  });

  test('the empty-slot marker is withheld from the silhouette build', () {
    // The flag is compiled in, so this asserts the rule the widget follows
    // rather than toggling it: a standard build marks the slot, and the
    // silhouette build — whose whole point is that there is no text to read —
    // must not have a sentence laid across it (M2 §2.6).
    expect(
      File('lib/features/play/stage/game_backdrop.dart').readAsStringSync(),
      contains('if (ReviewFlags.silhouette) return const SizedBox.shrink();'),
    );
  });

  testWidgets('the marker gives way at accessibility text sizes', (t) async {
    // FOUND ON A DEVICE at 180%: the prompt grew into the marker and the two
    // overlapped. A note addressed to whoever supplies the art is the first
    // thing that should yield when the player needs the space.
    await t.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(1.8)),
          child: const GameBackdrop(
            slot: BackdropSlot.redGreenFlag,
            child: Text('the game', textDirection: TextDirection.ltr),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.textContaining('Backdrop slot'), findsNothing);
    expect(find.text('the game'), findsOneWidget);
  });

  testWidgets('a painter built outside a stage gets the unsupplied case', (
    tester,
  ) async {
    late bool hasImage;
    await tester.pumpWidget(
      wrap(
        Builder(
          builder: (context) {
            hasImage = GameBackdropScope.of(context);
            return const SizedBox.shrink();
          },
        ),
      ),
    );
    expect(
      hasImage,
      isFalse,
      reason: 'no scope above means paint everything, never paint nothing',
    );
  });
}
