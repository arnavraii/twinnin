/// Chemistry Cards — *the deck*.
///
/// The M4 near-production reference renderer, and the one game permitted a
/// card-like form (D-M4-04 / D-M2-17 — stated explicitly so it is never cited as
/// precedent for cards elsewhere in the product).
///
/// **The four axes, which are this renderer's identity and are shared with no
/// other game** (`M2-Game-Visual-Language.md` §2.6):
///
/// | Axis | Chemistry Cards |
/// |---|---|
/// | Composition | Centred deck, cards dealt into the light, held in a loose fan |
/// | Gesture | Tap to turn (3D flip on Y), then drag to pass to the shared centre |
/// | Material | Card stock — edge thickness, matte face, slight curl, raking light |
/// | Reveal | Turning in place, centred — both square themselves |
///
/// **CHOICE AND PASS ARE TWO SEPARATE ACTS, and the composition has to say so.**
/// The first build put both option cards in the middle of the stage, so "pass
/// your card to the centre" named a destination the cards were already sitting
/// on: there was nothing to move toward, no way to tell which object had become
/// yours, and no visible moment of capture. The stage is now three bands —
///
///   * the **prompt** at the top, dominant;
///   * the **destination** at mid-height: a concentration of the stage light,
///     made of light and depth rather than a drop zone. No rectangle, no border,
///     no target container — those are the generic-component failure this
///     product does not allow (rules 4, 22, 71);
///   * the **hand**, low on the stage, far enough below the destination that
///     travelling to it is a real movement.
///
/// So the nine beats land like this:
///
/// 1. **deal** — the round's option cards leave the deck into a loose fan, face
///    down, low on the stage. The deck shows its remaining thickness.
/// 2. **prompt** — live text at the top, never printed into the card art
///    (`M2-Game-Visual-Language.md` §5).
/// 3. **turn** — one tap turns the fan face up, 3D on Y over 560 ms. Both cards
///    turn together: turning only the one you touched would mean choosing before
///    reading, which is a blind pick rather than an answer.
/// 4. **choice** — tap a card. It becomes **yours**: it rises, squares up and
///    holds the hand alone while the other recedes toward the deck. Nothing is
///    committed; the server has not been told.
/// 5. **pass** — drag it to the light. Inside the threshold the card is drawn in,
///    lifts off the stage and the light tightens around it; release there and it
///    settles, locks and the answer goes to the server. Release outside and it
///    falls back to the hand, because a half-made gesture is not an answer. An
///    accessible **Pass card** action does the same thing for anyone who cannot
///    drag, through the same call.
/// 6. **waiting** — your card rests in the light, out of your hand; their card
///    back sits edge-on at 40%; the deck's remaining cards sit still.
/// 7. **partner answer / reveal** — their card turns face up beside yours and both
///    square themselves.
/// 8. **match / mismatch** — a match overlaps them into one squared stack; a
///    mismatch fans them apart and squares them, **both face up and equal**.
/// 9. **next card** — the played pair slides out and the next card deals in.
///
/// Nothing in this file grades an answer. No red, no shake, no cross, no error
/// sound, no score penalty — the mismatch choreography is a fan. Different
/// answers are the interesting part of a compatibility game, and punishing
/// disagreement would teach strategic answering and destroy the signal the
/// chemistry result is built on (rule 24, M4 §4).
library;

import 'dart:math' as math;

import 'package:flutter/semantics.dart';
import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../../config/environment.dart';
import '../../../design/tokens/colours.dart';
import '../../../design/tokens/motion.dart';
import '../../../design/tokens/space.dart';
import '../../../design/tokens/typography.dart';
import '../../../domain/game.dart';
import '../../../l10n/app_localizations.dart';
import '../stage/destination_light.dart';
import '../stage/game_stage.dart';
import '../answer_commit.dart';
import '../stage/game_backdrop.dart';
import 'card_stock.dart';

/// Where this renderer's own beats sit, over and above the shared stage beats.
enum CardPhase {
  dealing,
  faceDown,
  turning,

  /// Both cards face up in the hand. Nothing chosen.
  choosing,

  /// One card is YOURS: it holds the hand alone and the other has receded.
  /// Still not committed — the server has not been told.
  selected,

  /// In the air, tracking the drag.
  passing,

  /// Committed and accepted. The card is in the light, not in the hand.
  waiting,

  revealing,
  resolved,
  transitioning,
}

class ChemistryCardsStage extends StatefulWidget {
  const ChemistryCardsStage({
    required this.level,
    required this.prompt,
    required this.roundLabel,
    required this.levelLabel,
    required this.counterpartyName,
    required this.remainingInDeck,
    required this.onAnswer,
    required this.onNextRound,
    required this.onLeave,
    required this.onSafety,
    required this.reveal,
    this.turnBased = false,
    super.key,
  });

  final IntensityLevel level;
  final RoundPrompt prompt;
  final String roundLabel;
  final String levelLabel;
  final String counterpartyName;
  final int remainingInDeck;

