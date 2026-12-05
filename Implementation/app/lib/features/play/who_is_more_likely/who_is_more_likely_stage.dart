/// Who Is More Likely — *the balance*.
///
/// **The four axes, which are this renderer's identity and are shared with no
/// other game** (`M2-Game-Visual-Language.md` §2.6, M4 §3.5):
///
/// | Axis | Who Is More Likely |
/// |---|---|
/// | Composition | One shared horizontal beam on a fulcrum, weights at opposing extremes |
/// | Gesture | Push your own weight along the beam and set it down |
/// | Material | Mass and inertia — turned weights, a plank, contact shadows |
/// | Reveal | Rotational — both weights land together and the beam resolves |
///
/// **What makes it different from the other four, and what that costs.** This
/// is the only renderer whose central object is *shared*: one beam showing two
/// people's contributions. Would You Rather's halves are each yours alone
/// until the reveal, and Chemistry Cards' hand is yours alone full stop. A
/// shared object is an information channel unless something stops it being
/// one.
///
/// So this renderer carries an invariant the others do not need:
///
/// > **Before the authoritative reveal, every non-neutral thing visible to a
/// > participant is derivable solely from that participant's own action.**
///
/// It is not enforced by remembering it. It is enforced by the physics: a
/// weight exerts torque only when it is **resting on the beam**, and the
/// counterparty's weight does not rest on the beam until the server reveals.
/// Until then it hovers above their end — present at 60% as M4 requires,
/// casting a soft far shadow, carrying no torque and never moving. A hovering
/// weight cannot tilt a beam, so there is no code path by which their answer
/// could reach the screen early, whatever anyone later adds to this file.
/// `test/renderer_distinction_test.dart` holds that line from the outside too.
///
/// **The reveal is the only moment both weights are on the beam**, and they
/// land together. Same side → the beam tips decisively, 9°. Opposite sides →
/// the weights cancel and **the beam returns level**, which is the right
/// picture for two people who each named the other. A level beam is a
/// *result*, not a failure: no red, no shake, no cross, no error sound, no
/// score (rule 24).
///
/// **Sound is deferred**, consistently with Chemistry Cards and Would You
/// Rather. M4 §3.5 specifies `settle` = a low weighted landing; the weight of
/// that landing is carried here by motion, inertia, the contact shadow closing
/// and the approved medium haptic, and the audio layer is not introduced for
/// one renderer.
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
import 'beam.dart';

enum BalancePhase {
  entering,

  /// Your weight is in your hand. The beam is level and nothing is placed.
  choosing,

  /// Your weight is down on one side. NOT committed — it can still be lifted.
  placed,

  /// Committed and accepted by the server.
  waiting,

  revealing,
  resolved,
  transitioning,
}

/// The two option keys this game stores, and the only two it will accept.
///
/// They are **relative to whoever answered**: `self` means the answering user,
/// `counterparty` means the other one. That is why [Reveal.agreedIn] inverts
/// the comparison for this game — two people who agree produce different keys.
/// Participant NAMES never enter the catalogue or an answer row, so a display
/// name changing later cannot alter what a historical answer meant.
const kSelfKey = 'self';
const kCounterpartyKey = 'counterparty';

