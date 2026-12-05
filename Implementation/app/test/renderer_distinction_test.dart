/// The four-axis distinction test, as something that runs.
///
/// `M2-Game-Visual-Language.md` §2.6 and M4 §2: a game is only distinct if it
/// differs on **all four** of composition, gesture, material and reveal path, and
/// no two of the five may share a row. M7 cannot exit until all five pass it
/// (rule 48, CR-018).
///
/// Three of the four axes can be checked here, and the fourth — the silhouette —
/// is checked on a device, because "can it be identified from its composition
/// alone" is a question about pixels. `ReviewFlags.silhouette` renders the stage
/// in greyscale with every text layer invisible so that capture is repeatable
/// rather than a screenshot somebody edited afterwards.
///
/// What these tests actually defend against is the specific failure the shared
/// stage makes likely: now that a stage, a beat clock and a card material exist,
/// the cheapest way to build renderer two is to reach for renderer one. A game
/// that differs only in content is not a renderer.
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _code(String path) => const LineSplitter()
    .convert(File(path).readAsStringSync())
    .where(
      (line) =>
          !line.trimLeft().startsWith('//') && !line.trimLeft().startsWith('*'),
    )
    .join('\n');

const _cards = 'lib/features/play/chemistry_cards/chemistry_cards_stage.dart';
const _cardStock = 'lib/features/play/chemistry_cards/card_stock.dart';
const _stage = 'lib/features/play/stage/game_stage.dart';
const _wyr = 'lib/features/play/would_you_rather/would_you_rather_stage.dart';
const _diptych = 'lib/features/play/would_you_rather/diptych.dart';
const _scene = 'lib/features/play/would_you_rather/scene.dart';
const _wiml =
    'lib/features/play/who_is_more_likely/who_is_more_likely_stage.dart';
const _beam = 'lib/features/play/who_is_more_likely/beam.dart';
const _guess = 'lib/features/play/guess_me/guess_me_stage.dart';
const _mirror = 'lib/features/play/guess_me/mirror.dart';
const _rgf = 'lib/features/play/red_green_flag/red_green_flag_stage.dart';
const _cloth = 'lib/features/play/red_green_flag/cloth.dart';

