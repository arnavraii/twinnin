/// Guess Me — *the mirror*.
///
/// **The four axes, which are this renderer's identity and are shared with no
/// other game** (`M2-Game-Visual-Language.md` §2.6, M4 §3.3, M7 · G3
/// decisions 4 and 5):
///
/// | Axis | Guess Me |
/// |---|---|
/// | Composition | An upper/lower asymmetric mirror on a HORIZONTAL axis — your side lit above, theirs in shadow below |
/// | Gesture | Carry a choice DOWNWARD: a guess crosses the axis into their side, a truthful answer stops on the glass |
/// | Material | Glass and shadow — a darkened reflective plane, reflections, a faint trail |
/// | Reveal | Their side lights from behind and their contribution RISES; the same answer coincides, different answers rest BESIDE one another |
///
/// **This is the only game where the two answers are not the same kind of
/// thing.** One participant is the round's *subject* and answers truthfully
/// about themselves; the other is the *predictor* and answers with what they
/// think the subject said. Both send an ordinary option key, and the role is
/// what the key means (M7 · G3 decisions 1 and 2).
///
/// **The role is read, never chosen.** It arrives on the round from the server
/// (`RoundPrompt.role`) and nothing in this file can set it: there is no
/// toggle, no parameter and no default. A Guess Me round that arrives with no
/// role is not guessed at — the options are inert and the stage says so,
/// because a renderer that picked a role would be deciding whose answer is the
/// truth.
///
/// **The geography follows the role, and it is the same sentence on both
/// devices: a guess crosses the mirror toward the person it is about.** The
/// predictor carries a guess down through the axis and it rests on the
/// subject's side. The subject sets a truthful answer on the glass, on their
/// own side, and it does not cross. At the reveal the other participant's
/// contribution rises from the far side — for the subject that means the guess
/// arrives up through the axis, having crossed toward them.
///
/// **Before the authoritative reveal, the far side says nothing.** The figure
/// in the dark glass is static; the reading line speaks only about this
/// participant's own choice; the waiting state is identical whether or not the
/// other participant has answered. Their option, its timing and its accuracy
/// have exactly one source in this file — a `Reveal` the server marked
/// `revealed` — and until that exists there is no value to leak.
///
/// **Different answers are two answers.** On a guess that does not match, the
/// subject's answer rises BESIDE the guess, on the same baseline, at the same
/// weight, each under a caption that says whose it is. Never beneath it, which
/// would read as an answer and its correction (decision 5 supersedes M2's
/// earlier wording). No red, no cross, no error sound, no grading word and no
/// score (rule 24): *you guessed one thing; they chose another.*
///
/// **Sound is deferred**, consistently with the three approved renderers. The
/// approved haptics carry the two moments M4 §3.3 names: light as a choice
/// reaches the mirror, medium as their side lights.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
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
import 'mirror.dart';

enum MirrorPhase {
  entering,

  /// Every option is waiting on the lit side. Nothing is placed.
  choosing,

  /// One option is resting on the mirror. NOT committed — it can be taken
  /// back, or another one placed instead.
  placed,

  /// Committed and accepted by the server.
  waiting,

  revealing,
  resolved,
  transitioning,
}

