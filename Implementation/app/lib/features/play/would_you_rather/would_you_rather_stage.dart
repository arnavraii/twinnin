/// Would You Rather — *the split stage*.
///
/// **The four axes, which are this renderer's identity and are shared with no
/// other game** (`M2-Game-Visual-Language.md` §2.6, M4 §3.1):
///
/// | Axis | Would You Rather |
/// |---|---|
/// | Composition | Full-height vertical diptych, hard light split, 2 pt dark seam |
/// | Gesture | Tap a side, or swipe across the seam |
/// | Material | Two opposed hard light sources, strong edge, short falloff |
/// | Reveal | Inward and horizontal — the halves converge into one pool |
///
/// **What it must not become.** The shared stage now exists because Chemistry
/// Cards needed it, and the temptation is to reach for what is already built:
/// two cards, a hand, a drag to the centre. Every one of those would be the
/// wrong game. There is **no card, no container, no radius and no border** in
/// this renderer — the two halves are lit planes, the choice is made where the
/// thumb already is, and the answers converge sideways rather than turning in
/// place. What *is* reused is the room: surround, light, vignette, chrome, the
/// intensity system, the beat clock, the server lifecycle, the waiting
/// behaviour, the accessibility foundations and the reduced-motion framework.
///
/// The beats:
///
/// 1. **prompt** — live text over the seam, dominant, in the text safe area.
/// 2. **choice** — tap a half, or swipe across the seam toward it. The seam
///    **pulls toward the chosen side**, that half holds full light, the other
///    falls to 44% and a 1 pt `accent.ember` hairline plus a check glyph mark
///    the choice. Nothing is committed: the answer can still be changed.
/// 3. **lock** — commit. The server is told, and only then is it an answer.
/// 4. **waiting** — the shared breath, 100 → 88 → 100 over 2,400 ms. Their
///    avatar present at 40%. No spinner, no bar, no timestamp.
/// 5. **reveal** — the seam dissolves and both halves slide inward into one
///    shared pool. **Both answers arrive at the same instant**; staggering them
///    would imply one matters more.
/// 6. **match** — the seam goes completely and the two halves become one
///    continuous scene. **mismatch** — the seam re-forms as a hairline and the
///    halves hold apart. No red, no shake, no cross, no failure sound, no score.
///    A mismatch is content (rule 24).
library;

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
import '../stage/game_stage.dart';
import '../answer_commit.dart';
import '../stage/game_backdrop.dart';
import 'diptych.dart';
import 'scene.dart';

enum SplitPhase {
  entering,

  /// Both halves equally lit, nothing chosen.
  choosing,

  /// A half is chosen; the seam has pulled. NOT committed.
  chosen,

  /// Committed and accepted.
  waiting,

  revealing,
  resolved,
  transitioning,
}

class WouldYouRatherStage extends StatefulWidget {
  const WouldYouRatherStage({
    required this.level,
    required this.prompt,
    required this.roundLabel,
    required this.levelLabel,
    required this.counterpartyName,
    required this.onAnswer,
    required this.onNextRound,
    required this.onLeave,
    required this.onSafety,
    required this.reveal,
    super.key,
  });

  final IntensityLevel level;
  final RoundPrompt prompt;
  final String roundLabel;
  final String levelLabel;
  final String counterpartyName;

  /// Sends the chosen option KEY — never its label, and never a score.
  final Future<AnswerCommit> Function(String optionKey) onAnswer;
  final Future<Reveal?> Function() reveal;
  final VoidCallback onNextRound;
  final VoidCallback onLeave;
  final VoidCallback onSafety;

  @override
  State<WouldYouRatherStage> createState() => _WouldYouRatherStageState();
}