void main() {
  _redGreenFlag();

  test('no renderer imports another renderer', () {
    // All five now, so the pairwise check is a loop rather than hand-written
    // directions: the cheapest way to build the next renderer is always to
    // reach for one of these, and this is the test that says no.
    const owners = {
      'chemistry_cards/': [_cards, _cardStock],
      'would_you_rather/': [_wyr, _diptych, _scene],
      'who_is_more_likely/': [_wiml, _beam],
      'guess_me/': [_guess, _mirror],
      'red_green_flag/': [_rgf, _cloth],
    };
    for (final MapEntry(key: folder, value: _) in owners.entries) {
      for (final MapEntry(key: otherFolder, value: files) in owners.entries) {
        if (folder == otherFolder) continue;
        for (final file in files) {
          expect(
            _code(file).contains(folder),
            isFalse,
            reason: '$file reaches into $folder',
          );
        }
      }
    }
  });

  test('COMPOSITION — a centred deck and a full-height diptych', () {
    final cards = _code(_cards);
    final wyr = _code(_wyr) + _code(_diptych);

    // Chemistry Cards: a hand, a deck and a destination.
    expect(cards.contains('DeckPainter'), isTrue);
    expect(cards.contains('final hand = Offset('), isTrue);
    // Would You Rather: two halves and a seam, and NO hand, deck or destination.
    expect(wyr.contains('seam'), isTrue);
    expect(wyr.contains('HalfState'), isTrue);
    for (final borrowed in ['DeckPainter', 'DestinationLightPainter', 'hand']) {
      expect(
        wyr.contains(borrowed),
        isFalse,
        reason: 'Would You Rather is not played with a hand on a table',
      );
    }
  });

  test('GESTURE — flip and pass, against tap and swipe across the seam', () {
    final cards = _code(_cards);
    final wyr = _code(_wyr);

    // Cards: a vertical drag to a destination, with a capture threshold.
    expect(cards.contains('onPanUpdate'), isTrue);
    expect(cards.contains('_captured'), isTrue);

    // Would You Rather: tap a side, or swipe ACROSS. A horizontal drag with no
    // destination and no capture region — a different muscle memory, which is
    // the whole point of the axis.
    expect(wyr.contains('onHorizontalDragUpdate'), isTrue);
    for (final borrowed in ['onPanUpdate', '_captured', 'threshold']) {
      expect(
        wyr.contains(borrowed),
        isFalse,
        reason: 'drag-to-centre belongs to Chemistry Cards',
      );
    }
  });

  test('MATERIAL — card stock against hard directional light', () {
    final wyr = _code(_wyr) + _code(_diptych);
    final stock = _code(_cardStock);

    // Card stock: fibre, thickness, curl, a contact shadow.
    for (final physical in [
      '_facePaper',
      'thickness',
      'curl',
      '_contactShadow',
    ]) {
      expect(stock.contains(physical), isTrue);
    }

    // Would You Rather has no object at all — and specifically none of the
    // things that would make it two cards, two containers or two buttons.
    for (final forbidden in [
      'CardStock',
      'Radii.object',
      'BorderRadius',
      'BoxDecoration',
      'Border.all',
      'border:',
      'ElevatedButton',
      'Card(',
      // `StadiumBorder` is deliberately NOT here: the pill is one of the three
      // approved shape roles (M2 §1.4), and the footer's quiet controls are
      // chrome rather than game material. The forbidden list is about what the
      // two halves are made of.
    ]) {
      expect(
        wyr.contains(forbidden),
        isFalse,
        reason: 'Would You Rather is lit planes, not objects: found $forbidden',
      );
    }
    // Its material is light: two opposed sources with a short falloff.
    expect(wyr.contains('Gradient.radial'), isTrue);
  });

  test('REVEAL — turning in place, against converging inward', () {
    final cards = _code(_cards);
    final wyr = _code(_wyr) + _code(_diptych);

    // Cards turn in place and square themselves in the centre.
    expect(cards.contains('rotateY'), isTrue);
    // The diptych converges horizontally: the seam dissolves and the halves
    // slide inward into one pool. No rotation anywhere.
    expect(wyr.contains('converge'), isTrue);
    expect(
      wyr.contains('rotateY'),
      isFalse,
      reason: 'the halves converge, they do not turn',
    );
  });

  test(
    'Would You Rather carries its locked state in the world, not a glyph',
    () {
      final wyr = _code(_wyr) + _code(_diptych);

      // The floating check was a generic form-success icon doing a job the
      // renderer should do with its own vocabulary. It is gone, and so is the
      // painter that drew it.
      expect(wyr.contains('LockMarkPainter'), isFalse);
      expect(wyr.contains('checkmark'), isFalse);

      // What carries the commitment instead, none of which is colour alone:
      // the seam MOVES toward the chosen side, its lit lip becomes ASYMMETRIC,
      // the chosen world's light GAINS, and the other recedes into air.
      expect(wyr.contains('leftLip'), isTrue);
      expect(wyr.contains('HalfState.chosen => 1.12'), isTrue);
      expect(wyr.contains('HalfState.unchosen => 0.58'), isTrue);

      // And a receding world is not a disabled one: 0.44 made the unchosen half
      // read as switched off, which would lie about the choice still being open.
      expect(
        wyr.contains('0.44'),
        isFalse,
        reason: 'the unchosen world recedes; it is not greyed out',
      );
    },
  );

  test('the prompt has a safe area rather than a font that shrinks away', () {
    final stage = _code(_stage);

    // A maximum measure, a horizontal gutter and a band the prompt may occupy —
    // and ONE documented step down, not free scaling. The authoring budget is
    // the real control; the step exists for 180% text, where even a short
    // prompt needs more room than the band has.
    expect(stage.contains('maxMeasure'), isTrue);
    expect(stage.contains('bandFraction'), isTrue);
    expect(stage.contains('* 0.82'), isTrue);
    expect(
      stage.contains('FittedBox'),
      isFalse,
      reason: 'a prompt is not solved by scaling it to fit',
    );
    // It wraps rather than truncating: a truncated question is not a question.
    expect(stage.contains('TextOverflow.ellipsis'), isFalse);
  });

  test('both renderers refuse a negative treatment on a mismatch', () {
    // The one rule they DO share, and the one that must never be relaxed for
    // either (rule 24, M4 §4).
    for (final file in [_cards, _cardStock, _wyr, _diptych, _guess, _mirror]) {
      final source = _code(file);
      expect(source.contains('States.danger'), isFalse, reason: file);
      for (final forbidden in ['✗', '✘', 'incorrect', 'wrong']) {
        expect(
          source.toLowerCase().contains(forbidden),
          isFalse,
          reason: '$file carries a failure treatment: $forbidden',
        );
      }
    }
  });

  test('every renderer commits through the server and nowhere else', () {
    for (final file in [_cards, _wyr, _wiml, _guess]) {
      final source = _code(file);
      // One call site, so the gesture path and the accessible path cannot
      // diverge into two different notions of what an answer is.
      expect('onAnswer('.allMatches(source).length, 1, reason: file);
      // And the reveal is asked for, never inferred from having answered.
      expect(source.contains('widget.reveal()'), isTrue, reason: file);
    }
  });
  // -------------------------------------------------------------- M7 · G5
  //
  // Who Is More Likely. Its four axes, and the one invariant no other renderer
  // needs — because it is the only one whose central object is SHARED.

  test('COMPOSITION — a beam on a fulcrum, against a deck and a diptych', () {
    final wiml = _code(_wiml) + _code(_beam);
    final cards = _code(_cards);
    final wyr = _code(_wyr) + _code(_diptych);

    for (final own in ['_plank', '_fulcrum', 'BeamSide', 'Weight(']) {
      expect(wiml.contains(own), isTrue, reason: 'missing $own');
    }
    // And none of the other two compositions.
    for (final borrowed in ['DeckPainter', 'HalfState', 'seam', 'hand']) {
      expect(
        wiml.contains(borrowed),
        isFalse,
        reason: 'Who Is More Likely is a balance, not $borrowed',
      );
    }
    // Neither of theirs becomes a beam.
    for (final mine in ['BeamPainter', '_fulcrum']) {
      expect(cards.contains(mine), isFalse);
      expect(wyr.contains(mine), isFalse);
    }
  });

  test('GESTURE — push a mass, against flip-and-pass and tap-across', () {
    final wiml = _code(_wiml);

    // It shares `onHorizontalDragUpdate` with Would You Rather, and that is
    // NOT the axis: what differs is that this one moves an object with mass to
    // a position on a lever, then commits in a second, separate act.
    expect(wiml.contains('onHorizontalDragUpdate'), isTrue);
    expect(wiml.contains('BeamPainter.travel'), isTrue);
    expect(wiml.contains('BalancePhase.placed'), isTrue);
    expect(wiml.contains('void _lift()'), isTrue);
    for (final borrowed in ['_captured', 'onPanUpdate', 'DestinationLight']) {
      expect(
        wiml.contains(borrowed),
        isFalse,
        reason: 'drag-to-centre belongs to Chemistry Cards',
      );
    }
  });

  test('MATERIAL — mass, against card stock and against lit planes', () {
    final beam = _code(_beam);

    for (final physical in ['wallPath', '_monogram', 'contact', 'resting']) {
      expect(beam.contains(physical), isTrue, reason: 'missing $physical');
    }
    // NOT a profile avatar on a progress bar, and not a UI object.
    for (final forbidden in [
      'BoxDecoration',
      'BorderRadius',
      'Border.all',
      'border:',
      'Radii.object',
      'drawRRect',
      'RRect',
      'Card(',
      'CircleAvatar',
      'BackdropFilter',
      'NetworkImage',
    ]) {
      expect(
        beam.contains(forbidden),
        isFalse,
        reason: 'the weights are turned objects, not UI: found $forbidden',
      );
    }
    // No profile-media infrastructure was introduced to draw a participant.
    for (final file in [_wiml, _beam]) {
      for (final forbidden in ['photoUrl', 'avatarUrl', 'imageUrl']) {
        expect(
          _code(file).contains(forbidden),
          isFalse,
          reason: '$file reaches for profile media',
        );
      }
    }
  });

  test('REVEAL — rotational, and it can end level', () {
    final wiml = _code(_wiml) + _code(_beam);

    // The beam resolves by ROTATION, which no other renderer does: cards turn
    // about their own axis, the diptych converges sideways.
    expect(wiml.contains('canvas.rotate(theta)'), isTrue);
    expect(wiml.contains('tiltDegrees'), isTrue);
    // Both weights land together — staggering would imply one matters more.
    expect(wiml.contains('lift'), isTrue);
    // The level outcome is stated in words as well as in degrees, because an
    // angle cannot be heard and does not survive greyscale.
    expect(wiml.contains('wimlBeamLevel'), isTrue);
    expect(
      wiml.contains('rotateY'),
      isFalse,
      reason: 'the beam rotates about the fulcrum, it does not flip',
    );
  });

  test('the beam cannot show a mismatch as a failure', () {
    final wiml = _code(_wiml) + _code(_beam);
    // Rule 24, and sharper here: a level beam IS the mismatch, and level is
    // the most neutral state the object has.
    for (final forbidden in ['danger', 'Colors.red', 'shake']) {
      expect(
        wiml.contains(forbidden),
        isFalse,
        reason: 'a level beam is a result, not a failure: found $forbidden',
      );
    }
  });

  test('THE SHARED-OBJECT INVARIANT — their weight is not on the beam', () {
    // The regression that matters most in this renderer, and the one no other
    // renderer needs. Would You Rather's halves are each yours alone until the
    // reveal; this beam shows two people at once, so it is an information
    // channel unless the physics stops it being one.
    //
    // BEFORE the authoritative reveal, everything non-neutral the participant
    // can see must be derivable from their OWN action.
    final wiml = _code(_wiml);
    final beam = _code(_beam);

    // 1. Their position has exactly one source: a revealed `otherOptionKey`.
    expect(wiml.contains('BeamSide? get _theirSide'), isTrue);
    expect(
      wiml.contains('if (r == null || !r.revealed'),
      isTrue,
      reason: 'their side must be gated on an authoritative reveal',
    );

    // 2. Nothing local simulates them — no timer, no optimistic guess, no
    //    animation keyed to how long the wait has lasted.
    for (final forbidden in [
      'simulate',
      'Timer.periodic',
      'theirProgress',
      'otherAnswered',
      'counterpartyAnswered',
    ]) {
      expect(
        wiml.contains(forbidden),
        isFalse,
        reason: 'the counterparty must not be modelled locally: $forbidden',
      );
    }

    // 3. A weight exerts torque only when RESTING, and the painter is HANDED
    //    the tilt rather than deriving one, so a hovering weight cannot move
    //    the beam even if a later edit places it somewhere.
    expect(beam.contains('final double tiltDegrees'), isTrue);
    expect(wiml.contains('double get _tilt'), isTrue);

    // 4. The waiting line says nothing about them. A sentence that changed
    //    when they answered would be the side channel in words.
    expect(wiml.contains('wimlBeamHeld'), isTrue);
  });

  test('the silhouette test hides the renderer OWN text too', () {
    // The stage hides the prompt and the round label under the flag, but a
    // renderer's own copy is its own responsibility — and the first Who Is
    // More Likely silhouette came back with the beam reading and both footer
    // verbs still legible, which answers a different question than the one
    // M2 §2.6 asks.
    final wiml = _code(_wiml);
    expect(
      'ReviewFlags.silhouette'.allMatches(wiml).length,
      greaterThanOrEqualTo(3),
      reason: 'the beam reading, the footer and the monograms must all go',
    );
    // The monogram is a letter on a game piece. It is material rather than a
    // text layer, and it still goes: the test says text removed.
    expect(_code(_beam).contains('if (!silhouette) _monogram'), isTrue);
  });

  test('no renderer decides agreement for itself', () {
    // Agreement is DOMAIN-AWARE and lives on `Reveal.agreedIn(GameType)`,
    // because Who Is More Likely inverts it. A renderer that compared the two
    // keys itself would be right for four games and silently backwards for
    // the fifth — celebrating disagreement and levelling the beam on
    // agreement. There must be exactly one definition.
    // CORRECTION, recorded rather than quietly loosened (rule 58). This first
    // forbade `ownOptionKey ==` and `otherOptionKey ==` outright, and that was
    // WRONG: Who Is More Likely legitimately maps a key to a SIDE of the beam
    // and to a participant NAME, which is presentation, not a verdict. What
    // must not happen is comparing the two keys TO EACH OTHER, so that is what
    // is matched — with the receiver prefixes stripped first, or
    // `_reveal?.ownOptionKey == r.otherOptionKey` would slip straight past.
    final receiver = RegExp(r'(_reveal|reveal|r|value)\??\.');
    for (final file in [_cards, _wyr, _wiml, _guess]) {
      final source = _code(file).replaceAll(receiver, '');
      for (final verdict in [
        'ownOptionKey == otherOptionKey',
        'otherOptionKey == ownOptionKey',
        'ownOptionKey != otherOptionKey',
        'otherOptionKey != ownOptionKey',
      ]) {
        expect(
          source.contains(verdict),
          isFalse,
          reason: '$file decides agreement itself: $verdict',
        );
      }
      expect(_code(file).contains('agreedIn('), isTrue, reason: file);
    }
  });

  test('a haptic never gates a state change', () {
    // M7 G5 decision, across all renderers: haptics accompany state, they do
    // not gate it. `HapticFeedback` never completes in the widget-test
    // environment, so an awaited one parks the renderer for ever — which is
    // how an accessible route came to be untestable while looking correct on
    // a device.
    for (final file in [_cards, _wyr, _wiml, _guess]) {
      expect(
        _code(file).contains('await HapticFeedback'),
        isFalse,
        reason: '$file awaits a haptic before changing state',
      );
    }
  });

  test('the chrome shade is world lighting, never a container', () {
    // The back and safety controls measured as low as 1.49:1 against the
    // painted sky, and the fix had to stay inside the world: a plate, a pill or
    // a blur pane behind either control would buy contrast by introducing the
    // one thing the whole renderer was returned for last time.
    final scene = _code(_scene);
    expect(scene.contains('void paintChromeShade('), isTrue);

    for (final forbidden in [
      'BoxDecoration',
      'BorderRadius',
      'Border.all',
      'border:',
      'drawRRect',
      'RRect',
      'BackdropFilter',
      'Card(',
    ]) {
      expect(
        scene.contains(forbidden),
        isFalse,
        reason: 'the scene acquired a container primitive: $forbidden',
      );
    }

    // And it has to be the LAST thing the DIPTYCH paints, not the last thing
    // the scene paints: the diptych lays a hard source and a BlendMode.plus
    // warm key over each half after the scene is done, and shading under those
    // left the mismatch reveal at 2.7:1. A shade something paints over later is
    // not a shade. Both exit paths — the match's full-bleed world and the
    // ordinary two-half path — have to carry it.
    final diptych = _code(_diptych);
    expect(
      RegExp(
        r'paintChromeShade\(canvas, Offset\.zero & size\);\s*return;',
      ).hasMatch(diptych),
      isTrue,
      reason: 'the match reveal path paints no chrome shade',
    );
    final body = diptych.substring(
      diptych.indexOf('void paint(Canvas canvas, Size size)'),
    );
    final tail = body.substring(body.indexOf('_seam(canvas, size, seamX);'));
    expect(
      tail.indexOf('paintChromeShade') > 0,
      isTrue,
      reason: 'the chrome shade must come after the halves and the seam',
    );
    expect(
      scene.contains('_chromeShade(canvas, half)'),
      isFalse,
      reason: 'the shade is back inside the scene, under the light passes',
    );
  });

  test('the interior opening is architecture, not two concentric frames', () {
    final scene = _code(_scene);
    final interior = scene.substring(
      scene.indexOf('case SceneArchetype.interior:'),
    );

    // A plain axis-aligned rect subtracted from a wall is what read as a
    // bordered panel. The opening is a quadrilateral with perspective now.
    expect(
      interior.contains('addRect('),
      isFalse,
      reason: 'the interior opening is back to an axis-aligned rect',
    );
    for (final edge in ['lintelNear', 'lintelFar', 'sillNear', 'sillFar']) {
      expect(
        interior.contains(edge),
        isTrue,
        reason: 'the opening lost its perspective edge: $edge',
      );
    }

    // One wall. The second constant-inset frame is what turned the first into
    // a border around a panel.
    expect(
      RegExp(r'layer == 1\)\s*\{\s*return;').hasMatch(interior),
      isTrue,
      reason: 'the second concentric frame is back',
    );
  });

  // -------------------------------------------------------------- M7 · G3
  //
  // Guess Me. Its four axes, the direct distinction from Would You Rather that
  // the approval names, and the invariants no other renderer needs — because it
  // is the only one where the two answers are not the same kind of thing.

  test('COMPOSITION — a horizontal mirror, against a vertical seam', () {
    final guess = _code(_guess) + _code(_mirror);
    final wyr = _code(_wyr) + _code(_diptych);

    // An axis at a HEIGHT, drawn edge to edge, with a lit side above it and a
    // dark plane below.
    for (final own in [
      'MirrorPainter',
      'MirrorGeometry',
      'double get lineY',
      '_paintLitSide',
      '_paintFarSide',
      '_paintAxis',
    ]) {
      expect(guess.contains(own), isTrue, reason: 'missing $own');
    }
    expect(
      guess.contains('Rect.fromLTRB(0, lineY, size.width, size.height)'),
      isTrue,
      reason: 'the far side is everything BELOW the axis, full width',
    );

    // M7 · G3 decision 4: if the two silhouettes can be confused, Guess Me
    // fails. Would You Rather divides at an x; this divides at a y, and takes
    // nothing from the diptych to do it.
    expect(wyr.contains('seamX'), isTrue);
    for (final borrowed in [
      'seam',
      'HalfState',
      'DiptychPainter',
      'scene.dart',
    ]) {
      expect(
        guess.contains(borrowed),
        isFalse,
        reason: 'Guess Me is not a left/right diptych: found $borrowed',
      );
    }
    // Nor a deck, a hand, or a beam.
    for (final borrowed in [
      'DeckPainter',
      'DestinationLight',
      'hand',
      '_fulcrum',
      'BeamSide',
      'BeamPainter',
      '_plank',
    ]) {
      expect(
        guess.contains(borrowed),
        isFalse,
        reason: 'Guess Me borrowed another composition: $borrowed',
      );
    }
    // And nobody else has become a mirror.
    for (final other in [
      _cards,
      _cardStock,
      _wyr,
      _diptych,
      _scene,
      _wiml,
      _beam,
    ]) {
      for (final mine in ['MirrorPainter', 'MirrorGeometry', 'lineY']) {
        expect(
          _code(other).contains(mine),
          isFalse,
          reason: '$other reaches for the mirror: $mine',
        );
      }
    }
  });

  test('GESTURE — carry downward through the axis, and only downward', () {
    final guess = _code(_guess);

    // A VERTICAL drag. Would You Rather and Who Is More Likely are horizontal;
    // Chemistry Cards is a free pan to a destination.
    expect(guess.contains('onVerticalDragUpdate'), isTrue);
    for (final borrowed in [
      'onHorizontalDragUpdate',
      'onPanUpdate',
      '_captured',
      'threshold',
      'BeamPainter.travel',
    ]) {
      expect(
        guess.contains(borrowed),
        isFalse,
        reason: 'Guess Me borrowed another gesture: $borrowed',
      );
    }

    // Selection alone never commits: there is a placed state, an undo, and a
    // separate commit (rule 79).
    expect(guess.contains('MirrorPhase.placed'), isTrue);
    expect(guess.contains('void _takeBack()'), isTrue);

    // ONE flag decides both what the mirror shows and what a release does, and
    // the place where a capture begins is the geometry the painter draws with.
    expect(
      guess.contains('geometry.captureAt(index, across: _across)'),
      isTrue,
    );
    expect(
      guess.contains('if (_crossed) {'),
      isTrue,
      reason: 'the release must be decided by the same flag as the flare',
    );
    expect(
      guess.contains('|| !_crossed) return 0;'),
      isTrue,
      reason: 'the flare must be decided by the same flag as the release',
    );
    expect(_code(_mirror).contains('double captureAt('), isTrue);
  });

  test('MATERIAL — glass and shadow, and no object at all', () {
    final mirror = _code(_mirror);
    final guess = _code(_guess);

    // A reflective plane: a mirrored pool, a figure held in shadow, marks that
    // reflect across the axis.
    for (final physical in [
      '_paintFigure',
      '_paintMarks',
      'MaskFilter.blur',
      'backlight',
    ]) {
      expect(mirror.contains(physical), isTrue, reason: 'missing $physical');
    }
    // Lit type on glass: neither file may acquire a container.
    for (final forbidden in [
      'BoxDecoration',
      'BorderRadius',
      'Border.all',
      'border:',
      'drawRRect',
      'RRect',
      'Card(',
      'CardStock',
      'Radii.object',
      'BackdropFilter',
      'ElevatedButton',
      'CircleAvatar',
      'NetworkImage',
    ]) {
      expect(
        mirror.contains(forbidden),
        isFalse,
        reason: 'the mirror acquired a container primitive: $forbidden',
      );
      expect(
        guess.contains(forbidden),
        isFalse,
        reason: 'the stage acquired a container primitive: $forbidden',
      );
    }
    // The figure in the glass is a shape, never a profile picture.
    for (final file in [_guess, _mirror]) {
      for (final forbidden in ['photoUrl', 'avatarUrl', 'imageUrl']) {
        expect(
          _code(file).contains(forbidden),
          isFalse,
          reason: '$file reaches for profile media',
        );
      }
    }
    // A prompt option is not solved by scaling it to fit.
    expect(guess.contains('FittedBox'), isFalse);
  });

  test('REVEAL — their side lights from behind and their answer rises', () {
    final guess = _code(_guess);
    final mirror = _code(_mirror);

    expect(guess.contains('backlight: _shown'), isTrue);
    expect(guess.contains('double get _rise'), isTrue);
    expect(guess.contains('Transform.translate('), isTrue);
    // Nothing turns and nothing slides inward.
    for (final borrowed in [
      'rotateY',
      'canvas.rotate',
      'converge',
      'tiltDegrees',
    ]) {
      expect(guess.contains(borrowed), isFalse, reason: borrowed);
      expect(mirror.contains(borrowed), isFalse, reason: borrowed);
    }
    // Reduced motion keeps the reveal and drops the travel: the rise is
    // complete from the first frame.
    expect(guess.contains('return _reduced ? 1 :'), isTrue);
  });

  test('a guess that differs gets no negative treatment', () {
    final guess = _code(_guess) + _code(_mirror);
    for (final forbidden in [
      'danger',
      'Colors.red',
      'shake',
      'incorrect',
      'wrong',
    ]) {
      expect(
        guess.toLowerCase().contains(forbidden.toLowerCase()),
        isFalse,
        reason: 'two answers are content, not failure: found $forbidden',
      );
    }
    // One haptic at the reveal, the same for either outcome — a different
    // buzz for a different answer would be the error sound by another route.
    expect('HapticFeedback.mediumImpact'.allMatches(_code(_guess)).length, 1);
    expect(_code(_guess).contains('heavyImpact'), isFalse);
    expect(_code(_guess).contains('vibrate'), isFalse);
  });

  test(
    'THE ROLE INVARIANT — the renderer reads the role and never sets one',
    () {
      // M7 · G3 decision 1: the subject is assigned server-side and the client
      // must not choose it. In this renderer that is structural.
      final guess = _code(_guess);

      expect(
        guess.contains('RoundRole? get _role => widget.prompt.role;'),
        isTrue,
      );
      // It constructs no round and no reveal, so it has nowhere to put a role.
      // (Constructor calls, matched on a word boundary: `_awaitReveal()` and
      // `_runReveal(Reveal r)` are not constructions.)
      for (final forbidden in [
        RegExp(r'(?<![A-Za-z_])RoundPrompt\('),
        RegExp(r'(?<![A-Za-z_])Reveal\('),
        RegExp(r'(?<![A-Za-z_])role:'),
        RegExp(r'RoundRole\.values'),
      ]) {
        expect(
          forbidden.hasMatch(guess),
          isFalse,
          reason: 'the renderer can manufacture a role: ${forbidden.pattern}',
        );
      }
      // What it sends is the option key and nothing else.
      expect(
        guess.contains('widget.onAnswer(widget.prompt.options[index].key)'),
        isTrue,
      );
      // It never works the outcome out from the role-resolved keys either.
      for (final verdict in ['subjectKey', 'predictionKey']) {
        expect(
          guess.contains(verdict),
          isFalse,
          reason: 'the renderer derives the outcome itself from $verdict',
        );
      }
      // No role, no game: the commit and the placement are both closed.
      expect(guess.contains('_role != null &&'), isTrue);
    },
  );

  test('THE MIRROR INVARIANT — nothing of theirs before the reveal', () {
    // Before the authoritative reveal the predictor must not receive or infer
    // the subject's answer, nor the subject the prediction: not the option,
    // not its timing, not its accuracy, not a latent reveal state.
    final guess = _code(_guess);
    final mirror = _code(_mirror);

    // 1. Their key is read in exactly one place, behind `revealed`.
    expect('otherOptionKey'.allMatches(guess).length, 1);
    expect(
      guess.contains(
        'if (r == null || !r.revealed || same == null) return null;',
      ),
      isTrue,
      reason: 'their answer must be gated on an authoritative reveal',
    );
    expect(
      guess.contains(
        'if (r == null || !r.revealed || _same == null) return 0;',
      ),
      isTrue,
      reason: 'their side must not light without an authoritative reveal',
    );

    // 2. The painter cannot know: it imports no domain type and is handed no
    //    key, so the glass has nothing to leak.
    for (final forbidden in [
      'domain/game.dart',
      'Reveal',
      'OptionKey',
      'RoundRole',
    ]) {
      expect(
        mirror.contains(forbidden),
        isFalse,
        reason: 'the mirror painter can see domain state: $forbidden',
      );
    }

    // 3. Nothing local models the other participant.
    for (final forbidden in [
      'simulate',
      'Timer.periodic',
      'Stopwatch',
      'DateTime.now',
      'theirProgress',
      'otherAnswered',
      'counterpartyAnswered',
    ]) {
      expect(
        guess.contains(forbidden),
        isFalse,
        reason: 'the counterparty must not be modelled locally: $forbidden',
      );
      expect(
        mirror.contains(forbidden),
        isFalse,
        reason: 'the counterparty must not be modelled locally: $forbidden',
      );
    }

    // 4. The waiting lines are this participant's own state only.
    expect(guess.contains('guessMeGuessWaiting'), isTrue);
    expect(guess.contains('guessMeAnswerWaiting'), isTrue);
  });

  test('Guess Me hides its own text under the silhouette flag', () {
    // The reading line, the option labels, the rising copy, the two answers,
    // their captions and the footer — and the painter draws no text at all.
    expect(
      'ReviewFlags.silhouette'.allMatches(_code(_guess)).length,
      greaterThanOrEqualTo(6),
    );
    for (final forbidden in ['TextPainter', 'drawParagraph', 'TextSpan']) {
      expect(
        _code(_mirror).contains(forbidden),
        isFalse,
        reason: 'the mirror paints text the flag cannot hide: $forbidden',
      );
    }
  });
}