class GuessMeStage extends StatefulWidget {
  const GuessMeStage({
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

  /// The round, including this participant's server-assigned role in it.
  final RoundPrompt prompt;
  final String roundLabel;
  final String levelLabel;
  final String counterpartyName;

  /// Sends the chosen option KEY. Never a role, never a user id, never a
  /// score: the server already knows who the subject is and reads the key's
  /// meaning from that.
  final Future<AnswerCommit> Function(String optionKey) onAnswer;
  final Future<Reveal?> Function() reveal;
  final VoidCallback onNextRound;
  final VoidCallback onLeave;
  final VoidCallback onSafety;

  @override
  State<GuessMeStage> createState() => _GuessMeStageState();
}

class _GuessMeStageState extends State<GuessMeStage>
    with TickerProviderStateMixin {
  late StageBeatController _beats;

  /// Drives a choice between its slot and its rest. Separate from the beat
  /// clock because a choice can be placed and taken back many times inside one
  /// beat.
  late final AnimationController _settle;

  MirrorPhase _phase = MirrorPhase.entering;

  /// What this stage has to say about its own last send, or null — which is
  /// almost always. Local to the stage because the failure is the stage's:
  /// a message about it anywhere else is a message the player will not read.
  StageFailure? _failure;

  /// The option resting on the mirror. Null until one is placed; local until
  /// the server accepts it.
  int? _placed;

  /// A commit is in flight. Closes the undo for exactly as long as the answer
  /// is somewhere between this device and the server.
  bool _sending = false;

  /// The option under the finger, and how far it has been carried.
  int? _carried;
  double _carriedPx = 0;
  double _carriedTravel = 0;

  /// The carried option's centre is inside its capture region. One flag, read
  /// by the painter's flare AND by the release — so the mirror can never show
  /// a capture and then refuse the release (rule 79).
  bool _crossed = false;

  List<double> _from = const [];
  List<double> _to = const [];

  Reveal? _reveal;

  final _worldKey = GlobalKey();
  final _mirrorKey = GlobalKey();

  /// The mirror area, measured in the painter's coordinates. The backdrop is
  /// full-bleed and the labels are laid out between the prompt and the footer,
  /// so the axis the painter draws is positioned from where the labels
  /// actually are rather than from a fraction both sides hope to agree on.
  final _band = ValueNotifier<Rect?>(null);

  /// Where the stage's pool falls: on this participant's options, measured.
  ///
  /// The shared stage reserves a band beneath the chrome for the prompt, and
  /// the reading line and the footer take what their text needs, so where the
  /// options end up is a result of layout and not a fraction of the screen. A
  /// fixed aim lit an empty stretch of stage above them and left the options
  /// in the falloff (seen on the first device frame). So the aim is taken
  /// from the same measurement the axis is; the value here is only where the
  /// pool waits for the first layout.
  Alignment _pool = const Alignment(0, 0.2);

  bool get _reduced => MediaQuery.disableAnimationsOf(context);

  /// Server-assigned. Null means the round carries no role, and nothing below
  /// substitutes one.
  RoundRole? get _role => widget.prompt.role;

  /// A guess crosses the axis. A truthful answer does not.
  bool get _across => _role == RoundRole.predictor;

  int get _count => widget.prompt.options.length;

  bool get _open =>
      _role != null &&
      !_sending &&
      (_phase == MirrorPhase.choosing || _phase == MirrorPhase.placed);

  MirrorGeometry? get _geometry {
    final band = _band.value;
    return band == null || _count == 0 ? null : MirrorGeometry(band, _count);
  }

  @override
  void initState() {
    super.initState();
    _beats = StageBeatController(vsync: this, reduced: false);
    _settle = AnimationController(
      vsync: this,
      duration: MotionDuration.standard,
      value: 1,
    );
    _rest();
    WidgetsBinding.instance.addPostFrameCallback((_) => _enter());
  }

  @override
  void didUpdateWidget(GuessMeStage old) {
    super.didUpdateWidget(old);
    if (old.prompt.roundIndex != widget.prompt.roundIndex) {
      setState(() {
        _placed = null;
        _sending = false;
        _carried = null;
        _carriedPx = 0;
        _carriedTravel = 0;
        _crossed = false;
        _reveal = null;
        _phase = MirrorPhase.entering;
        _rest();
      });
      WidgetsBinding.instance.addPostFrameCallback((_) => _enter());
    }
  }

  @override
  void dispose() {
    _beats.dispose();
    _settle.dispose();
    _band.dispose();
    super.dispose();
  }

  /// Every option back in its slot, with no travel pending. M4 §3.3: on
  /// transition "guesses return above the line".
  void _rest() {
    _from = List<double>.filled(_count, 0);
    _to = List<double>.filled(_count, 0);
    _settle.value = 1;
  }

  Future<void> _enter() async {
    if (!mounted) return;
    final spent = _beats;
    setState(() {
      _beats = StageBeatController(vsync: this, reduced: _reduced);
    });
    spent.dispose();
    await _beats.to(GameBeat.entering);
    if (!mounted) return;
    final direction = Directionality.of(context);
    final l10n = L10n.of(context);
    setState(() => _phase = MirrorPhase.choosing);
    // The role is the first thing a screen-reader user needs and the one thing
    // the picture carries entirely by position. Said once, as the round opens.
    final role = _role;
    if (role != null) {
      announceBeat(
        role == RoundRole.predictor
            ? l10n.guessMeA11yRolePredictor(widget.counterpartyName)
            : l10n.guessMeA11yRoleSubject(widget.counterpartyName),
        direction,
      );
    }
    await _beats.to(GameBeat.choosing);
  }

  // ----------------------------------------------------------------- travel

  /// How far option [index] is from its slot (0) toward its rest (1).
  double _travel(int index) {
    if (_carried == index) return _carriedTravel;
    if (index >= _to.length) return 0;
    final t = Easings.settle.transform(_settle.value);
    return _from[index] + (_to[index] - _from[index]) * t;
  }

  /// Send every option to where it belongs given what is [placed], starting
  /// from wherever each one currently is — including under a finger.
  void _settleTo(int? placed) {
    _from = [for (var i = 0; i < _count; i++) _travel(i)];
    _to = [for (var i = 0; i < _count; i++) i == placed ? 1.0 : 0.0];
    if (_reduced) {
      // The state arrives; the travel does not (M4 §3.3: "guess appears across
      // the line").
      _settle.value = 1;
    } else {
      _settle.forward(from: 0);
    }
  }

  /// The finger moved while holding option [index].
  void _carry(int index, double delta) {
    final geometry = _geometry;
    if (!_open || geometry == null || index == _placed) return;
    final px = (_carried == index ? _carriedPx : 0.0) + delta;
    final reach = geometry.reach(index, across: _across);
    final travel = reach <= 0 ? 0.0 : (px / reach).clamp(0.0, 1.0);
    final crossed = travel >= geometry.captureAt(index, across: _across);
    if (crossed && !_crossed) {
      // Light as the choice reaches the mirror (M4 §3.3). Feedback, never a
      // gate: not awaited.
      unawaited(HapticFeedback.lightImpact());
    }
    setState(() {
      _carried = index;
      _carriedPx = px;
      _carriedTravel = travel;
      _crossed = crossed;
    });
  }

  /// The finger let go of option [index].
  void _release(int index) {
    if (_carried != index) return;
    if (_crossed) {
      _place(index);
      return;
    }
    // Short of the mirror: it goes back to its slot, and whatever was already
    // placed stays placed.
    _settleTo(_placed);
    setState(() {
      _carried = null;
      _carriedPx = 0;
      _carriedTravel = 0;
    });
  }

  /// Rest option [index] on the mirror. Nothing is sent: selection alone never
  /// commits, and the undo stays available until it does (rule 79).
  ///
  /// The drag and the option buttons both arrive here.
  void _place(int index) {
    final role = _role;
    if (role == null || !_open || index >= _count) return;
    final direction = Directionality.of(context);
    final l10n = L10n.of(context);
    if (!_crossed) unawaited(HapticFeedback.lightImpact());
    _settleTo(index);
    setState(() {
      _placed = index;
      _carried = null;
      _carriedPx = 0;
      _carriedTravel = 0;
      _crossed = false;
      _phase = MirrorPhase.placed;
    });
    final label = widget.prompt.options[index].label;
    announceBeat(
      role == RoundRole.predictor
          ? l10n.guessMeA11yGuessPlaced(label, widget.counterpartyName)
          : l10n.guessMeA11yAnswerPlaced(label),
      direction,
    );
  }

  void _takeBack() {
    if (_phase != MirrorPhase.placed || _sending) return;
    _settleTo(null);
    setState(() {
      _placed = null;
      _phase = MirrorPhase.choosing;
    });
  }

  // -------------------------------------------------------------- lifecycle

  /// Commit.
  ///
  /// **The one answer call site in this renderer.** The cross-mirror drag and
  /// the accessible buttons both place a choice and both commit it here, so the
  /// accessible route takes the same authoritative path rather than becoming a
  /// shortcut around domain state (rule 79).
  /// `test/renderer_distinction_test.dart` counts it.
  ///
  /// What is sent is the option key and nothing else. Whether that key is a
  /// truthful answer or a prediction is the server's to say, from the role it
  /// assigned.
  Future<void> _commit() async {
    final index = _placed;
    if (index == null || !_open || _phase != MirrorPhase.placed) return;
    final direction = Directionality.of(context);
    final l10n = L10n.of(context);

    setState(() => _sending = true);
    await _beats.to(GameBeat.locked);

    final commit = await widget.onAnswer(widget.prompt.options[index].key);
    if (!mounted) return;
    if (!commit.isCommitted) {
      // Nothing authoritative happened, so the mirror does not pretend the
      // choice was kept — AND IT SAYS SO. Returning it to `placed` in silence
      // is what made this read as the choice quietly un-committing itself.
      // The choice stays exactly where the player put it; only the sending
      // failed, and only the sending is what is offered again.
      setState(() {
        _sending = false;
        _failure = StageFailure(onRetry: commit.isRetryable ? _retry : null);
      });
      return;
    }

    announceBeat(l10n.a11yAnswerLocked(widget.counterpartyName), direction);
    setState(() {
      _sending = false;
      _failure = null;
      _phase = MirrorPhase.waiting;
    });
    await _beats.to(GameBeat.waiting);
    _awaitReveal();
  }

  /// Sends the SAME choice again, through the same single call site.
  ///
  /// There is no second `onAnswer` here on purpose (rule 79): retry re-enters
  /// the one commit path, so an accessible retry and a tapped retry cannot
  /// diverge, and a retry can never send a different option than the one on
  /// the glass. `app.submit_answer` is idempotent for the same key, so a retry
  /// after an uncertain send creates no second answer and no duplicate
  /// evidence (rule 77).
  void _retry() {
    setState(() => _failure = null);
    unawaited(_commit());
  }

  /// The client never decides a reveal has happened, and never simulates the
  /// other participant locally. It asks; the server releases the other key
  /// only once both answers are committed.
  Future<void> _awaitReveal() async {
    while (mounted && _phase == MirrorPhase.waiting) {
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
      _phase = MirrorPhase.revealing;
    });
    // Medium as their side lights (M4 §3.3). The SAME haptic whatever the
    // outcome: a guess that differs is not a lesser event.
    unawaited(HapticFeedback.mediumImpact());
    await _beats.to(GameBeat.revealing);
    if (!mounted) return;

    setState(() => _phase = MirrorPhase.resolved);
    announceBeat(_reading(l10n).heard, direction);
    await _beats.to((_same ?? false) ? GameBeat.matched : GameBeat.mismatched);
  }

  Future<void> _next() async {
    if (_phase != MirrorPhase.resolved) return;
    setState(() => _phase = MirrorPhase.transitioning);
    await _beats.to(GameBeat.transition);
    if (!mounted) return;
    widget.onNextRound();
  }

  // ---------------------------------------------------------------- reading

  /// Whether the guess and the truthful answer are the same option.
  ///
  /// Asked of the model, which is role-aware, and never worked out here from
  /// the keys. Null — no outcome at all — when there is no reveal yet, or when
  /// the reveal's role is not the role this round was dealt with: a stage that
  /// cannot tell whose key is the truth does not announce a result.
  bool? get _same {
    final r = _reveal;
    if (r == null || r.role != _role) return null;
    return r.agreedIn(GameType.guessMe);
  }

  /// Presentation only: the label this participant was shown for a key.
  String? _labelFor(String? key) {
    for (final option in widget.prompt.options) {
      if (option.key == key) return option.label;
    }
    return null;
  }

  /// What the reveal shows, or null while there is nothing the server has
  /// released. This is the only place the other participant's option becomes
  /// something on screen.
  _Revealed? _revealed(L10n l10n) {
    final r = _reveal;
    final same = _same;
    if (r == null || !r.revealed || same == null) return null;
    final own = _labelFor(r.ownOptionKey);
    final theirs = _labelFor(r.otherOptionKey);
    if (own == null || theirs == null) return null;
    final guessing = _role == RoundRole.predictor;
    return _Revealed(
      same: same,
      own: own,
      theirs: theirs,
      ownCaption: guessing ? l10n.guessMeYourGuess : l10n.guessMeYourAnswer,
      theirCaption: guessing
          ? l10n.guessMeTheirAnswer(widget.counterpartyName)
          : l10n.guessMeTheirGuess(widget.counterpartyName),
    );
  }

  /// The stated state of the mirror: what is seen, and what is heard.
  ///
  /// Rule 37 — copy inherits the job motion was doing. Under reduced motion
  /// nothing travels, so this line is where the role, the placement and the
  /// outcome are actually said. What is HEARD is the fuller sentence where the
  /// picture was carrying something the seen line leaves to position.
  ({String seen, String heard}) _reading(L10n l10n) {
    final name = widget.counterpartyName;
    final role = _role;
    if (role == null) {
      // Fail closed. No role, no game — and no pretending otherwise.
      return (
        seen: l10n.errorUnavailableBody,
        heard: l10n.errorUnavailableBody,
      );
    }
    final guessing = role == RoundRole.predictor;
    switch (_phase) {
      case MirrorPhase.entering:
      case MirrorPhase.choosing:
        return guessing
            ? (
                seen: l10n.guessMeCarryAcross(name),
                heard: l10n.guessMeA11yRolePredictor(name),
              )
            : (
                seen: l10n.guessMeSetOnGlass,
                heard: l10n.guessMeA11yRoleSubject(name),
              );
      case MirrorPhase.placed:
        final line = guessing
            ? l10n.guessMeGuessPlaced(name)
            : l10n.guessMeAnswerPlaced;
        return (seen: line, heard: line);
      case MirrorPhase.waiting:
      case MirrorPhase.revealing:
        // Says only what this participant's own choice is doing, and says the
        // same thing whether or not the other one has answered.
        final line = guessing
            ? l10n.guessMeGuessWaiting(name)
            : l10n.guessMeAnswerWaiting(name);
        return (seen: line, heard: line);
      case MirrorPhase.resolved:
      case MirrorPhase.transitioning:
        final shown = _revealed(l10n);
        if (shown == null) {
          return (
            seen: l10n.errorUnavailableBody,
            heard: l10n.errorUnavailableBody,
          );
        }
        if (shown.same) {
          return guessing
              ? (
                  seen: l10n.guessMeSameAsPredictor(name),
                  heard: l10n.guessMeA11ySamePredictor(shown.own, name),
                )
              : (
                  seen: l10n.guessMeSameAsSubject(name),
                  heard: l10n.guessMeA11ySameSubject(shown.own, name),
                );
        }
        // Two answers, stated in the order they happened. Neither sentence
        // grades either participant (rule 24).
        return guessing
            ? (
                seen: l10n.guessMeDifferentAsPredictor(name),
                heard: l10n.guessMeA11yDifferentPredictor(
                  shown.own,
                  name,
                  shown.theirs,
                ),
              )
            : (
                seen: l10n.guessMeDifferentAsSubject(name),
                heard: l10n.guessMeA11yDifferentSubject(
                  shown.own,
                  name,
                  shown.theirs,
                ),
              );
    }
  }

  /// Every line this round's reading can show, so its height is reserved once
  /// and the axis does not move when the words change.
  List<String> _readings(L10n l10n) {
    final name = widget.counterpartyName;
    return switch (_role) {
      RoundRole.predictor => [
        l10n.guessMeCarryAcross(name),
        l10n.guessMeGuessPlaced(name),
        l10n.guessMeGuessWaiting(name),
        l10n.guessMeSameAsPredictor(name),
        l10n.guessMeDifferentAsPredictor(name),
      ],
      RoundRole.subject => [
        l10n.guessMeSetOnGlass,
        l10n.guessMeAnswerPlaced,
        l10n.guessMeAnswerWaiting(name),
        l10n.guessMeSameAsSubject(name),
        l10n.guessMeDifferentAsSubject(name),
      ],
      null => [l10n.errorUnavailableBody],
    };
  }

  // ------------------------------------------------------------------ light

  /// How far the reveal has come, 0–1. Zero without an authoritative reveal:
  /// the far side cannot light on a local guess that one might be due. Zero,
  /// too, for a reveal this stage cannot read an outcome from — there is
  /// nothing behind the glass to light.
  double get _shown {
    final r = _reveal;
    if (r == null || !r.revealed || _same == null) return 0;
    return switch (_phase) {
      MirrorPhase.revealing => _beats.progress,
      MirrorPhase.resolved => 1,
      MirrorPhase.transitioning => 1 - _beats.progress,
      _ => 0,
    };
  }

  /// How far the other participant's contribution has risen, 0–1. Under
  /// reduced motion it is simply there: the reveal keeps its meaning and loses
  /// its travel.
  double get _rise {
    if (_phase == MirrorPhase.revealing) {
      return _reduced ? 1 : Easings.settle.transform(_beats.progress);
    }
    return 1;
  }

  /// How present option [index]'s own mark and label are.
  ///
  /// At the reveal the options that were not chosen leave, and on different
  /// answers the resting choice gives way to the pair that replaces it. On the
  /// same answer the resting choice IS the result and stays.
  double _presence(int index) {
    final keeps = index == _placed && (_same ?? false);
    return switch (_phase) {
      MirrorPhase.revealing => keeps ? 1 : 1 - _shown,
      MirrorPhase.resolved => keeps ? 1 : 0,
      MirrorPhase.transitioning => keeps ? _shown : 0,
      _ => 1,
    };
  }

  /// The axis answering a carried choice that is inside its capture region.
  double get _flare {
    final index = _carried;
    final geometry = _geometry;
    if (index == null || geometry == null || !_crossed) return 0;
    final from = geometry.captureAt(index, across: _across);
    return (0.35 + (_carriedTravel - from) / 0.12).clamp(0.0, 1.0);
  }

  void _measureSoon() {
    WidgetsBinding.instance.addPostFrameCallback((_) => _measure());
  }

  void _measure() {
    if (!mounted) return;
    final world = _worldKey.currentContext?.findRenderObject();
    final area = _mirrorKey.currentContext?.findRenderObject();
    if (world is! RenderBox || area is! RenderBox) return;
    if (!world.hasSize || !area.hasSize) return;
    final origin =
        area.localToGlobal(Offset.zero) - world.localToGlobal(Offset.zero);
    final band = origin & area.size;
    if (band != _band.value) _band.value = band;

    if (_count == 0 || world.size.height <= 0) return;
    final geometry = MirrorGeometry(band, _count);
    final middle = (geometry.homeY(0) + geometry.homeY(_count - 1)) / 2;
    final pool = Alignment(0, middle / world.size.height * 2 - 1);
    if (pool != _pool) setState(() => _pool = pool);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final treatment = IntensityTreatment.of(widget.level);
    final reading = _reading(l10n);
    final clock = Listenable.merge([_beats.repaint, _settle, _band]);

    return GameStage(
      revealed: _reveal != null,
      slot: BackdropSlot.guessMe,
      treatment: treatment,
      beats: _beats,
      promptText: widget.prompt.promptText,
      roundLabel: widget.roundLabel,
      levelLabel: widget.levelLabel,
      onLeave: widget.onLeave,
      onSafety: widget.onSafety,
      // The pool falls on this participant's options. Where it spills past
      // the axis it lights nothing: their side is opaque. The lower pool is
      // its reflection and is the painter's, because their side is not lit by
      // the stage.
      lightFrom: _pool,
      backdrop: ListenableBuilder(
        listenable: clock,
        builder: (context, _) => CustomPaint(
          key: _worldKey,
          painter: MirrorPainter(
            state: MirrorState(
              hue: treatment.hue.hue,
              pool: treatment.poolRadius,
              breath: _beats.light.intensity.clamp(0.0, 1.0),
              band: _band.value,
              travel: [for (var i = 0; i < _count; i++) _travel(i)],
              presence: [for (var i = 0; i < _count; i++) _presence(i)],
              across: _across,
              flare: _flare,
              backlight: _shown,
              // The room is the supplied image where there is one, and the
              // painter's where there is not.
              scenery: !GameBackdropScope.of(context),
            ),
          ),
        ),
      ),
      failure: _failure,
      footer: _Footer(
        phase: _phase,
        idle: _sending || _role == null,
        onCommit: _commit,
        onTakeBack: _takeBack,
        onNext: _next,
      ),
      child: _Surface(
        mirrorKey: _mirrorKey,
        onLayout: _measureSoon,
        clock: clock,
        options: widget.prompt.options,
        across: _across,
        open: _open,
        placed: _placed,
        settled: _phase == MirrorPhase.resolved,
        offersChoices: _phase.index < MirrorPhase.revealing.index,
        seen: reading.seen,
        heard: reading.heard,
        readings: _readings(l10n),
        revealed: _revealed(l10n),
        travelOf: _travel,
        presenceOf: _presence,
        shown: () => _shown,
        rise: () => _rise,
        onPlace: _place,
        onCarry: _carry,
        onRelease: _release,
      ),
    );
  }
}

/// What an authoritative reveal puts on the mirror.
@immutable
class _Revealed {
  const _Revealed({
    required this.same,
    required this.own,
    required this.theirs,
    required this.ownCaption,
    required this.theirCaption,
  });