class _WouldYouRatherStageState extends State<WouldYouRatherStage>
    with TickerProviderStateMixin {
  late StageBeatController _beats;
  SplitPhase _phase = SplitPhase.entering;

  /// 0 → the left half, 1 → the right. Local until the server accepts it.
  int? _chosen;

  /// What this stage has to say about its own last send, or null — which is
  /// almost always. See `GameStage.failure`: the lobby cannot report a failure
  /// that happens while the player is here.
  StageFailure? _failure;
  Reveal? _reveal;

  /// -1 / 0 / 1 — which half is under the finger right now.
  double _pressed = 0;

  /// How far a swipe has travelled across the seam, in logical pixels.
  double _swipe = 0;

  bool get _reduced => MediaQuery.disableAnimationsOf(context);

  @override
  void initState() {
    super.initState();
    _beats = StageBeatController(vsync: this, reduced: false);
    WidgetsBinding.instance.addPostFrameCallback((_) => _enter());
  }

  @override
  void didUpdateWidget(WouldYouRatherStage old) {
    super.didUpdateWidget(old);
    if (old.prompt.roundIndex != widget.prompt.roundIndex) {
      setState(() {
        _chosen = null;
        _reveal = null;
        _pressed = 0;
        _swipe = 0;
        _phase = SplitPhase.entering;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) => _enter());
    }
  }

  @override
  void dispose() {
    _beats.dispose();
    super.dispose();
  }

  Future<void> _enter() async {
    _beats.dispose();
    _beats = StageBeatController(vsync: this, reduced: _reduced);
    await _beats.to(GameBeat.entering);
    if (!mounted) return;
    setState(() => _phase = SplitPhase.choosing);
    await _beats.to(GameBeat.choosing);
  }

  /// Beat 2. The seam pulls toward the chosen side. Nothing is sent.
  Future<void> _choose(int index) async {
    if (_phase != SplitPhase.choosing && _phase != SplitPhase.chosen) return;
    final direction = Directionality.of(context);
    final l10n = L10n.of(context);
    // NOT AWAITED. A haptic is accompanying feedback, never a gate on state
    // progression (M7 G5 decision): awaiting it puts the state change behind a
    // platform round trip that can take arbitrarily long and, in the widget-test
    // environment, never completes at all — which made the accessible route of a
    // renderer untestable while it looked correct on a device.
    unawaited(HapticFeedback.lightImpact()); // light on press (M4 §3.1)
    if (!mounted) return;
    setState(() {
      _chosen = index;
      _swipe = 0;
      _pressed = 0;
      _phase = SplitPhase.chosen;
    });
    announceBeat(l10n.wyrA11yChosen(_label(index)), direction);
  }

  void _unchoose() {
    if (_phase != SplitPhase.chosen) return;
    setState(() {
      _chosen = null;
      _phase = SplitPhase.choosing;
    });
  }

  /// Sends the SAME choice again, through the same single call site (rule 79).
  /// Never a different world, and idempotent server-side for the same key.
  void _retry() {
    setState(() => _failure = null);
    unawaited(_lock());
  }

  /// Beat 3. Commit.
  Future<void> _lock() async {
    final index = _chosen;
    if (index == null || _phase != SplitPhase.chosen) return;
    final direction = Directionality.of(context);
    final l10n = L10n.of(context);

    unawaited(HapticFeedback.mediumImpact()); // medium on lock (M4 §3.1)
    await _beats.to(GameBeat.locked);

    final commit = await widget.onAnswer(widget.prompt.options[index].key);
    if (!mounted) return;
    if (!commit.isCommitted) {
      // The choice goes back to being a choice rather than the UI pretending
      // the answer landed — and the stage SAYS so, rather than leaving the
      // player to read a notice on a screen they are not on.
      setState(() {
        _phase = SplitPhase.chosen;
        _failure = StageFailure(onRetry: commit.isRetryable ? _retry : null);
      });
      return;
    }

    announceBeat(l10n.a11yAnswerLocked(widget.counterpartyName), direction);
    setState(() {
      _failure = null;
      _phase = SplitPhase.waiting;
    });
    await _beats.to(GameBeat.waiting);
    _awaitReveal();
  }

  /// The client never decides a reveal has happened. It asks, and the server
  /// releases the counterparty's key only once both answers are committed.
  Future<void> _awaitReveal() async {
    while (mounted && _phase == SplitPhase.waiting) {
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
      _phase = SplitPhase.revealing;
    });
    await _beats.to(GameBeat.revealing);
    if (!mounted) return;

    final matched = r.agreedIn(GameType.wouldYouRather) ?? false;
    setState(() => _phase = SplitPhase.resolved);

    // `success` on a match, `light` on a mismatch — the SAME as any settle, not
    // a failure buzz (M4 §3.1).
    if (matched) {
      unawaited(HapticFeedback.heavyImpact());
    } else {
      unawaited(HapticFeedback.lightImpact());
    }

    // One key per outcome, never a sentence built by concatenation: a fragment
    // cannot be given correct grammar in another language. Neither says
    // "incorrect" (M4 §5).
    announceBeat(
      matched
          ? l10n.a11yRevealMatched(
              _labelForKey(r.ownOptionKey),
              widget.counterpartyName,
              _labelForKey(r.otherOptionKey),
            )
          : l10n.a11yRevealDiffered(
              _labelForKey(r.ownOptionKey),
              widget.counterpartyName,
              _labelForKey(r.otherOptionKey),
            ),
      direction,
    );

    await _beats.to(matched ? GameBeat.matched : GameBeat.mismatched);
  }

  Future<void> _next() async {
    setState(() => _phase = SplitPhase.transitioning);
    await _beats.to(GameBeat.transition);
    if (!mounted) return;
    widget.onNextRound();
  }

  String _label(int index) => widget.prompt.options.length > index
      ? widget.prompt.options[index].label
      : '—';

  /// Their key arrives as a KEY and is rendered through this participant's own
  /// option labels — which is why answers are compared as keys: in a mixed
  /// en-CA / fr-CA session the two players never saw the same string.
  String _labelForKey(String? key) => widget.prompt.options
      .firstWhere(
        (o) => o.key == key,
        orElse: () => const PromptOption(key: '', label: '—'),
      )
      .label;

  int? _indexForKey(String? key) {
    for (var i = 0; i < widget.prompt.options.length; i++) {
      if (widget.prompt.options[i].key == key) return i;
    }
    return null;
  }

  /// Where the seam sits. Committing pulls it toward the chosen side (M4 §3.1),
  /// and a swipe in progress drags it with the finger.
  double get _seam {
    if (_phase == SplitPhase.resolved &&
        (_reveal?.agreedIn(GameType.wouldYouRather) ?? false)) {
      // A match dissolves the seam entirely; its position stops mattering.
      return 0.5;
    }
    final pulled = switch (_chosen) {
      0 => 0.58,
      1 => 0.42,
      _ => 0.5,
    };
    if (_phase == SplitPhase.choosing && _swipe != 0) {
      final w = MediaQuery.sizeOf(context).width;
      return (0.5 + (_swipe / w) * 0.25).clamp(0.30, 0.70);
    }
    return pulled;
  }

  @override
  Widget build(BuildContext context) {
    final treatment = IntensityTreatment.of(widget.level);
    final reduced = _reduced;
    final matched = _reveal?.agreedIn(GameType.wouldYouRather);
    final theirIndex = _indexForKey(_reveal?.otherOptionKey);

    return GameStage(
      revealed: _reveal != null,
      slot: BackdropSlot.wouldYouRather,
      treatment: treatment,
      beats: _beats,
      promptText: widget.prompt.promptText,
      roundLabel: widget.roundLabel,
      levelLabel: widget.levelLabel,
      onLeave: widget.onLeave,
      onSafety: widget.onSafety,
      // The stage's own pool is suppressed to a thin wash: the two hard sources
      // in the diptych ARE the light here, and a third soft pool over the middle
      // would wash the seam out.
      lightFrom: const Alignment(0, -1.6),
      failure: _failure,
      backdrop: ListenableBuilder(
        listenable: _beats.repaint,
        builder: (context, _) {
          final light = _beats.light.intensity;
          final converge = switch (_phase) {
            SplitPhase.revealing => reduced ? 1.0 : _beats.progress,
            SplitPhase.resolved => (matched ?? false) ? 1.0 : 0.88,
            _ => 0.0,
          };
          return Stack(
            fit: StackFit.expand,
            children: [
              CustomPaint(
                painter: DiptychPainter(
                  hue: treatment.hue.hue,
                  light: light,
                  // ONCE REVEALED, BOTH HALVES ARE LIT EQUALLY. Before the
                  // reveal the dimming says "this is the one you picked"; after
                  // it, the two answers are two answers. Leaving the other side
                  // at 44% would make one of them read as the result and the
                  // other as the deviation, which is a verdict (rule 24).
                  leftState: _phase == SplitPhase.resolved
                      ? HalfState.chosen
                      : switch (_chosen) {
                          null => HalfState.open,
                          0 => HalfState.chosen,
                          _ => HalfState.unchosen,
                        },
                  rightState: _phase == SplitPhase.resolved
                      ? HalfState.chosen
                      : switch (_chosen) {
                          null => HalfState.open,
                          1 => HalfState.chosen,
                          _ => HalfState.unchosen,
                        },
                  seam: _seam,
                  converge: converge,
                  pressed: _pressed,
                  vignette: treatment.vignette,
                  // The two worlds are the supplied image where there is one,
                  // and the painter's where there is not.
                  scenery: !GameBackdropScope.of(context),
                  // Deterministic from the prompt's own source id, so an option
                  // is always the same world — on both devices, and again after
                  // a reconnect.
                  leftScene: SceneArchetype.forOption(
                    sourceId: widget.prompt.sourceId,
                    slotIndex: 0,
                  ),
                  rightScene: SceneArchetype.forOption(
                    sourceId: widget.prompt.sourceId,
                    slotIndex: 1,
                  ),
                  // On a match the agreed world takes the stage.
                  matchedSide:
                      _phase == SplitPhase.resolved && (matched ?? false)
                      ? _indexForKey(_reveal?.ownOptionKey)
                      : null,
                ),
              ),
            ],
          );
        },
      ),
      footer: _Footer(
        phase: _phase,
        reduced: reduced,
        counterpartyName: widget.counterpartyName,
        matched: matched,
        onLock: _lock,
        onUnchoose: _unchoose,
        onNext: _next,
      ),
      child: _Halves(
        options: widget.prompt.options,
        phase: _phase,
        chosen: _chosen,
        theirIndex: theirIndex,
        counterpartyName: widget.counterpartyName,
        seam: _seam,
        reduced: reduced,
        onPress: (v) => setState(() => _pressed = v),
        onChoose: _choose,
        onSwipe: (dx) => setState(() => _swipe += dx),
        onSwipeEnd: (width) {
          final travelled = _swipe;
          setState(() => _swipe = 0);
          // A swipe ACROSS THE SEAM picks the side it travelled toward. The
          // threshold is a fraction of the screen so the gesture has to be
          // deliberate; anything less falls back to the tap it probably was.
          if (travelled.abs() > width * 0.12) {
            _choose(travelled > 0 ? 1 : 0);
          }
        },
      ),
    );
  }
}