class WhoIsMoreLikelyStage extends StatefulWidget {
  const WhoIsMoreLikelyStage({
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

  /// Sends the chosen option KEY — never a name, never a user id, never a
  /// score.
  final Future<AnswerCommit> Function(String optionKey) onAnswer;
  final Future<Reveal?> Function() reveal;
  final VoidCallback onNextRound;
  final VoidCallback onLeave;
  final VoidCallback onSafety;

  @override
  State<WhoIsMoreLikelyStage> createState() => _WhoIsMoreLikelyStageState();
}

class _WhoIsMoreLikelyStageState extends State<WhoIsMoreLikelyStage>
    with TickerProviderStateMixin {
  late StageBeatController _beats;
  BalancePhase _phase = BalancePhase.entering;

  /// What this stage has to say about its own last send, or null — which is
  /// almost always. See `GameStage.failure`.
  StageFailure? _failure;

  /// Where YOUR weight is. Null until you place it; local until the server
  /// accepts it.
  BeamSide? _placed;

  Reveal? _reveal;

  /// How far your weight has been dragged, in logical pixels, before release.
  double _drag = 0;

  bool get _reduced => MediaQuery.disableAnimationsOf(context);

  @override
  void initState() {
    super.initState();
    _beats = StageBeatController(vsync: this, reduced: false);
    WidgetsBinding.instance.addPostFrameCallback((_) => _enter());
  }

  @override
  void didUpdateWidget(WhoIsMoreLikelyStage old) {
    super.didUpdateWidget(old);
    if (old.prompt.roundIndex != widget.prompt.roundIndex) {
      setState(() {
        _placed = null;
        _reveal = null;
        _drag = 0;
        _phase = BalancePhase.entering;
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
    setState(() => _phase = BalancePhase.choosing);
    await _beats.to(GameBeat.choosing);
  }

  /// Place your weight on a side. Nothing is sent: selection alone never
  /// commits, and the undo stays available until it does (rule 79).
  Future<void> _place(BeamSide side) async {
    if (_phase != BalancePhase.choosing && _phase != BalancePhase.placed) {
      return;
    }
    final direction = Directionality.of(context);
    final l10n = L10n.of(context);
    // NOT AWAITED, and that is deliberate. A haptic is feedback, not a
    // precondition: awaiting it puts a state change behind a platform round
    // trip that can take arbitrarily long and, in the widget-test
    // environment, never completes at all — which is how the accessible route
    // came to be untestable while looking correct on a device.
    unawaited(HapticFeedback.lightImpact()); // light on push (M4 §3.5)
    setState(() {
      _placed = side;
      _drag = 0;
      _phase = BalancePhase.placed;
    });
    announceBeat(l10n.wimlA11yPlaced(_nameFor(side, l10n)), direction);
  }

  void _lift() {
    if (_phase != BalancePhase.placed) return;
    setState(() {
      _placed = null;
      _drag = 0;
      _phase = BalancePhase.choosing;
    });
  }

  /// Commit.
  ///
  /// **The one `onAnswer` call site in this renderer.** The drag and the two
  /// accessible buttons both arrive here, so the accessible route takes the
  /// same authoritative path rather than becoming a shortcut around domain
  /// state (rule 79). `test/renderer_distinction_test.dart` counts it.
  /// Sends the SAME weight again, through the same single call site (rule 79):
  /// never the other participant's side, and idempotent for the same key.
  void _retry() {
    setState(() => _failure = null);
    unawaited(_commit());
  }

  Future<void> _commit() async {
    final side = _placed;
    if (side == null || _phase != BalancePhase.placed) return;
    final direction = Directionality.of(context);
    final l10n = L10n.of(context);

    unawaited(HapticFeedback.mediumImpact()); // medium on settle (M4 §3.5)
    await _beats.to(GameBeat.locked);

    final commit = await widget.onAnswer(
      side == BeamSide.own ? kSelfKey : kCounterpartyKey,
    );
    if (!mounted) return;
    if (!commit.isCommitted) {
      // The weight goes back to being placed rather than the UI pretending it
      // landed — and the stage SAYS so. A weight that silently stops being
      // committed is indistinguishable from one that was never pushed.
      setState(() {
        _phase = BalancePhase.placed;
        _failure = StageFailure(onRetry: commit.isRetryable ? _retry : null);
      });
      return;
    }

    announceBeat(l10n.a11yAnswerLocked(widget.counterpartyName), direction);
    setState(() {
      _failure = null;
      _phase = BalancePhase.waiting;
    });
    await _beats.to(GameBeat.waiting);
    _awaitReveal();
  }

  /// The client never decides a reveal has happened, and never simulates the
  /// counterparty's answer locally. It asks; the server releases the other key
  /// only once both answers are committed.
  Future<void> _awaitReveal() async {
    while (mounted && _phase == BalancePhase.waiting) {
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
      _phase = BalancePhase.revealing;
    });
    await _beats.to(GameBeat.revealing);
    if (!mounted) return;

    // Inverted for this game, and the model enforces that rather than this
    // file remembering it: two people who agree answered with DIFFERENT keys.
    final agreed = r.agreedIn(GameType.whoIsMoreLikely) ?? false;
    setState(() => _phase = BalancePhase.resolved);

    // `heavy` on agreement, `light` on a level beam — the same settle either
    // way, never a failure buzz (rule 24).
    unawaited(
      agreed ? HapticFeedback.heavyImpact() : HapticFeedback.lightImpact(),
    );

    announceBeat(
      agreed
          ? l10n.a11yRevealMatched(
              _nameForKey(r.ownOptionKey, l10n),
              widget.counterpartyName,
              _theirNameForKey(r.otherOptionKey, l10n),
            )
          : l10n.a11yRevealDiffered(
              _nameForKey(r.ownOptionKey, l10n),
              widget.counterpartyName,
              _theirNameForKey(r.otherOptionKey, l10n),
            ),
      direction,
    );

    await _beats.to(agreed ? GameBeat.matched : GameBeat.mismatched);
  }

  Future<void> _next() async {
    setState(() => _phase = BalancePhase.transitioning);
    await _beats.to(GameBeat.transition);
    if (!mounted) return;
    widget.onNextRound();
  }

  // ---------------------------------------------------------------- naming
  //
  // Presentation only, every time. The stored answer is `self` or
  // `counterparty`; these turn a key into the person it meant, FROM THE
  // PERSPECTIVE OF WHOEVER ANSWERED IT.

  String _nameFor(BeamSide side, L10n l10n) =>
      side == BeamSide.own ? l10n.wimlYou : widget.counterpartyName;

  /// A key this participant answered.
  String _nameForKey(String? key, L10n l10n) =>
      key == kSelfKey ? l10n.wimlYou : widget.counterpartyName;

  /// A key the OTHER participant answered — so `self` means *them*, and
  /// `counterparty` means *you*. Getting this backwards is the same mistake
  /// `agreedIn` exists to prevent, one layer up.
  String _theirNameForKey(String? key, L10n l10n) =>
      key == kSelfKey ? widget.counterpartyName : l10n.wimlYou;

  // ---------------------------------------------------------------- physics

  /// Which side the counterparty's weight landed on, in THIS participant's
  /// frame of reference. Null until the server reveals — and that null is the
  /// privacy model: there is no other source for it.
  BeamSide? get _theirSide {
    final r = _reveal;
    if (r == null || !r.revealed || r.otherOptionKey == null) return null;
    // Their `self` is this participant's counterparty, and vice versa.
    return r.otherOptionKey == kSelfKey ? BeamSide.theirs : BeamSide.own;
  }

  bool get _theirsResting => _theirSide != null;

  /// Torque, in degrees, positive toward the counterparty's end.
  ///
  /// Computed from the weights that are RESTING. Before the reveal that is only
  /// this participant's, so the angle cannot carry information that has not
  /// been released.
  double get _tilt {
    double t = 0;
    if (_placed != null && _phase != BalancePhase.choosing) {
      t += _placed == BeamSide.theirs ? 5 : -5;
    }
    final theirs = _theirSide;
    if (theirs != null) {
      t += theirs == BeamSide.theirs ? 4 : -4;
    }
    return t;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final treatment = IntensityTreatment.of(widget.level);
    final reduced = _reduced;
    final resolved = _phase == BalancePhase.resolved;
    final agreed = _reveal?.agreedIn(GameType.whoIsMoreLikely);

    return GameStage(
      revealed: _reveal != null,
      slot: BackdropSlot.whoIsMoreLikely,
      failure: _failure,
      treatment: treatment,
      beats: _beats,
      promptText: widget.prompt.promptText,
      roundLabel: widget.roundLabel,
      levelLabel: widget.levelLabel,
      onLeave: widget.onLeave,
      onSafety: widget.onSafety,
      // The pool runs wide and low, along the beam rather than down onto an
      // object — the composition is horizontal and the light has to agree.
      lightFrom: const Alignment(0, 0.12),
      backdrop: ListenableBuilder(
        listenable: _beats.repaint,
        builder: (context, _) {
          // The descent of both weights, driven by the shared beat clock so the
          // landing lands with the light. Under reduced motion they are simply
          // down: the state arrives, the travel does not (M2 §4).
          final lift = switch (_phase) {
            BalancePhase.revealing => reduced ? 1.0 : _beats.progress,
            BalancePhase.resolved || BalancePhase.transitioning => 1.0,
            _ => 0.0,
          };

          return CustomPaint(
            painter: BeamPainter(
              reduced: reduced,
              silhouette: ReviewFlags.silhouette,
              state: BeamState(
                hue: treatment.hue.hue,
                tiltDegrees: _tilt,
                lift: lift,
                own: Weight(
                  monogram: l10n.wimlYou.characters.take(1).toString(),
                  side: _placed,
                  // Your weight is down from the moment you place it. That is
                  // your own action, so it may show.
                  resting: _placed != null,
                  presence: 1,
                ),
                theirs: Weight(
                  monogram: _initial(widget.counterpartyName),
                  side: _theirSide,
                  resting: _theirsResting,
                  // M4 §3.5 — present at 60%, the most present of the five.
                  presence: 0.6,
                ),
              ),
            ),
          );
        },
      ),
      footer: _Footer(
        phase: _phase,
        onCommit: _commit,
        onLift: _lift,
        onNext: _next,
      ),
      child: _Surface(
        phase: _phase,
        placed: _placed,
        reduced: reduced,
        counterpartyName: widget.counterpartyName,
        resolved: resolved,
        agreed: agreed,
        // Null when the agreed participant is the CALLER, which selects the
        // pronoun sentence rather than one with a label dropped into it.
        agreedName: resolved && (agreed ?? false)
            ? (_reveal?.ownOptionKey == kSelfKey
                  ? null
                  : widget.counterpartyName)
            : null,
        agreedIsYou:
            resolved && (agreed ?? false) && _reveal?.ownOptionKey == kSelfKey,
        onPlace: _place,
        onDrag: (dx) => setState(() => _drag = dx),
        drag: _drag,
      ),
    );
  }

  static String _initial(String name) {
    final trimmed = name.trim();
    return trimmed.isEmpty ? '?' : trimmed.characters.take(1).toString();
  }
}

/// The interaction surface: two halves of the beam you can push a weight onto,
/// plus the stated beam reading.
///
/// It paints nothing. The beam is the backdrop; this is the hit geometry, the
/// semantics and the one text line that says in words what the angle says in
/// degrees.
class _Surface extends StatelessWidget {
  const _Surface({
    required this.phase,
    required this.placed,
    required this.reduced,
    required this.counterpartyName,
    required this.resolved,
    required this.agreed,
    required this.agreedName,
    required this.agreedIsYou,
    required this.onPlace,
    required this.onDrag,
    required this.drag,
  });

  final BalancePhase phase;
  final BeamSide? placed;
  final bool reduced;
  final String counterpartyName;
  final bool resolved;
  final bool? agreed;
  final String? agreedName;
  final bool agreedIsYou;
  final void Function(BeamSide) onPlace;
  final ValueChanged<double> onDrag;
  final double drag;

  bool get _open =>
      phase == BalancePhase.choosing || phase == BalancePhase.placed;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);

    return Column(
      children: [
        Expanded(
          child: Row(
            children: [
              for (final side in BeamSide.values)
                Expanded(
                  child: _Half(
                    label: side == BeamSide.own
                        ? l10n.wimlYou
                        : counterpartyName,
                    enabled: _open,
                    chosen: placed == side,
                    onPlace: () => onPlace(side),
                    onDrag: onDrag,
                    drag: drag,
                  ),
                ),
            ],
          ),
        ),
        // THE STATED BEAM READING (M4-Final-Exit-Report). The outcome of this
        // game is an ANGLE, and an angle cannot be heard, cannot survive
        // greyscale and cannot be read at a glance at 180% text. Under reduced
        // motion it is the only thing carrying the resolution, which is rule 37
        // exactly: copy inherits the job motion was doing.
        Padding(
          padding: const EdgeInsets.fromLTRB(Space.s6, 0, Space.s6, Space.s4),
          child: Semantics(
            // The stated beam reading, as its own node and announced when it
            // changes: under reduced motion it is the only thing carrying the
            // resolution (rule 37).
            container: true,
            liveRegion: resolved,
            label: _reading(l10n),
            excludeSemantics: true,
            // A plain Text with stage tokens, NOT `TwinninText`. That
            // component asserts a `SurfaceScope`, which every Class B screen
            // declares and a Class A Theatre stage deliberately does not —
            // the stage is its own surface. On a device the assertion threw
            // during build and the reading silently never rendered, which is
            // how the game's only stated outcome went missing in plain sight.
            child: Text(
              _reading(l10n),
              textAlign: TextAlign.center,
              style: TypeScale.body.copyWith(
                // Invisible under the silhouette flag, like every other text
                // layer on the stage. The four-axis test asks whether the
                // COMPOSITION identifies the game, and a renderer whose own
                // copy survives the test is answering a different question —
                // the first silhouette capture left the beam reading and both
                // footer verbs on screen.
                color: ReviewFlags.silhouette
                    ? const Color(0x00000000)
                    : resolved
                    ? Inks.hi.of(GameStage.stageBrightness)
                    : Inks.mid.of(GameStage.stageBrightness),
                decoration: TextDecoration.none,
              ),
            ),
          ),
        ),
      ],
    );
  }

  String _reading(L10n l10n) {
    if (resolved) {
      // Level is a result. It is stated as what happened — you each named the
      // other — never as a miss (rules 24, 36).
      if (!(agreed ?? false)) return l10n.wimlBeamLevel;
      return agreedIsYou
          ? l10n.wimlBeamTippedYou
          : l10n.wimlBeamTipped(agreedName ?? counterpartyName);
    }
    return switch (phase) {
      // Says only what this participant's own weight is doing. There is
      // nothing true to say about the other one yet, and saying anything would
      // be the side channel this renderer exists to not have.
      BalancePhase.waiting || BalancePhase.revealing => l10n.wimlBeamHeld,
      BalancePhase.placed => l10n.wimlBeamHeld,
      _ => l10n.wimlWeighItUp,
    };
  }
}

/// One half of the beam as a target.
///
/// A push with inertia, and a tap that does the same thing. Both are the same
/// local placement; neither commits.
class _Half extends StatelessWidget {
  const _Half({
    required this.label,
    required this.enabled,
    required this.chosen,
    required this.onPlace,
    required this.onDrag,
    required this.drag,
  });

  final String label;
  final bool enabled;
  final bool chosen;
  final VoidCallback onPlace;
  final ValueChanged<double> onDrag;
  final double drag;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);

    return Semantics(
      // The accessible equivalent of the push. Same handler, same path, no
      // separate answer semantics.
      button: enabled,
      selected: chosen,
      label: l10n.wimlA11yChoose(label),
      excludeSemantics: true,
      // A NODE OF ITS OWN. The shared stage annotates its root with the entry
      // announcement and leaves `explicitChildNodes` at its default, so a
      // descendant that does not declare itself a container is merged into
      // that one node — which is how the two choices in this game would have
      // become one unreachable sentence. Declared here rather than by
      // changing the stage, because the stage is shared with two approved
      // renderers and this is not their problem to inherit.
      container: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: enabled ? onPlace : null,
        onHorizontalDragUpdate: enabled
            ? (d) => onDrag(drag + d.delta.dx)
            : null,
        // Released past the travel M4 specifies, in the direction of this
        // half. The visible destination and the region that accepts the
        // release are the same region — a renderer must never show capture and
        // then reject the release (rule 79).
        onHorizontalDragEnd: enabled
            ? (_) {
                if (drag.abs() >= BeamPainter.travel) onPlace();
                onDrag(0);
              }
            : null,
        child: const SizedBox.expand(),
      ),
    );
  }
}