  /// Sends the chosen option KEY — never its label, and never a score.
  final Future<AnswerCommit> Function(String optionKey) onAnswer;

  /// Polls the server for the authoritative reveal. The client never decides
  /// that a reveal has happened, and never infers it from having answered.
  final Future<Reveal?> Function() reveal;

  final VoidCallback onNextRound;
  final VoidCallback onLeave;
  final VoidCallback onSafety;

  /// Turn-based is a first-class mode (D-UX-05) and gets a designed resting
  /// state rather than the live waiting beat. The SESSION MODE IS NOT YET A
  /// SERVER FIELD, so this is false in every session the server currently
  /// serves; the treatment exists rather than being asserted.
  final bool turnBased;

  @override
  State<ChemistryCardsStage> createState() => _ChemistryCardsStageState();
}

class _ChemistryCardsStageState extends State<ChemistryCardsStage>
    with TickerProviderStateMixin {
  late StageBeatController _beats;
  CardPhase _phase = CardPhase.dealing;

  /// What this stage has to say about its own last send, or null — which is
  /// almost always. See `GameStage.failure`.
  StageFailure? _failure;

  /// Which option this participant picked. Local until the server accepts it.
  String? _chosenKey;

  Reveal? _reveal;
  bool _dealt = false;

  /// The live drag, in logical pixels from the card's resting place in the hand.
  Offset _drag = Offset.zero;

  /// 0 → in the hand, 1 → inside the capture threshold. Drives the magnet, the
  /// lift and the destination light together, so all three say the same thing.
  double _pull = 0;
  bool _capturedOnce = false;

  /// Inside the capture threshold.
  ///
  /// `_pull` is `1 - remaining / threshold`, so ANY value above zero means the
  /// card is already within the threshold. The first version tested
  /// `_pull >= 0.999`, which meant dead centre: the card visibly entered the
  /// light, the magnet pulled, the light tightened — and releasing did nothing,
  /// because the condition being tested was not the one being shown.
  bool get _captured => _pull > 0;

  bool get _reduced => MediaQuery.disableAnimationsOf(context);

  /// 560 ms, the approved turn duration (M4 §3.4). Longer than `motion.reveal`
  /// on purpose: a card turning in the hand is the one beat the user causes
  /// directly, and it reads as a physical object taking its time.
  static const _turn = Duration(milliseconds: 560);

  @override
  void initState() {
    super.initState();
    _beats = StageBeatController(vsync: this, reduced: false);
    WidgetsBinding.instance.addPostFrameCallback((_) => _deal());
  }

  @override
  void didUpdateWidget(ChemistryCardsStage old) {
    super.didUpdateWidget(old);
    if (old.prompt.roundIndex != widget.prompt.roundIndex) {
      setState(() {
        _chosenKey = null;
        _reveal = null;
        _dealt = false;
        _drag = Offset.zero;
        _pull = 0;
        _capturedOnce = false;
        _phase = CardPhase.dealing;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) => _deal());
    }
  }

  @override
  void dispose() {
    _beats.dispose();
    super.dispose();
  }

  Future<void> _deal() async {
    // Rebuilt here rather than in initState because the reduced-motion
    // preference is a MediaQuery and is not available until the first build.
    _beats.dispose();
    _beats = StageBeatController(vsync: this, reduced: _reduced);
    await _beats.to(GameBeat.entering);
    if (!mounted) return;
    setState(() {
      _dealt = true;
      _phase = CardPhase.faceDown;
    });
    await _beats.to(GameBeat.choosing);
  }

  Future<void> _turnFan() async {
    if (_phase != CardPhase.faceDown) return;
    final direction = Directionality.of(context);
    final l10n = L10n.of(context);
    // NOT AWAITED. A haptic is accompanying feedback, never a gate on state
    // progression (M7 G5 decision): awaiting it puts the state change behind a
    // platform round trip that can take arbitrarily long and, in the widget-test
    // environment, never completes at all — which made the accessible route of a
    // renderer untestable while it looked correct on a device.
    unawaited(HapticFeedback.mediumImpact()); // medium on turn (M4 §3.4)
    if (!mounted) return;
    setState(() => _phase = CardPhase.turning);
    announceBeat(l10n.ccA11yTurned, direction);
    await Future<void>.delayed(_reduced ? MotionDuration.micro : _turn);
    if (!mounted) return;
    setState(() => _phase = CardPhase.choosing);
  }

  /// Beat 4. The card becomes YOURS. Nothing is sent.
  Future<void> _select(String optionKey, String label) async {
    if (_phase != CardPhase.choosing) return;
    final direction = Directionality.of(context);
    final l10n = L10n.of(context);
    unawaited(HapticFeedback.lightImpact()); // light on press (M2 §3.1)
    if (!mounted) return;
    setState(() {
      _chosenKey = optionKey;
      _phase = CardPhase.selected;
    });
    announceBeat(l10n.ccA11yYourCard(label), direction);
  }

  /// Back to two cards. Available until the pass is committed, because until the
  /// server has the answer the choice is genuinely still open (M2 §3.1).
  void _unselect() {
    if (_phase != CardPhase.selected) return;
    setState(() {
      _chosenKey = null;
      _drag = Offset.zero;
      _pull = 0;
      _phase = CardPhase.choosing;
    });
  }

  /// Passes the SAME card again, through the same single call site (rule 79).
  /// `_chosenKey` is unchanged by a failed send, so a retry cannot put down a
  /// different card, and the same key is idempotent server-side.
  void _retry() {
    setState(() => _failure = null);
    unawaited(_pass());
  }

  /// Beat 5. Commit: the card settles into the light, and the server is told.
  Future<void> _pass() async {
    final optionKey = _chosenKey;
    if (optionKey == null) return;
    if (_phase != CardPhase.selected && _phase != CardPhase.passing) return;

    final direction = Directionality.of(context);
    final l10n = L10n.of(context);
    setState(() {
      _phase = CardPhase.passing;
      _pull = 1;
      _drag = Offset.zero;
    });
    unawaited(HapticFeedback.mediumImpact()); // medium on pass (M4 §3.4)
    await _beats.to(GameBeat.locked);

    final commit = await widget.onAnswer(optionKey);
    if (!mounted) return;
    if (!commit.isCommitted) {
      // The card returns to the hand rather than the UI pretending the answer
      // landed — and the stage SAYS so. A card that comes back silently is the
      // player's own choice appearing to undo itself.
      setState(() {
        _phase = CardPhase.selected;
        _pull = 0;
        _failure = StageFailure(onRetry: commit.isRetryable ? _retry : null);
      });
      return;
    }

    announceBeat(l10n.ccA11yCardPassed(widget.counterpartyName), direction);
    setState(() {
      _failure = null;
      _phase = CardPhase.waiting;
    });
    await _beats.to(widget.turnBased ? GameBeat.locked : GameBeat.waiting);
    _awaitReveal();
  }

  /// Polls the authoritative reveal.
  ///
  /// **The client never decides a reveal has happened.** It asks, and the server
  /// releases the counterparty's key only once both answers are committed.
  Future<void> _awaitReveal() async {
    while (mounted && _phase == CardPhase.waiting) {
      final r = await widget.reveal();
      if (!mounted) return;
      if (r != null && r.revealed) {
        await _runReveal(r);
        return;
      }
      await Future<void>.delayed(const Duration(milliseconds: 1200));
    }
  }

  Future<void> _runReveal(Reveal r) async {
    final direction = Directionality.of(context);
    final l10n = L10n.of(context);
    setState(() {
      _reveal = r;
      _phase = CardPhase.revealing;
    });
    await _beats.to(GameBeat.revealing);
    if (!mounted) return;

    final matched = r.agreedIn(GameType.chemistryCards) ?? false;
    setState(() => _phase = CardPhase.resolved);

    // `success` on a match, `light` on a mismatch — the SAME as any settle, not
    // a failure buzz (M2 §3.4).
    if (matched) {
      unawaited(HapticFeedback.heavyImpact());
    } else {
      unawaited(HapticFeedback.lightImpact());
    }

    // One key per outcome, never a sentence built by concatenation. Neither
    // says "incorrect" (M4 §5).
    announceBeat(
      matched
          ? l10n.a11yRevealMatched(
              _labelFor(r.ownOptionKey),
              widget.counterpartyName,
              _labelFor(r.otherOptionKey),
            )
          : l10n.a11yRevealDiffered(
              _labelFor(r.ownOptionKey),
              widget.counterpartyName,
              _labelFor(r.otherOptionKey),
            ),
      direction,
    );

    await _beats.to(matched ? GameBeat.matched : GameBeat.mismatched);
  }

  /// Their key arrives as a KEY and is rendered through this participant's own
  /// option labels — which is exactly why answers are compared as keys: in a
  /// mixed en-CA / fr-CA session the two players never saw the same string.
  String _labelFor(String? key) => widget.prompt.options
      .firstWhere(
        (o) => o.key == key,
        orElse: () => const PromptOption(key: '', label: '—'),
      )
      .label;

  Future<void> _next() async {
    setState(() => _phase = CardPhase.transitioning);
    await _beats.to(GameBeat.transition);
    if (!mounted) return;
    widget.onNextRound();
  }

  void _onDrag(Offset delta, double threshold, Offset toDestination) {
    setState(() {
      if (_phase == CardPhase.selected) _phase = CardPhase.passing;
      _drag += delta;
      final remaining = (toDestination - _drag).distance;
      _pull = (1 - (remaining / threshold)).clamp(0.0, 1.0);
    });
    // One tick at the moment of capture, never a continuous rumble. It is the
    // only signal the threshold has been crossed for someone watching their
    // thumb rather than the stage.
    if (_captured && !_capturedOnce) {
      _capturedOnce = true;
      HapticFeedback.selectionClick();
    } else if (!_captured) {
      _capturedOnce = false;
    }
  }

  void _onDragEnd() {
    if (_captured) {
      _pass();
    } else {
      // Outside the threshold the card falls back to the hand. A half-made
      // gesture is not an answer, and committing one would be the worst
      // possible place to be generous.
      setState(() {
        _drag = Offset.zero;
        _pull = 0;
        _phase = CardPhase.selected;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final treatment = IntensityTreatment.of(widget.level);

    return GameStage(
      revealed: _reveal != null,
      slot: BackdropSlot.chemistryCards,
      failure: _failure,
      treatment: treatment,
      beats: _beats,
      promptText: widget.prompt.promptText,
      roundLabel: widget.roundLabel,
      levelLabel: widget.levelLabel,
      onLeave: widget.onLeave,
      onSafety: widget.onSafety,
      // The pool hangs over the DESTINATION, not over the hand: the light is
      // what the card is being passed into.
      lightFrom: const Alignment(0, -0.26),
      footer: _Footer(
        phase: _phase,
        reduced: _reduced,
        counterpartyName: widget.counterpartyName,
        matched: _reveal?.agreedIn(GameType.chemistryCards),
        onPass: _pass,
        onUnselect: _unselect,
        onNext: _next,
      ),
      child: LayoutBuilder(
        builder: (context, constraints) => _Table(
          constraints: constraints,
          treatment: treatment,
          phase: _phase,
          dealt: _dealt,
          reduced: _reduced,
          beats: _beats,
          options: widget.prompt.options,
          chosenKey: _chosenKey,
          reveal: _reveal,
          remainingInDeck: widget.remainingInDeck,
          counterpartyName: widget.counterpartyName,
          drag: _drag,
          pull: _pull,
          onTurn: _turnFan,
          onSelect: _select,
          onPass: _pass,
          onDrag: _onDrag,
          onDragEnd: _onDragEnd,
        ),
      ),
    );
  }
}

/// The table: the deck, the hand, the destination light, and their card edge-on.
class _Table extends StatelessWidget {
  const _Table({
    required this.constraints,
    required this.treatment,
    required this.phase,
    required this.dealt,
    required this.reduced,
    required this.beats,
    required this.options,
    required this.chosenKey,
    required this.reveal,
    required this.remainingInDeck,
    required this.counterpartyName,
    required this.drag,
    required this.pull,
    required this.onTurn,
    required this.onSelect,
    required this.onPass,
    required this.onDrag,
    required this.onDragEnd,
  });

  final BoxConstraints constraints;
  final IntensityTreatment treatment;
  final CardPhase phase;
  final bool dealt;
  final bool reduced;
  final StageBeatController beats;
  final List<PromptOption> options;
  final String? chosenKey;
  final Reveal? reveal;
  final int remainingInDeck;
  final String counterpartyName;
  final Offset drag;
  final double pull;
  final VoidCallback onTurn;
  final void Function(String key, String label) onSelect;
  final VoidCallback onPass;
  final void Function(Offset delta, double threshold, Offset toDestination)
  onDrag;
  final VoidCallback onDragEnd;

  bool get _faceUp => switch (phase) {
    CardPhase.dealing || CardPhase.faceDown => false,
    _ => true,
  };

  bool get _inLight => switch (phase) {
    CardPhase.waiting || CardPhase.revealing || CardPhase.resolved => true,
    _ => false,
  };

  @override
  Widget build(BuildContext context) {
    // Sized from the SHORT side. A card wide enough to look generous on a tablet
    // is a card whose neighbour covers its label on a phone — and the label is
    // the answer (rule 72).
    final cardW = math.min(constraints.maxWidth * 0.40, 146.0);
    final cardH = cardW * 1.42;

    // Three bands. The distance between the hand and the destination is what
    // makes the pass a movement rather than a nudge.
    final destination = Offset(
      constraints.maxWidth / 2,
      constraints.maxHeight * 0.28,
    );
    final hand = Offset(constraints.maxWidth / 2, constraints.maxHeight * 0.76);

    // The capture threshold, as a radius around the destination: reachable with
    // a thumb, tight enough that landing in it is a decision.
    final threshold = cardH * 0.70;

    return ListenableBuilder(
      listenable: beats.repaint,
      builder: (context, _) {
        final light = beats.light.intensity;
        return Stack(
          clipBehavior: Clip.none,
          children: [
            // THE DESTINATION. A concentration of the stage light — not a drop
            // zone, and with no border, rectangle or container anywhere in it.
            // It appears when there is something to pass and tightens as the
            // card approaches, so the feedback is the room responding rather
            // than a target switching on.
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: DestinationLightPainter(
                    centre: destination,
                    radius: threshold,
                    presence: switch (phase) {
                      CardPhase.selected || CardPhase.passing => 1.0,
                      CardPhase.waiting ||
                      CardPhase.revealing ||
                      CardPhase.resolved => 0.55,
                      _ => 0.0,
                    },
                    pull: pull,
                    hue: treatment.hue.hue,
                    light: light,
                  ),
                ),
              ),
            ),

            // The deck: the cards still to come, up and to the left of the
            // destination, where its stacked edges are not covered.
            Positioned(
              // Clear of the left gutter: at 1.34 card-widths from centre the
              // deck ran off the edge of a 411 dp screen.
              left: destination.dx - cardW * 1.08,
              top: destination.dy - cardH * 0.34,
              width: cardW * 0.58,
              height: cardH * 0.58,
              child: Opacity(
                opacity: 0.88,
                child: CustomPaint(
                  painter: DeckPainter(
                    remaining: remainingInDeck,
                    light: light,
                  ),
                ),
              ),
            ),

            // Their card, edge-on at 40% beside the destination — presence, not
            // progress (M4 §3.4).
            if (phase == CardPhase.waiting || phase == CardPhase.revealing)
              _TheirCard(
                centre: destination,
                cardW: cardW,
                cardH: cardH,
                light: light,
                revealing: phase == CardPhase.revealing,
                name: counterpartyName,
              ),

            // The resolved pair, in the light.
            if (phase == CardPhase.resolved && reveal != null)
              ..._resolvedPair(context, destination, cardW, cardH, light),

            // The hand.
            if (phase != CardPhase.resolved)
              for (var i = 0; i < options.length; i++)
                _HandCard(
                  option: options[i],
                  index: i,
                  count: options.length,
                  hand: hand,
                  destination: destination,
                  cardW: cardW,
                  cardH: cardH,
                  threshold: threshold,
                  dealt: dealt,
                  faceUp: _faceUp,
                  reduced: reduced,
                  light: light,
                  chosen: chosenKey == options[i].key,
                  anyChosen: chosenKey != null,
                  inLight: _inLight,
                  phase: phase,
                  drag: chosenKey == options[i].key ? drag : Offset.zero,
                  pull: chosenKey == options[i].key ? pull : 0,
                  onTap: switch (phase) {
                    CardPhase.faceDown => onTurn,
                    CardPhase.choosing => () => onSelect(
                      options[i].key,
                      options[i].label,
                    ),
                    // Tapping your own card passes it. The drag is the
                    // expressive path; the tap is the one that always works.
                    CardPhase.selected =>
                      chosenKey == options[i].key ? onPass : null,
                    _ => null,
                  },
                  onDrag: onDrag,
                  onDragEnd: onDragEnd,
                ),
          ],
        );
      },
    );
  }

  /// Match: the pair overlaps into a single squared stack. Mismatch: they fan
  /// apart and square themselves, both face up and **equal** — same size, same
  /// light, same height. Neither is marked.
  List<Widget> _resolvedPair(
    BuildContext context,
    Offset centre,
    double cardW,
    double cardH,
    double light,
  ) {
    final matched = reveal?.agreedIn(GameType.chemistryCards) ?? false;
    final ownLabel = _label(reveal?.ownOptionKey);
    final theirLabel = _label(reveal?.otherOptionKey);

    final spread = matched ? Space.s1 : Space.s3 + cardW * 0.44;
    final tilt = matched ? 0.0 : 0.035;

    return [
      _PlacedCard(
        left: centre.dx - cardW / 2 - spread,
        top: centre.dy - cardH / 2,
        cardW: cardW,
        cardH: cardH,
        rotation: -tilt,
        light: light,
        label: ownLabel,
        semantics: L10n.of(context).ccA11yOwnCard(ownLabel),
      ),
      _PlacedCard(
        left: centre.dx - cardW / 2 + spread,
        top: centre.dy - cardH / 2 + (matched ? 3 : 0),
        cardW: cardW,
        cardH: cardH,
        rotation: tilt,
        light: light,
        label: theirLabel,
        semantics: L10n.of(
          context,
        ).ccA11yTheirCard(counterpartyName, theirLabel),
      ),
    ];
  }

  String _label(String? key) => options
      .firstWhere(
        (o) => o.key == key,
        orElse: () => const PromptOption(key: '', label: '—'),
      )
      .label;
}