/// The two halves: the hit areas, the option text, and the reveal marks.
///
/// The text sits IN the light rather than on a surface — there is no plate, no
/// panel and no container behind it. Contrast is controlled because the light
/// behind it is painted rather than photographic, which is the condition M2 §1.7
/// attaches to needing a scrim.
class _Halves extends StatelessWidget {
  const _Halves({
    required this.options,
    required this.phase,
    required this.chosen,
    required this.theirIndex,
    required this.counterpartyName,
    required this.seam,
    required this.reduced,
    required this.onPress,
    required this.onChoose,
    required this.onSwipe,
    required this.onSwipeEnd,
  });

  final List<PromptOption> options;
  final SplitPhase phase;
  final int? chosen;
  final int? theirIndex;
  final String counterpartyName;
  final double seam;
  final bool reduced;
  final ValueChanged<double> onPress;
  final ValueChanged<int> onChoose;
  final ValueChanged<double> onSwipe;
  final ValueChanged<double> onSwipeEnd;

  bool get _interactive =>
      phase == SplitPhase.choosing || phase == SplitPhase.chosen;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final w = constraints.maxWidth;
      return GestureDetector(
        // The seam-oriented gesture, on the whole stage: a horizontal drag
        // across the middle chooses the side it moves toward.
        onHorizontalDragUpdate: _interactive
            ? (d) => onSwipe(d.delta.dx)
            : null,
        onHorizontalDragEnd: _interactive ? (_) => onSwipeEnd(w) : null,
        child: Stack(
          children: [
            for (var i = 0; i < options.length && i < 2; i++)
              Positioned(
                left: i == 0 ? 0 : w * seam,
                width: i == 0 ? w * seam : w * (1 - seam),
                top: 0,
                bottom: 0,
                child: _Half(
                  option: options[i],
                  index: i,
                  isLeft: i == 0,
                  phase: phase,
                  chosen: chosen,
                  theirs: theirIndex == i,
                  counterpartyName: counterpartyName,
                  reduced: reduced,
                  onPress: (down) => onPress(down ? (i == 0 ? -1 : 1) : 0),
                  onChoose: () => onChoose(i),
                  interactive: _interactive,
                ),
              ),
          ],
        ),
      );
    },
  );
}