  final bool same;
  final String own;
  final String theirs;
  final String ownCaption;
  final String theirCaption;
}

/// The interaction surface: the reading line, then the mirror area holding the
/// option slots, the labels and — after the server reveals — the result.
///
/// It paints nothing. The glass is the backdrop; this is the type, the hit
/// geometry and the semantics.
class _Surface extends StatelessWidget {
  const _Surface({
    required this.mirrorKey,
    required this.onLayout,
    required this.clock,
    required this.options,
    required this.across,
    required this.open,
    required this.placed,
    required this.settled,
    required this.offersChoices,
    required this.seen,
    required this.heard,
    required this.readings,
    required this.revealed,
    required this.travelOf,
    required this.presenceOf,
    required this.shown,
    required this.rise,
    required this.onPlace,
    required this.onCarry,
    required this.onRelease,
  });

  final Key mirrorKey;
  final VoidCallback onLayout;
  final Listenable clock;
  final List<PromptOption> options;
  final bool across;
  final bool open;
  final int? placed;
  final bool settled;
  final bool offersChoices;
  final String seen;
  final String heard;
  final List<String> readings;
  final _Revealed? revealed;
  final double Function(int index) travelOf;
  final double Function(int index) presenceOf;
  final double Function() shown;
  final double Function() rise;
  final void Function(int index) onPlace;
  final void Function(int index, double delta) onCarry;
  final void Function(int index) onRelease;