/// The footer controls.
///
/// Its own verbs. "Set it down" and "Pick it up" are this renderer's, because
/// the gesture is weight in a hand; Would You Rather locks a choice in and
/// Chemistry Cards passes a card, and three renderers sharing a verb is how
/// three renderers start sharing an interaction (rule 79).
class _Footer extends StatelessWidget {
  const _Footer({
    required this.phase,
    required this.onCommit,
    required this.onLift,
    required this.onNext,
  });

  final BalancePhase phase;
  final VoidCallback onCommit;
  final VoidCallback onLift;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);

    if (phase == BalancePhase.resolved) {
      return _Control(label: l10n.wimlNextStatement, onTap: onNext, lead: true);
    }
    if (phase != BalancePhase.placed) {
      // Nothing to commit and nothing to undo. Deliberately empty rather than
      // disabled: a dimmed button a user cannot use is a question they have to
      // answer every time they look at it.
      return const SizedBox(height: Layout.touchTarget);
    }
    return Row(
      children: [
        Expanded(
          child: _Control(label: l10n.wimlPickItUp, onTap: onLift),
        ),
        const SizedBox(width: Space.s3),
        Expanded(
          child: _Control(
            label: l10n.wimlSetItDown,
            onTap: onCommit,
            lead: true,
          ),
        ),
      ],
    );
  }
}

/// A stage control. Not a Pill and not a Material button: the stage is Class A
/// Theatre and its controls are lit type on the world, never a component
/// borrowed from Class B (rule 71).
class _Control extends StatelessWidget {
  const _Control({required this.label, required this.onTap, this.lead = false});

  final String label;
  final VoidCallback onTap;

  /// The one element per screen permitted to carry the accent (rule 22).
  final bool lead;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      container: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          height: Layout.touchTarget,
          child: Center(
            child: AnimatedDefaultTextStyle(
              duration: MotionDuration.micro,
              style: TypeScale.label.copyWith(
                color: ReviewFlags.silhouette
                    ? const Color(0x00000000)
                    : lead
                    ? Accents.emberText
                    : Inks.mid.of(GameStage.stageBrightness),
                decoration: TextDecoration.none,
              ),
              child: Text(label),
            ),
          ),
        ),
      ),
    );
  }
}