class _Half extends StatelessWidget {
  const _Half({
    required this.option,
    required this.index,
    required this.isLeft,
    required this.phase,
    required this.chosen,
    required this.theirs,
    required this.counterpartyName,
    required this.reduced,
    required this.onPress,
    required this.onChoose,
    required this.interactive,
  });

  final PromptOption option;
  final int index;
  final bool isLeft;
  final SplitPhase phase;
  final int? chosen;
  final bool theirs;
  final String counterpartyName;
  final bool reduced;
  final ValueChanged<bool> onPress;
  final VoidCallback onChoose;
  final bool interactive;

  bool get _isChosen => chosen == index;
  bool get _isUnchosen => chosen != null && chosen != index;

  @override
  Widget build(BuildContext context) {
    const brightness = GameStage.stageBrightness;
    final silhouette = ReviewFlags.silhouette;

    // The label sits in the SKY, in the upper third of its half: the forms live
    // low against a high horizon, and a centred label landed on top of them.
    // Text over artwork also needs a scrim, because contrast over a painted
    // world is no more guaranteed than over a photograph (M2 §1.7) — this one is
    // a soft radial behind the words rather than a plate, so nothing acquires
    // an edge.
    final body = Padding(
      padding: const EdgeInsets.fromLTRB(
        Space.s5,
        Space.s10,
        Space.s5,
        Space.s8,
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            option.label,
            textAlign: TextAlign.center,
            // The 28-character fr-CA option budget is the tightest in the
            // product, and it is tight precisely because two options sit side
            // by side at phone width (M4 D-M4-02).
            maxLines: 4,
            style: TypeScale.title.copyWith(
              color: silhouette
                  ? const Color(0x00000000)
                  : Inks.hi
                        .of(brightness)
                        .withValues(
                          // 0.78, not 0.44. The unchosen WORLD recedes; its label
                          // stays legible, because the choice can still be changed
                          // and a greyed-out option would say otherwise (M2 §3.1).
                          // Equal again once revealed, for the same reason the light
                          // is equal: neither answer is the deviation.
                          alpha: _isUnchosen && phase != SplitPhase.resolved
                              ? 0.78
                              : 1.0,
                        ),
            ),
          ),
          if (phase == SplitPhase.resolved) ...[
            const SizedBox(height: Space.s4),
            _WhoChose(
              mine: _isChosen,
              theirs: theirs,
              counterpartyName: counterpartyName,
              hidden: silhouette,
            ),
          ],
        ],
      ),
    );

    return Semantics(
      button: interactive,
      selected: _isChosen,
      // M4 §5 — position and label, so the options are navigable without sight.
      label: _isChosen
          ? L10n.of(context).a11yOptionChosen(index + 1, 2, option.label)
          : L10n.of(context).a11yOptionOf(index + 1, 2, option.label),
      onTap: interactive ? onChoose : null,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: interactive ? onChoose : null,
        onTapDown: interactive ? (_) => onPress(true) : null,
        onTapUp: interactive ? (_) => onPress(false) : null,
        onTapCancel: interactive ? () => onPress(false) : null,
        child: AnimatedScale(
          // Press: 0.975 (M2 §3.1). The chosen half holds it after commit.
          scale: _isChosen && phase != SplitPhase.resolved ? 0.975 : 1.0,
          duration: reduced ? Duration.zero : MotionDuration.instant,
          child: body,
        ),
      ),
    );
  }
}