/// Red / Green Flag's own row in the four-axis table.
///
/// The game is the fifth and last, so these also close the table: no two of the
/// five may share a composition, a gesture, a material or a reveal path
/// (M2 §2.6, M4 §2), and the silhouette half is run on a device.
void _redGreenFlag() {
  test('COMPOSITION — a floor, and objects standing on it', () {
    final rgf = _code(_rgf);
    // The only renderer with a ground plane. It is what makes a throw read as
    // upward rather than merely across.
    expect(rgf.contains('void _floor('), isTrue);
    // And the floor is MEASURED from the base row, not derived from the band —
    // derived, the flags were drawn through their own labels on a device.
    expect(rgf.contains('final floor = ground ??'), isTrue);
    // And none of the other four compositions.
    for (final borrowed in [
      'seam',
      'HalfState',
      'DeckPainter',
      'BeamSide',
      'MirrorGeometry',
      'lineFraction',
    ]) {
      expect(
        rgf.contains(borrowed),
        isFalse,
        reason: 'Red / Green Flag borrowed $borrowed',
      );
    }
  });

  test('GESTURE — thrown upward, and momentum decides', () {
    final rgf = _code(_rgf);
    // Upward: the carry SUBTRACTS the vertical delta, because up is negative.
    expect(rgf.contains('_carriedPx = px.clamp'), isTrue);
    expect(rgf.contains('- dy'), isTrue);
    // A throw is not a drag that happens to arrive: velocity can plant a flag
    // that never travelled the whole way.
    expect(rgf.contains('velocity < -900'), isTrue);
    // No other renderer's gesture vocabulary.
    for (final borrowed in [
      'across',
      'captureAt',
      'torque',
      'onHorizontalDrag',
    ]) {
      expect(
        rgf.contains(borrowed),
        isFalse,
        reason: 'Red / Green Flag borrowed $borrowed',
      );
    }
  });

  test('MATERIAL — fabric, and it is modelled rather than drawn', () {
    final cloth = _code(_cloth);
    // A travelling wave along the hoist-to-fly axis, held at the pole.
    expect(cloth.contains('double wave('), isTrue);
    expect(cloth.contains('final hold = _hold(t);'), isTrue);
    // Inertia: the wave lags behind the hand.
    expect(cloth.contains('final lag = phase - t *'), isTrue);
    // Weight: the free corner sags, and speed pulls it taut.
    expect(cloth.contains('double _gravity('), isTrue);
    // THE TENSION FRONT. Force enters at the attachment and TRAVELS: the sheet
    // bulges where it has reached and nowhere else yet, and behind it the
    // cloth rings. A panel adopts its new shape everywhere on one frame, and
    // this is the test that says this object does not.
    expect(cloth.contains('double _tension('), isTrue);
    expect(cloth.contains('if (front > t)'), isTrue);
    // The fly rings LONGER than the hoist — damping falls off with distance
    // from the attachment, which is the leading/trailing distinction.
    expect(cloth.contains('math.exp(-since * (7.0 - 4.2 * t))'), isTrue);
    // And the hold is cubed, so the attachment cannot slide along the pole.
    expect(cloth.contains('double _hold(double t) => t * t * t;'), isTrue);
    // Folds are a HIERARCHY, not a comb: dominants carry the state and
    // secondaries answer around them.
    expect(cloth.contains('final dominant ='), isTrue);
    expect(cloth.contains('d.weight * 0.45'), isTrue);
    // Folds are sampled from the same wave the outline is — they are where the
    // surface turned, not stripes painted on a flat shape.
    expect(
      cloth.contains('List<({Path path, double turn, double weight})> folds()'),
      isTrue,
    );
    // A fold has a lit face and a dark face: the shadow is never drawn alone.
    expect(cloth.contains('fold.turn.sign'), isTrue);
    expect(cloth.contains('MaskFilter.blur'), isTrue);
    // Not a rectangle with a wave transform: the outline is walked.
    expect(cloth.contains('addRRect'), isFalse);
    expect(cloth.contains('RRect'), isFalse);
  });

  test('SHAPE CARRIES THE MEANING, colour is third (D-M4-03)', () {
    final cloth = _code(_cloth);
    // The two flags differ by FLY EDGE. A swallowtail notch versus a straight
    // edge survives greyscale; a fill colour does not.
    expect(cloth.contains('case FlagKind.red:'), isTrue);
    expect(cloth.contains('final notch = Offset('), isTrue);
    // The material colours are the flags' own and are NEVER the semantic set:
    // disagreement on a game surface is not an error (rule 36).
    expect(cloth.contains('FlagMaterials'), isTrue);
    expect(cloth.contains('States.danger'), isFalse);
    expect(cloth.contains('States.success'), isFalse);
  });

  test('REVEAL — both plant from opposite sides, neither is graded', () {
    final rgf = _code(_rgf);
    // Their flag is painted only once the server has released it, and from the
    // other side of the field.
    expect(rgf.contains('if (revealing && shown != null)'), isTrue);
    expect(rgf.contains('x: size.width * 0.54'), isTrue);
    // No verdict vocabulary anywhere in the renderer. The shared
    // `errorUnavailableBody` string is removed before the scan: it is the
    // stage's own "this cannot be read" line, which every renderer uses for a
    // reveal it cannot interpret, and it says nothing about either player.
    final copy = _code(_rgf).replaceAll('errorUnavailableBody', '');
    for (final punitive in [
      'wrong',
      'incorrect',
      'correct',
      'shake',
      'danger',
      'error',
    ]) {
      expect(
        copy.toLowerCase().contains(punitive),
        isFalse,
        reason: 'Red / Green Flag carries the word "$punitive"',
      );
    }
  });

  test('ONE answer call site, so the accessible route is the same route', () {
    expect('onAnswer('.allMatches(_code(_rgf)).length, 1);
    // And the non-gesture control reaches the same plant the throw does.
    expect(
      _code(_rgf).contains('onTap: enabled ? () => onChoose(kind) : null'),
      isTrue,
    );
  });
}