/// One card in the hand, and — once chosen — the card being passed.
class _HandCard extends StatelessWidget {
  const _HandCard({
    required this.option,
    required this.index,
    required this.count,
    required this.hand,
    required this.destination,
    required this.cardW,
    required this.cardH,
    required this.threshold,
    required this.dealt,
    required this.faceUp,
    required this.reduced,
    required this.light,
    required this.chosen,
    required this.anyChosen,
    required this.inLight,
    required this.phase,
    required this.drag,
    required this.pull,
    required this.onTap,
    required this.onDrag,
    required this.onDragEnd,
  });

  final PromptOption option;
  final int index;
  final int count;
  final Offset hand;
  final Offset destination;
  final double cardW;
  final double cardH;
  final double threshold;
  final bool dealt;
  final bool faceUp;
  final bool reduced;
  final double light;
  final bool chosen;
  final bool anyChosen;
  final bool inLight;
  final CardPhase phase;
  final Offset drag;
  final double pull;
  final VoidCallback? onTap;
  final void Function(Offset delta, double threshold, Offset toDestination)
  onDrag;
  final VoidCallback onDragEnd;

  @override
  Widget build(BuildContext context) {
    final mid = (count - 1) / 2;
    final fanAngle = (index - mid) * 0.10;
    // `index - mid` is ±0.5 for two cards, so this is the gap BETWEEN CENTRES.
    final fanX = (index - mid) * (cardW * 0.95);
    final fanY = (index - mid).abs() * 10.0;

    // Home: where this card rests in the hand.
    final home = Offset(hand.dx - cardW / 2 + fanX, hand.dy - cardH / 2 + fanY);
    final toDestination = Offset(
      destination.dx - cardW / 2 - home.dx,
      destination.dy - cardH / 2 - home.dy,
    );

    // The chosen card rises and squares up: it is yours now, and it holds the
    // hand alone.
    final selectedLift = chosen && !inLight
        ? Offset(-fanX, -cardH * 0.12)
        : Offset.zero;

    // THE MAGNET. Inside the threshold the card is drawn toward the destination
    // in proportion to how close it already is, so the last part of the gesture
    // completes itself and the capture is felt rather than guessed at.
    final magnet = chosen
        ? Offset.lerp(Offset.zero, toDestination - drag, pull * 0.45)!
        : Offset.zero;

    final travel = inLight && chosen
        ? toDestination
        : selectedLift + drag + magnet;

    // The card LIFTS off the stage as it is captured: a little larger, and its
    // contact shadow spreads because the object is further from the surface.
    final lift = chosen ? pull : 0.0;

    // The unchosen card recedes toward the deck. It does not grey out or
    // disable — until the server has the answer the choice is still open, and a
    // disabled appearance would lie about that (M2 §3.1).
    final receded = anyChosen && !chosen;
    final gone = receded && inLight;

    return Positioned(
      left: home.dx,
      top: home.dy,
      width: cardW,
      height: cardH,
      child: IgnorePointer(
        ignoring: receded || inLight,
        child: AnimatedOpacity(
          opacity: gone ? 0 : (dealt ? (receded ? 0.26 : 1.0) : 0),
          duration: reduced ? MotionDuration.micro : MotionDuration.standard,
          curve: Easings.settle,
          child: AnimatedSlide(
            offset: dealt
                ? Offset(
                    (travel.dx + (receded ? -cardW * 0.20 : 0)) / cardW,
                    (travel.dy + (receded ? cardH * 0.26 : 0)) / cardH,
                  )
                // Dealt in from the deck: the card arrives from below and behind.
                : const Offset(0, 0.7),
            duration: reduced
                ? Duration.zero
                : (phase == CardPhase.passing && chosen
                      // While a finger is on the card there is no animation at
                      // all: an eased follow is the thing that makes a drag feel
                      // like it is lagging behind the hand.
                      ? Duration.zero
                      : MotionDuration.transition),
            curve: Easings.settle,
            child: AnimatedRotation(
              // Squared once it is yours, and it STAYS squared in the light:
              // "both square themselves" is the reveal, and a card that
              // relaxed back into its fan angle on landing would undo it.
              turns: (chosen ? 0.0 : fanAngle) / (2 * math.pi),
              duration: reduced ? Duration.zero : MotionDuration.transition,
              curve: Easings.settle,
              child: AnimatedScale(
                scale: 1 + lift * 0.06,
                duration: reduced ? Duration.zero : MotionDuration.instant,
                child: _TurningCard(
                  faceUp: faceUp,
                  reduced: reduced,
                  light: light,
                  lift: lift,
                  label: option.label,
                  onTap: onTap,
                  onDrag: chosen && !inLight
                      ? (delta) => onDrag(delta, threshold, toDestination)
                      : null,
                  onDragEnd: chosen && !inLight ? onDragEnd : null,
                  semantics: _semantics(context),
                  // The accessible equivalent of the drag. A user who cannot
                  // drag selects the card and invokes this, and it produces the
                  // same authoritative transition — the same `onAnswer` call,
                  // not a shortcut around it.
                  passAction: chosen && phase == CardPhase.selected
                      ? onTap
                      : null,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  String _semantics(BuildContext context) {
    final l10n = L10n.of(context);
    if (!faceUp) return l10n.ccA11yFaceDown(index + 1, count);
    if (chosen && phase == CardPhase.selected) {
      return l10n.ccA11yYourCardPass(option.label);
    }
    if (anyChosen && !chosen) return l10n.ccA11yNotChosen(option.label);
    // M4 §5 — position and label, so the options are navigable without sight.
    return l10n.a11yOptionOf(index + 1, count, option.label);
  }
}

/// The 3D turn on Y, with the face and back drawn from the painted stock.
///
/// Under reduced motion the card **cross-fades face up with no 3D turn** (M4
/// §3.4). The state change survives; the movement does not.
class _TurningCard extends StatelessWidget {
  const _TurningCard({
    required this.faceUp,
    required this.reduced,
    required this.light,
    required this.label,
    required this.semantics,
    this.lift = 0,
    this.onTap,
    this.onDrag,
    this.onDragEnd,
    this.passAction,
  });

  final bool faceUp;
  final bool reduced;
  final double light;
  final double lift;
  final String label;
  final String semantics;
  final VoidCallback? onTap;
  final ValueChanged<Offset>? onDrag;
  final VoidCallback? onDragEnd;
  final VoidCallback? passAction;

  @override
  Widget build(BuildContext context) => Semantics(
    label: semantics,
    button: onTap != null,
    onTap: onTap,
    // A NAMED action, so it appears in the screen reader's action menu rather
    // than depending on the user knowing that a double tap passes the card.
    customSemanticsActions: passAction == null
        ? null
        : {
            CustomSemanticsAction(label: L10n.of(context).ccPassCard):
                passAction!,
          },
    child: GestureDetector(
      onTap: onTap,
      onPanUpdate: onDrag == null ? null : (d) => onDrag!(d.delta),
      onPanEnd: onDragEnd == null ? null : (_) => onDragEnd!(),
      behavior: HitTestBehavior.opaque,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: faceUp ? 1 : 0),
        duration: reduced
            ? MotionDuration.micro
            : const Duration(milliseconds: 560),
        curve: Easings.standard,
        builder: (context, t, _) {
          if (reduced) {
            // Cross-fade: two stacked cards, no rotation at all.
            return Stack(
              fit: StackFit.expand,
              children: [
                CustomPaint(
                  painter: CardStockPainter(faceUp: false, light: light),
                ),
                Opacity(
                  opacity: t,
                  child: CustomPaint(
                    painter: CardStockPainter(
                      faceUp: true,
                      light: light,
                      lift: lift,
                    ),
                    child: CardFaceText(label: label),
                  ),
                ),
              ],
            );
          }
          final angle = t * math.pi;
          final showFace = t > 0.5;
          return Transform(
            alignment: Alignment.center,
            transform: Matrix4.identity()
              // Perspective, so the turn has a near and a far edge rather than
              // reading as a horizontal squash.
              ..setEntry(3, 2, 0.0012)
              ..rotateY(angle),
            child: showFace
                // The far half of the turn would otherwise show the face
                // mirrored, which is the giveaway that a "3D flip" is two
                // scaled images.
                ? Transform(
                    alignment: Alignment.center,
                    transform: Matrix4.identity()..rotateY(math.pi),
                    child: CustomPaint(
                      painter: CardStockPainter(
                        faceUp: true,
                        light: light,
                        lift: lift,
                        // Mid-turn the card is off the table, so the contact
                        // shadow goes with it.
                        showContactShadow: t > 0.92,
                        curl: ((t - 0.5) / 0.5).clamp(0.0, 1.0),
                      ),
                      child: CardFaceText(label: label),
                    ),
                  )
                : CustomPaint(
                    painter: CardStockPainter(
                      faceUp: false,
                      light: light,
                      showContactShadow: t < 0.08,
                      curl: 1 - (t / 0.5).clamp(0.0, 1.0),
                    ),
                  ),
          );
        },
      ),
    ),
  );
}

/// A card at rest, face up, in the resolved pair.
class _PlacedCard extends StatelessWidget {
  const _PlacedCard({
    required this.left,
    required this.top,
    required this.cardW,
    required this.cardH,
    required this.rotation,
    required this.light,
    required this.label,
    required this.semantics,
  });

  final double left;
  final double top;
  final double cardW;
  final double cardH;
  final double rotation;
  final double light;
  final String label;
  final String semantics;

  @override
  Widget build(BuildContext context) => Positioned(
    left: left,
    top: top,
    width: cardW,
    height: cardH,
    child: Transform.rotate(
      angle: rotation,
      child: Semantics(
        label: semantics,
        child: CustomPaint(
          painter: CardStockPainter(faceUp: true, light: light),
          child: CardFaceText(label: label),
        ),
      ),
    ),
  );
}

/// Their card: visible **edge-on** at 40% while you wait, turning face up beside
/// yours on reveal.
///
/// Edge-on is the point — a card seen from the side is unmistakably a physical
/// object with thickness, and it carries presence without carrying progress.
/// There is no spinner, no bar and no timestamp.
class _TheirCard extends StatelessWidget {
  const _TheirCard({
    required this.centre,
    required this.cardW,
    required this.cardH,
    required this.light,
    required this.revealing,
    required this.name,
  });

  final Offset centre;
  final double cardW;
  final double cardH;
  final double light;
  final bool revealing;
  final String name;

  @override
  Widget build(BuildContext context) => Positioned(
    left: centre.dx - cardW / 2 + cardW * 0.72,
    top: centre.dy - cardH / 2 + 10,
    width: cardW,
    height: cardH,
    child: Semantics(
      label: L10n.of(context).ccA11yTheirCardWaiting(name),
      child: Opacity(
        opacity: 0.4,
        child: Transform(
          alignment: Alignment.center,
          transform: Matrix4.identity()
            ..setEntry(3, 2, 0.0012)
            // Edge-on: all but a sliver of the back is turned away.
            ..rotateY(revealing ? 1.0 : 1.42),
          child: CustomPaint(
            painter: CardStockPainter(
              faceUp: false,
              light: light,
              showContactShadow: false,
            ),
          ),
        ),
      ),
    ),
  );
}

/// The caption line under the stage, and the controls that belong with it.
///
/// This is where **reduced motion inherits the job motion was doing** (rule 37).
/// With full motion the lift, the magnet and the light say "nearly there"; with
/// motion removed the copy says it literally, and the `Pass card` control makes
/// the transition reachable without any gesture at all.
class _Footer extends StatefulWidget {
  const _Footer({
    required this.phase,
    required this.reduced,
    required this.counterpartyName,
    required this.matched,
    required this.onPass,
    required this.onUnselect,
    required this.onNext,
  });

  final CardPhase phase;
  final bool reduced;
  final String counterpartyName;
  final bool? matched;
  final VoidCallback onPass;
  final VoidCallback onUnselect;
  final VoidCallback onNext;

  @override
  State<_Footer> createState() => _FooterState();
}

class _FooterState extends State<_Footer> {
  bool _stillThinking = false;

  @override
  void didUpdateWidget(_Footer old) {
    super.didUpdateWidget(old);
    if (widget.phase == CardPhase.waiting && old.phase != CardPhase.waiting) {
      _stillThinking = false;
      // 20 s with motion, 10 s without — the reduced form compensates for the
      // breath that is not there to say "still going" (M2 §4).
      Future<void>.delayed(Duration(seconds: widget.reduced ? 10 : 20)).then((
        _,
      ) {
        if (mounted && widget.phase == CardPhase.waiting) {
          setState(() => _stillThinking = true);
          announceBeat(
            L10n.of(context).a11yStillWaiting(widget.counterpartyName),
            Directionality.of(context),
          );
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    const brightness = GameStage.stageBrightness;
    final ink = Inks.mid.of(brightness);
    final l10n = L10n.of(context);

    final line = switch (widget.phase) {
      CardPhase.dealing => l10n.ccDealing,
      CardPhase.faceDown => l10n.ccTapToTurn,
      CardPhase.turning => l10n.ccTurning,
      CardPhase.choosing => l10n.ccChooseACard,
      CardPhase.selected => l10n.ccDragToLight,
      CardPhase.passing => l10n.ccLetGo,
      CardPhase.waiting =>
        _stillThinking
            ? l10n.gameStillThinking
            : l10n.gameWaitingFor(widget.counterpartyName),
      CardPhase.revealing => l10n.ccTurningFaceUp,
      // Stated in words, never only in choreography. Neither reads as a win or
      // a loss: one says the answers met, the other says they differ.
      CardPhase.resolved =>
        (widget.matched ?? false) ? l10n.ccSameCard : l10n.gameChoseDifferently,
      CardPhase.transitioning => '',
    };

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          line,
          textAlign: TextAlign.center,
          style: TypeScale.caption.copyWith(
            // Hidden for the silhouette test: the caption is text, and a
            // composition identified partly by reading its caption has not
            // passed the test.
            color: ReviewFlags.silhouette ? const Color(0x00000000) : ink,
          ),
        ),
        if (widget.phase == CardPhase.selected ||
            widget.phase == CardPhase.passing)
          Padding(
            padding: const EdgeInsets.only(top: Space.s3),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _QuietControl(
                  label: l10n.gameChooseAgain,
                  onTap: widget.onUnselect,
                  emphasised: false,
                ),
                const SizedBox(width: Space.s3),
                // The accessible equivalent of the drag, and the reduced-motion
                // path. Same call, same authoritative transition.
                _QuietControl(
                  label: l10n.ccPassCard,
                  onTap: widget.onPass,
                  emphasised: true,
                ),
              ],
            ),
          ),
        if (widget.phase == CardPhase.resolved)
          Padding(
            padding: const EdgeInsets.only(top: Space.s4),
            child: _QuietControl(
              label: l10n.ccNextCard,
              onTap: widget.onNext,
              emphasised: true,
            ),
          ),
      ],
    );
  }
}

/// A quiet control: a pill, 48 dp, no box and no elevation.
class _QuietControl extends StatelessWidget {
  const _QuietControl({
    required this.label,
    required this.onTap,
    required this.emphasised,
  });

  final String label;
  final VoidCallback onTap;
  final bool emphasised;

  @override
  Widget build(BuildContext context) {
    const brightness = GameStage.stageBrightness;
    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Container(
          constraints: const BoxConstraints(minHeight: 48, minWidth: 128),
          alignment: Alignment.center,
          decoration: ShapeDecoration(
            shape: const StadiumBorder(),
            // At most ONE accent-filled element per screen (D-M2-38): the
            // secondary control carries no fill at all.
            color: emphasised
                ? Accents.ember.withValues(alpha: 0.16)
                : const Color(0x00000000),
          ),
          child: Text(
            label,
            style: TypeScale.label.copyWith(
              color: emphasised
                  ? Accents.text(brightness)
                  : Inks.mid.of(brightness),
            ),
          ),
        ),
      ),
    );
  }
}