/// Who chose this side. Both marks are the same size and weight: on a mismatch
/// the two answers are equal, and anything that made one look like the result
/// and the other like the deviation would be a verdict.
class _WhoChose extends StatelessWidget {
  const _WhoChose({
    required this.mine,
    required this.theirs,
    required this.counterpartyName,
    required this.hidden,
  });

  final bool mine;
  final bool theirs;
  final String counterpartyName;
  final bool hidden;

  @override
  Widget build(BuildContext context) {
    const brightness = GameStage.stageBrightness;
    final names = [if (mine) 'You', if (theirs) counterpartyName];
    if (names.isEmpty) return const SizedBox.shrink();
    return Text(
      names.join(' · '),
      textAlign: TextAlign.center,
      style: TypeScale.caption.copyWith(
        color: hidden ? const Color(0x00000000) : Inks.mid.of(brightness),
      ),
    );
  }
}

/// The caption line and the controls.
///
/// Reduced motion inherits the job motion was doing (rule 37): with full motion
/// the seam pulls and the light shifts; with motion removed the copy says which
/// side is chosen and the controls carry the state change.
class _Footer extends StatefulWidget {
  const _Footer({
    required this.phase,
    required this.reduced,
    required this.counterpartyName,
    required this.matched,
    required this.onLock,
    required this.onUnchoose,
    required this.onNext,
  });