  static const _hidden = Color(0x00000000);

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            Space.s6,
            Space.s2,
            Space.s6,
            Space.s3,
          ),
          child: _Reading(
            seen: seen,
            heard: heard,
            readings: readings,
            settled: settled,
          ),
        ),
        Expanded(
          child: KeyedSubtree(
            key: mirrorKey,
            child: options.isEmpty
                ? const SizedBox.expand()
                : LayoutBuilder(
                    builder: (context, constraints) {
                      onLayout();
                      return _mirror(context, constraints.biggest);
                    },
                  ),
          ),
        ),
      ],
    );
  }

  Widget _mirror(BuildContext context, Size size) {
    final l10n = L10n.of(context);
    final geometry = MirrorGeometry(Offset.zero & size, options.length);
    final scaler = MediaQuery.textScalerOf(context);
    final direction = Directionality.of(context);
    const brightness = GameStage.stageBrightness;

    final labelWidth = math.max(0.0, size.width - Space.s6 * 2);
    final style = _fitted(
      [for (final option in options) option.label],
      [TypeScale.title, TypeScale.bodyL, TypeScale.body, TypeScale.label],
      Size(labelWidth, geometry.slot),
      scaler,
      direction,
    );
    final lines = _linesIn(geometry.slot, style, scaler);

    final shownNow = revealed;
    final columnWidth = math.max(0.0, (size.width - Space.s4 * 3) / 2);
    final pairStyle = shownNow == null || shownNow.same
        ? style
        : _fitted(
            [shownNow.own, shownNow.theirs],
            [TypeScale.bodyL, TypeScale.body, TypeScale.label],
            Size(columnWidth, geometry.slot),
            scaler,
            direction,
          );

    return ListenableBuilder(
      listenable: clock,
      builder: (context, _) {
        final appeared = shown().clamp(0.0, 1.0);
        final risen = rise().clamp(0.0, 1.0);
        // Their contribution starts on the far side and rises. For a truthful
        // answer's owner that start is below the axis, so the guess visibly
        // crosses toward them.
        final climb = (1 - risen) * geometry.slot * (across ? 0.9 : 1.2);

        return Stack(
          clipBehavior: Clip.none,
          children: [
            // The option slots: gesture and semantics. Fixed where each option
            // waits, so a target never moves out from under a finger or a
            // screen-reader focus.
            if (offersChoices)
              for (var i = 0; i < options.length; i++)
                Positioned(
                  left: 0,
                  right: 0,
                  top: geometry.homeY(i) - geometry.slot / 2,
                  height: geometry.slot,
                  child: _Slot(
                    label: placed == i
                        ? l10n.a11yOptionChosen(
                            i + 1,
                            options.length,
                            options[i].label,
                          )
                        : l10n.a11yOptionOf(
                            i + 1,
                            options.length,
                            options[i].label,
                          ),
                    enabled: open && placed != i,
                    chosen: placed == i,
                    onPlace: () => onPlace(i),
                    onCarry: (delta) => onCarry(i, delta),
                    onRelease: () => onRelease(i),
                  ),
                ),

            // The labels. Lit type that sits on the mirror (M4 §3.3) — no
            // container, no outline, nothing between the word and the glass.
            for (var i = 0; i < options.length; i++)
              if (presenceOf(i) > 0)
                Positioned(
                  left: Space.s6,
                  right: Space.s6,
                  top:
                      geometry.y(i, travelOf(i), across: across) -
                      geometry.slot / 2,
                  height: geometry.slot,
                  child: IgnorePointer(
                    child: ExcludeSemantics(
                      child: Opacity(
                        opacity: presenceOf(i).clamp(0.0, 1.0),
                        child: Transform.scale(
                          scale:
                              1 -
                              (1 - MirrorGeometry.restScale) *
                                  travelOf(i).clamp(0.0, 1.0),
                          child: Center(
                            child: Text(
                              options[i].label,
                              textAlign: TextAlign.center,
                              maxLines: lines,
                              overflow: TextOverflow.ellipsis,
                              style: style.copyWith(
                                // Invisible under the silhouette flag, like
                                // every other text layer on the stage.
                                color: ReviewFlags.silhouette
                                    ? _hidden
                                    : placed != null && placed != i
                                    ? Inks.mid.of(brightness)
                                    : Inks.hi.of(brightness),
                                decoration: TextDecoration.none,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),

            // THE SAME ANSWER. Their contribution rises along the centre axis
            // until it coincides with the choice already resting there, and
            // then there is one answer on the mirror.
            if (shownNow != null && shownNow.same && appeared < 1)
              Positioned(
                left: Space.s6,
                right: Space.s6,
                top: geometry.restY(across: across) - geometry.slot / 2,
                height: geometry.slot,
                child: IgnorePointer(
                  child: ExcludeSemantics(
                    child: Opacity(
                      opacity: (3.6 * appeared * (1 - appeared)).clamp(
                        0.0,
                        1.0,
                      ),
                      child: Transform.translate(
                        offset: Offset(0, climb),
                        child: Transform.scale(
                          scale: MirrorGeometry.restScale,
                          child: Center(
                            child: Text(
                              shownNow.theirs,
                              key: const Key('guess-me-theirs'),
                              textAlign: TextAlign.center,
                              maxLines: lines,
                              overflow: TextOverflow.ellipsis,
                              style: style.copyWith(
                                color: ReviewFlags.silhouette
                                    ? _hidden
                                    : Inks.hi.of(brightness),
                                decoration: TextDecoration.none,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),

            // DIFFERENT ANSWERS. Two columns on ONE baseline: this
            // participant's on the leading side, theirs risen BESIDE it. Equal
            // type, equal ink, a caption each saying whose it is. Never one
            // beneath the other (M7 · G3 decision 5).
            //
            // Positioned from the axis and left unbounded on the far edge, so
            // large text grows away from the axis instead of overflowing it.
            if (shownNow != null && !shownNow.same)
              Positioned(
                left: Space.s4,
                right: Space.s4,
                top: across ? geometry.lineY + Space.s3 : null,
                bottom: across ? null : size.height - geometry.lineY + Space.s3,
                child: IgnorePointer(
                  child: ExcludeSemantics(
                    child: _Beside(
                      revealed: shownNow,
                      appeared: appeared,
                      climb: climb,
                      style: pairStyle,
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  /// The largest style on the ladder at which every label fits its room.
  ///
  /// A token step-down, measured — never a scale-to-fit, which would produce a
  /// type size no token names. Every label takes the same step, so one long
  /// option does not make its neighbour look more important.
  static TextStyle _fitted(
    List<String> labels,
    List<TextStyle> ladder,
    Size room,
    TextScaler scaler,
    TextDirection direction,
  ) {
    for (final style in ladder) {
      var fits = true;
      for (final label in labels) {
        final painter = TextPainter(
          text: TextSpan(text: label, style: style),
          textAlign: TextAlign.center,
          textDirection: direction,
          textScaler: scaler,
        )..layout(maxWidth: room.width);
        fits = fits && painter.height <= room.height;
        painter.dispose();
      }
      if (fits) return style;
    }
    return ladder.last;
  }

  static int _linesIn(double height, TextStyle style, TextScaler scaler) {
    final line = scaler.scale(style.fontSize ?? 1) * (style.height ?? 1.2);
    return math.max(1, (height / line).floor());
  }
}

/// The reading line.
///
/// Its height is the tallest of every line the round can show, reserved from
/// the start: the mirror's axis is positioned beneath it and must not move when
/// the words change.
class _Reading extends StatelessWidget {
  const _Reading({
    required this.seen,
    required this.heard,
    required this.readings,
    required this.settled,
  });

  final String seen;
  final String heard;
  final List<String> readings;
  final bool settled;

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    final direction = Directionality.of(context);
    final style = TypeScale.body.copyWith(decoration: TextDecoration.none);

    return LayoutBuilder(
      builder: (context, constraints) {
        var height = 0.0;
        for (final line in readings) {
          final painter = TextPainter(
            text: TextSpan(text: line, style: style),
            textAlign: TextAlign.center,
            textDirection: direction,
            textScaler: scaler,
          )..layout(maxWidth: constraints.maxWidth);
          height = math.max(height, painter.height);
          painter.dispose();
        }

        return SizedBox(
          height: height,
          width: constraints.maxWidth,
          child: Center(
            child: Semantics(
              // Its own node, announced when the outcome lands. What is heard
              // names the role and the options; what is seen can leave those to
              // position.
              container: true,
              liveRegion: settled,
              label: heard,
              excludeSemantics: true,
              // A plain Text with stage tokens: the Theatre stage is its own
              // surface and declares no `SurfaceScope`.
              child: Text(
                seen,
                textAlign: TextAlign.center,
                style: style.copyWith(
                  color: ReviewFlags.silhouette
                      ? const Color(0x00000000)
                      : settled
                      ? Inks.hi.of(GameStage.stageBrightness)
                      : Inks.mid.of(GameStage.stageBrightness),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// One option's slot on the lit side, as a target.
///
/// A downward carry that follows the finger, and a tap that does the same
/// thing. Both are the same local placement; neither commits.
class _Slot extends StatelessWidget {
  const _Slot({
    required this.label,
    required this.enabled,
    required this.chosen,
    required this.onPlace,
    required this.onCarry,
    required this.onRelease,
  });

  final String label;
  final bool enabled;
  final bool chosen;
  final VoidCallback onPlace;
  final ValueChanged<double> onCarry;
  final VoidCallback onRelease;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      // The accessible equivalent of the cross-mirror carry: a button per
      // option. Same placement, same path, no separate answer semantics.
      container: true,
      button: enabled,
      selected: chosen,
      label: label,
      onTap: enabled ? onPlace : null,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        // The label follows the finger from where it went down, not from
        // where the gesture was recognised.
        dragStartBehavior: DragStartBehavior.down,
        onTap: enabled ? onPlace : null,
        onVerticalDragUpdate: enabled ? (d) => onCarry(d.delta.dy) : null,
        onVerticalDragEnd: enabled ? (_) => onRelease() : null,
        onVerticalDragCancel: enabled ? onRelease : null,
        child: const SizedBox.expand(),
      ),
    );
  }
}

/// Two answers, beside one another.
///
/// Captions in one row and answers in the next, rather than two columns each
/// holding a caption and an answer — so that a caption wrapping to a second
/// line on one side cannot push that side's answer below the other's. The
/// shared baseline is structural, and `test/guess_me_stage_test.dart` measures
/// it.
class _Beside extends StatelessWidget {
  const _Beside({
    required this.revealed,
    required this.appeared,
    required this.climb,
    required this.style,
  });

  final _Revealed revealed;
  final double appeared;
  final double climb;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    const brightness = GameStage.stageBrightness;
    final caption = TypeScale.caption.copyWith(
      color: ReviewFlags.silhouette
          ? const Color(0x00000000)
          : Inks.mid.of(brightness),
      decoration: TextDecoration.none,
    );
    // The same ink for both. Neither answer is the emphasised one.
    final answer = style.copyWith(
      color: ReviewFlags.silhouette
          ? const Color(0x00000000)
          : Inks.hi.of(brightness),
      decoration: TextDecoration.none,
    );

    Widget theirs(Widget child) =>
        Transform.translate(offset: Offset(0, climb), child: child);

    return Opacity(
      opacity: appeared,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Text(
                  revealed.ownCaption,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: caption,
                ),
              ),
              const SizedBox(width: Space.s4),
              Expanded(
                child: theirs(
                  Text(
                    revealed.theirCaption,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: caption,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: Space.s1),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  revealed.own,
                  key: const Key('guess-me-own'),
                  textAlign: TextAlign.center,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: answer,
                ),
              ),
              const SizedBox(width: Space.s4),
              Expanded(
                child: theirs(
                  Text(
                    revealed.theirs,
                    key: const Key('guess-me-theirs'),
                    textAlign: TextAlign.center,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: answer,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// The footer controls.
///
/// Its own verbs. The choice is already resting on the mirror, so committing
/// is deciding to leave it there and undoing is taking it back — not locking,
/// passing or setting down, which belong to other games (rule 79).
class _Footer extends StatelessWidget {
  const _Footer({
    required this.phase,
    required this.idle,
    required this.onCommit,
    required this.onTakeBack,
    required this.onNext,
  });

  final MirrorPhase phase;

  /// Nothing may be pressed: a commit is in flight, or the round has no role.
  final bool idle;
  final VoidCallback onCommit;
  final VoidCallback onTakeBack;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);

    if (phase == MirrorPhase.resolved) {
      return _Control(label: l10n.gameNextQuestion, onTap: onNext, lead: true);
    }
    if (phase != MirrorPhase.placed || idle) {
      // Nothing to commit and nothing to undo. Deliberately empty rather than
      // disabled: a dimmed button a user cannot use is a question they have to
      // answer every time they look at it.
      return const SizedBox(height: Layout.touchTarget);
    }
    return Row(
      children: [
        Expanded(
          child: _Control(label: l10n.guessMeTakeItBack, onTap: onTakeBack),
        ),
        const SizedBox(width: Space.s3),
        Expanded(
          child: _Control(
            label: l10n.guessMeLeaveItThere,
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
      container: true,
      button: true,
      label: label,
      onTap: onTap,
      excludeSemantics: true,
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
