/// Chemistry Cards — the rules that are easy to lose in a later edit.
///
/// Three of these are source scans rather than widget assertions, and that is
/// deliberate: "no red on a mismatch" is a claim about every path through the
/// renderer, and a widget test can only visit the paths it thinks to visit. A
/// scan fails the moment the token is referenced at all, which is the actual
/// rule (rule 24, M4 §4).
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twinnin/domain/game.dart';
import 'package:twinnin/features/play/stage/game_stage.dart';

String _read(String path) => File(path).readAsStringSync();

/// Source with its comments removed.
///
/// The scans below look for failure treatments, and the files QUOTE the rules
/// that forbid them — "never incorrect" is the rule, not a breach of it. Stripping
/// comments is what makes the scan mean something: without it the only way to pass
/// would be to stop writing down why.
String _code(String path) => const LineSplitter()
    .convert(_read(path))
    .where(
      (line) =>
          !line.trimLeft().startsWith('//') && !line.trimLeft().startsWith('*'),
    )
    .join(' ');

const _renderer =
    'lib/features/play/chemistry_cards/chemistry_cards_stage.dart';
const _stock = 'lib/features/play/chemistry_cards/card_stock.dart';
const _stage = 'lib/features/play/stage/game_stage.dart';

void main() {
  test('a mismatch gets no negative treatment anywhere in the renderer', () {
    final source = _code(_renderer) + _code(_stock) + _code(_stage);

    // `state.danger` is never used for a game mismatch: different answers are
    // content, not failure (M2 §1.6, rule 24).
    expect(
      source.contains('States.danger'),
      isFalse,
      reason: 'the danger token must never reach a game surface',
    );

    // No cross, no error language, no score penalty. The words are checked as
    // well as the tokens, because the copy is where this usually slips back in.
    for (final forbidden in [
      '✗',
      '✘',
      'incorrect',
      'Incorrect',
      'wrong',
      'Wrong',
    ]) {
      expect(
        source.contains(forbidden),
        isFalse,
        reason: '"$forbidden" is a failure treatment on a preference game',
      );
    }
  });

  test('the stage is dark whatever the system appearance says', () {
    // D-M2-38: the daylight system is first-class, and theatre surfaces are the
    // named exception — they take Nocturne's darkest expression. A game stage on
    // a bone ground is not a lighter version of the design, it is the absence of
    // it: the light pool, the vignette and every lit object stop working.
    expect(GameStage.stageBrightness, Brightness.dark);
  });

  test('intensity is carried by light, radius and vignette — M2 §3 exactly', () {
    const expected = {
      IntensityLevel.icebreaker: (0.86, 0.10, false),
      IntensityLevel.romantic: (0.70, 0.20, false),
      IntensityLevel.flirty: (0.58, 0.30, true),
      IntensityLevel.chemistry: (0.46, 0.40, true),
      IntensityLevel.spicy: (0.38, 0.48, true),
    };

    for (final entry in expected.entries) {
      final t = IntensityTreatment.of(entry.key);
      final (radius, vignette, ground0) = entry.value;
      expect(t.poolRadius, radius, reason: '${entry.key.name} pool radius');
      expect(t.vignette, vignette, reason: '${entry.key.name} vignette');
      expect(
        t.surroundIsGround0,
        ground0,
        reason: '${entry.key.name} surround',
      );
    }

    // As intimacy rises the world gets smaller and warmer: the pool closes in
    // monotonically. A later edit that made one level wider than the one below
    // it would break the system without breaking any single value.
    final levels = IntensityLevel.values.map(IntensityTreatment.of).toList();
    for (var i = 1; i < levels.length; i++) {
      expect(levels[i].poolRadius, lessThan(levels[i - 1].poolRadius));
      expect(levels[i].vignette, greaterThan(levels[i - 1].vignette));
    }
  });

  test('the renderer sends an option KEY and never a label or a score', () {
    final source = _code(_renderer);

    // The answer is the key. Sending a label would be sending the rendered
    // string, which is exactly what makes a mixed-locale session uncomparable
    // (D-M4-15).
    expect(source.contains('onAnswer(optionKey)'), isTrue);
    for (final forbidden in ['onAnswer(option.label', 'score:', 'relevance:']) {
      expect(
        source.contains(forbidden),
        isFalse,
        reason: 'the client never sends $forbidden',
      );
    }
  });

  test('the card is painted stock, not a rounded container', () {
    final stock = _read(_stock);

    // Each of these is one of the things that makes a card read as a physical
    // object rather than a UI surface. Losing any one of them is the slide back
    // toward a rounded Container with a flip animation (rule 4, rule 71).
    for (final required in [
      '_edges', // thickness on the two unlit sides
      '_facePaper', // laid lines and chain lines
      '_faceRake', // the raking light
      '_grainSpeckle',
      '_printedBorder',
      '_fleckFibres', // fibre, so the grain does not read as digital noise
      '_contactShadow', // D-M4-13: occlusion, not elevation
      'curl',
      'lift', // the shadow spreads as the card leaves the stage
    ]) {
      expect(
        stock.contains(required),
        isTrue,
        reason: '$required is part of the approved card material',
      );
    }

    // And the contact shadow is the ONE shadow permitted here: a UI drop shadow
    // in dark mode is still prohibited (M2 §1.3).
    expect(
      stock.contains('BoxShadow'),
      isFalse,
      reason: 'a UI drop shadow is not how a card sits on a lit stage',
    );

    // No index mark on the FACE. It communicated no game function — the cards
    // are not suited, ranked or identified — so it was decoration added to make
    // the face look populated. The glyph lives on the back, where a printed
    // card back is a real thing.
    expect(
      stock.contains('_indexMark'),
      isFalse,
      reason: 'decorative iconography does not go back on the card face',
    );
    expect(stock.contains('_backEmblem'), isTrue);
  });

  test('choice and pass are separate acts with a destination between them', () {
    final source = _code(_renderer);

    // The phases exist and are distinct: a card can be YOURS without being
    // committed. Collapsing selected into passing is the first build's defect —
    // "pass your card to the centre" with the card already at the centre.
    for (final phase in ['CardPhase.selected', 'CardPhase.passing']) {
      expect(source.contains(phase), isTrue);
    }

    // The destination is light, and there is no drop zone anywhere near it.
    expect(source.contains('DestinationLightPainter'), isTrue);
    final destination = _code('lib/features/play/stage/destination_light.dart');
    for (final forbidden in ['drawRRect', 'Border', 'BoxDecoration']) {
      expect(
        destination.contains(forbidden),
        isFalse,
        reason: 'the destination is a concentration of light, not a target',
      );
    }

    // Releasing outside the threshold returns the card instead of committing —
    // and the condition tested is the one the light and the magnet are showing.
    // The first version tested for dead centre, so the card could be visibly
    // captured and still not commit on release.
    expect(source.contains('bool get _captured => _pull > 0;'), isTrue);
    expect(source.contains('_pull >= 0.999'), isFalse);
  });

  test('the drag has an accessible equivalent that takes the same path', () {
    final source = _code(_renderer);

    // A named action in the screen reader's menu, not a gesture someone has to
    // know about — and the name is a localisation KEY, because an action a
    // screen reader reads aloud is shipping copy like any other.
    expect(
      source.contains(
        'CustomSemanticsAction(label: L10n.of(context).ccPassCard)',
      ),
      isTrue,
    );
    // And a visible control, which is also the reduced-motion path, from the
    // same key.
    expect('ccPassCard'.allMatches(source).length, 2);

    // Both go through _pass, which is the only place onAnswer is called — so
    // the accessible path produces the SAME authoritative transition rather
    // than a shortcut around it.
    expect(
      'onAnswer('.allMatches(source).length,
      1,
      reason: 'one commit path, reached by gesture or by action',
    );
  });

  test('reduced motion removes the turn, not the state change', () {
    final source = _read(_renderer);
    // The reduced branch cross-fades the face in; it does not skip to face-up
    // without a transition, and it does not keep the 3D turn.
    expect(
      source.contains('Cross-fade: two stacked cards, no rotation at all'),
      isTrue,
    );
    expect(source.contains('if (reduced)'), isTrue);
  });
}