  final SplitPhase phase;
  final bool reduced;
  final String counterpartyName;
  final bool? matched;
  final VoidCallback onLock;
  final VoidCallback onUnchoose;
  final VoidCallback onNext;

  @override
  State<_Footer> createState() => _FooterState();
}

class _FooterState extends State<_Footer> {
  bool _stillThinking = false;

  @override
  void didUpdateWidget(_Footer old) {
    super.didUpdateWidget(old);
    if (widget.phase == SplitPhase.waiting && old.phase != SplitPhase.waiting) {
      _stillThinking = false;
      Future<void>.delayed(Duration(seconds: widget.reduced ? 10 : 20)).then((
        _,
      ) {
        if (mounted && widget.phase == SplitPhase.waiting) {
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
      SplitPhase.entering => '',
      SplitPhase.choosing => l10n.wyrTapOrSwipe,
      SplitPhase.chosen => l10n.wyrLockWhenSure,
      SplitPhase.waiting =>
        _stillThinking
            ? l10n.gameStillThinking
            : l10n.gameWaitingFor(widget.counterpartyName),
      SplitPhase.revealing => l10n.wyrBothAnswers,
      // Stated in words, never only in choreography. Neither reads as a win or
      // a loss.
      SplitPhase.resolved =>
        (widget.matched ?? false)
            ? l10n.wyrSameSide
            : l10n.gameChoseDifferently,
      SplitPhase.transitioning => '',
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
        if (widget.phase == SplitPhase.chosen)
          Padding(
            padding: const EdgeInsets.only(top: Space.s3),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _QuietControl(
                  label: l10n.gameChooseAgain,
                  onTap: widget.onUnchoose,
                  emphasised: false,
                ),
                const SizedBox(width: Space.s3),
                // The non-gesture path: the whole round is playable with taps
                // on named controls, and it goes through the same commit.
                _QuietControl(
                  label: l10n.gameLockItIn,
                  onTap: widget.onLock,
                  emphasised: true,
                ),
              ],
            ),
          ),
        if (widget.phase == SplitPhase.resolved)
          Padding(
            padding: const EdgeInsets.only(top: Space.s4),
            child: _QuietControl(
              label: l10n.gameNextQuestion,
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
            // At most ONE accent-filled element per screen (D-M2-38).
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
