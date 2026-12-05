/// Red / Green Flag — *the throw*.
///
/// M4 §3.2 and `M7/M7-G2-Red-Green-Flag-Decisions.md`. A single spotlit
/// scenario in the upper two-thirds; two flags resting at the base; you take
/// one, throw it **up** onto the scenario, and it plants.
///
/// **The four axes, and what makes them this renderer's and no other's:**
///
/// * **Composition** — one lit scenario with objects grounded beneath it.
///   Not a diptych, not a mirror, not a beam, not a deck. The screen has a
///   floor and the flags stand on it.
/// * **Gesture** — a throw **upward**, against gravity, with momentum carrying
///   it past the release point. Cards pass to the centre, Would You Rather
///   picks a half, the beam is pushed along an axis, Guess Me crosses downward
///   through a mirror. Nothing else here goes up, and nothing else keeps
///   moving after the finger stops.
/// * **Material** — fabric. Weight, fold, tension, inertia and settle, driven
///   by the gesture rather than played beside it.
/// * **Reveal** — both flags plant into the scenario **from opposite sides**,
///   and the cloth settles.
///
/// **The question is about the scenario, never about the person you are playing
/// with** (decision 2). That boundary is the product, not a tone preference.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../../config/environment.dart';
import '../../../design/tokens/colours.dart';
import '../../../design/tokens/motion.dart';
import '../../../design/tokens/space.dart';
import '../../../design/tokens/typography.dart';
import '../../../domain/game.dart';
import '../../../l10n/app_localizations.dart';
import '../answer_commit.dart';
import '../stage/game_backdrop.dart';
import '../stage/game_stage.dart';
import 'cloth.dart';

/// The two option keys this game stores, and the only two it accepts.
///
/// **Locale-independent and absolute** (decision 1): unlike Who Is More
/// Likely's `self`/`counterparty`, these mean the same thing to both
/// participants, so agreement is ordinary key equality and nothing here
/// inverts or consults a role. The flags are stable game objects; the
/// catalogue supplies the scenario and no option text at all, which is what
/// `option_budget = null` already says.
const kRedFlagKey = 'red_flag';
const kGreenFlagKey = 'green_flag';

enum ThrowPhase {
  entering,

  /// Both flags at the base. Nothing thrown.
  choosing,

  /// Your flag is planted in the scenario. **Not committed** — it can still be
  /// taken down.
  planted,

  /// Committed and accepted by the server.
  waiting,

  revealing,
  resolved,
  transitioning,
}

class RedGreenFlagStage extends StatefulWidget {
  const RedGreenFlagStage({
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

  /// Sends the chosen option KEY — never a colour, never a name, never a score.
  final Future<AnswerCommit> Function(String optionKey) onAnswer;
  final Future<Reveal?> Function() reveal;
  final VoidCallback onNextRound;
  final VoidCallback onLeave;
  final VoidCallback onSafety;

  @override
  State<RedGreenFlagStage> createState() => _RedGreenFlagStageState();
}

class _RedGreenFlagStageState extends State<RedGreenFlagStage>
    with TickerProviderStateMixin {
  late StageBeatController _beats;

  /// The cloth clock. Always running: a flag at rest still breathes, and a
  /// flag that only moves when touched is a picture of a flag.
  late AnimationController _wind;

  /// The flight: 0 at the base, 1 planted. Driven by the throw.
  late AnimationController _flight;

  /// **THE TENSION FRONT.** Runs once, hoist to fly, each time the pole is
  /// accelerated — picked up, thrown, planted. Separate from [_flight] on
  /// purpose: the flag's position and the force travelling through its cloth
  /// are two different things, and tying them together is what makes a sheet
  /// look like a panel that moves as one.
  late AnimationController _tension;

  /// How hard the last acceleration was, 0–1.
  double _force = 0;

  ThrowPhase _phase = ThrowPhase.entering;
  StageFailure? _failure;

  /// Which flag is up. Null until one is thrown; local until the server has it.
  FlagKind? _planted;

  /// Which flag the finger is carrying, and how far up it has come.
  FlagKind? _carried;
  double _carriedPx = 0;
  double _speed = 0;
  bool _sending = false;

  Reveal? _reveal;

  /// The measured stage band the scenario and the base live in.
  final ValueNotifier<Rect?> _band = ValueNotifier<Rect?>(null);
  final GlobalKey _fieldKey = GlobalKey();
  final GlobalKey _worldKey = GlobalKey();

  /// The row the flags stand on, measured. **FOUND ON A DEVICE:** derived from
  /// the band's bottom, the flags were drawn straight through their own labels
  /// and across the presence cue. Where the floor is is a fact about this
  /// screen, so it is measured like everything else here.
  final GlobalKey _baseKey = GlobalKey();
  final ValueNotifier<double?> _ground = ValueNotifier<double?>(null);

  bool get _reduced => MediaQuery.maybeDisableAnimationsOf(context) ?? false;

  bool get _open =>
      !_sending &&
      (_phase == ThrowPhase.choosing || _phase == ThrowPhase.planted);

  @override
  void initState() {
    super.initState();
    _beats = StageBeatController(vsync: this, reduced: false);
    _wind = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 6),
    )..repeat();
    _flight = AnimationController(
      vsync: this,
      duration: MotionDuration.transition,
    );
    // Slower than the throw it follows: the cloth is still catching up after
    // the pole has stopped, which is the whole point of it.
    _tension = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 520),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => _enter());
  }

  @override
  void didUpdateWidget(RedGreenFlagStage old) {
    super.didUpdateWidget(old);
    if (old.prompt.roundIndex != widget.prompt.roundIndex) {
      setState(() {
        _planted = null;
        _carried = null;
        _carriedPx = 0;
        _speed = 0;
        _sending = false;
        _reveal = null;
        _failure = null;
        _phase = ThrowPhase.entering;
        _flight.value = 0;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) => _enter());
    }
  }

  @override
  void dispose() {
    _beats.dispose();
    _wind.dispose();
    _flight.dispose();
    _tension.dispose();
    _band.dispose();
    _ground.dispose();
    super.dispose();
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
    setState(() => _phase = ThrowPhase.choosing);
    // The shapes, said once. A screen-reader user is told which flag is which
    // by SILHOUETTE, because colour is never the sole accessible label.
    announceBeat(
      l10n.rgfA11yFlags(l10n.rgfRedFlag, l10n.rgfGreenFlag),
      direction,
    );
    _measureSoon();
  }

  void _measureSoon() =>
      WidgetsBinding.instance.addPostFrameCallback((_) => _measure());

  /// The field is MEASURED, never assumed. Where the base sits and how far a
  /// flag has to travel are facts about this screen, and a constant would be
  /// right on one device and wrong on the next.
  void _measure() {
    final field = _fieldKey.currentContext?.findRenderObject() as RenderBox?;
    final world = _worldKey.currentContext?.findRenderObject() as RenderBox?;
    if (field == null || world == null || !field.hasSize || !world.hasSize) {
      return;
    }
    final origin = world.globalToLocal(field.localToGlobal(Offset.zero));
    final next = origin & field.size;
    if (_band.value != next) _band.value = next;

    final base = _baseKey.currentContext?.findRenderObject() as RenderBox?;
    if (base != null && base.hasSize) {
      final top = world.globalToLocal(base.localToGlobal(Offset.zero)).dy;
      if (_ground.value != top) _ground.value = top;
    }
  }

  // ------------------------------------------------------------------ throw

  double get _reach {
    final band = _band.value;
    return band == null ? 1 : math.max(1, band.height * 0.52);
  }

  /// Sends a force into the cloth from the attachment. Everything that moves
  /// the pole calls this, and nothing else does.
  void _shock(double force) {
    _force = force.clamp(0.15, 1.0);
    _tension
      ..value = 0
      ..forward();
  }

  /// The finger is carrying [kind] upward. Negative delta is up.
  void _carry(FlagKind kind, double dy, double velocity) {
    if (!_open || _planted == kind) return;
    final px = (_carried == kind ? _carriedPx : 0.0) - dy;
    // PICKUP is an acceleration too. The first movement of a resting flag is
    // where the hoist-to-fly travel is most visible, because the cloth starts
    // from still.
    if (_carried != kind) _shock(0.5);
    setState(() {
      _carried = kind;
      _carriedPx = px.clamp(0.0, _reach * 1.25);
      _speed = (velocity.abs() / 2400).clamp(0.0, 1.0);
      _flight.value = (_carriedPx / _reach).clamp(0.0, 1.0);
    });
  }

  /// Let go. **Momentum counts**: a short, fast flick plants, because a throw
  /// is a throw. A slow drag that never got there falls back to the base.
  void _release(FlagKind kind, double velocity) {
    if (_carried != kind) return;
    final travel = _carriedPx / _reach;
    final thrown = travel >= 0.58 || (travel >= 0.3 && velocity < -900);
    if (thrown) {
      _plant(kind);
      return;
    }
    _shock(0.6);
    setState(() {
      _carried = null;
      _carriedPx = 0;
      _speed = 0;
    });
    _flight.animateTo(_planted == null ? 0 : 1, curve: Easings.exit);
  }

  /// Plant [kind] in the scenario. **Nothing is sent**: selection alone never
  /// commits, and taking it down stays available until it does (rule 79).
  ///
  /// The throw gesture and the two accessible controls both arrive here, so
  /// there is one place a flag can go up and one place it can be sent.
  void _plant(FlagKind kind) {
    if (!_open) return;
    final direction = Directionality.of(context);
    final l10n = L10n.of(context);
    // Feedback on the plant landing (M4 §3.2). Never awaited: a haptic must
    // not gate a state change.
    unawaited(HapticFeedback.mediumImpact());
    // The plant stops the pole dead, and all of that goes into the cloth.
    _shock(1);
    setState(() {
      _planted = kind;
      _carried = null;
      _carriedPx = 0;
      _speed = 0;
      _phase = ThrowPhase.planted;
    });
    if (_reduced) {
      // The state arrives; the flight does not (rule 37).
      _flight.value = 1;
    } else {
      _flight.animateTo(1, curve: Easings.settle);
    }
    announceBeat(l10n.rgfA11yPlanted(_label(l10n, kind)), direction);
  }

  void _takeDown() {
    if (_phase != ThrowPhase.planted || _sending) return;
    setState(() {
      _planted = null;
      _phase = ThrowPhase.choosing;
    });
    _flight.animateTo(0, curve: Easings.exit);
  }

  /// **The one `onAnswer` call site in this renderer** (rule 79). The throw and
  /// the accessible controls reach it the same way, so the accessible route can
  /// never become a shortcut around domain state.
  Future<void> _commit() async {
    final kind = _planted;
    if (kind == null || !_open || _phase != ThrowPhase.planted) return;
    final direction = Directionality.of(context);
    final l10n = L10n.of(context);

    setState(() => _sending = true);
    await _beats.to(GameBeat.locked);

    final commit = await widget.onAnswer(
      kind == FlagKind.red ? kRedFlagKey : kGreenFlagKey,
    );
    if (!mounted) return;
    if (!commit.isCommitted) {
      // The flag stays planted — it is still the player's choice — and the
      // stage says the send did not go through rather than letting the commit
      // appear to undo itself (CR-037).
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
      _phase = ThrowPhase.waiting;
    });
    await _beats.to(GameBeat.waiting);
    _awaitReveal();
  }

  /// Sends the SAME flag again, through the same single call site. Idempotent
  /// server-side for the same key, so a retry creates no second answer.
  void _retry() {
    setState(() => _failure = null);
    unawaited(_commit());
  }

  /// The client never decides a reveal has happened and never simulates the
  /// other flag locally. It asks; the server releases the other key only once
  /// both answers are committed.
  Future<void> _awaitReveal() async {
    while (mounted && _phase == ThrowPhase.waiting) {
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
      _phase = ThrowPhase.revealing;
    });
    final shown = _shown();
    if (shown != null) {
      announceBeat(
        shown.same
            ? l10n.rgfA11ySame(_inline(l10n, shown.own))
            : l10n.rgfA11yDifferent(
                _inline(l10n, shown.own),
                widget.counterpartyName,
                _inline(l10n, shown.other),
              ),
        direction,
      );
    }
    await _beats.to(GameBeat.revealing);
    if (!mounted) return;
    setState(() => _phase = ThrowPhase.resolved);
  }

  Future<void> _next() async {
    if (_phase != ThrowPhase.resolved) return;
    setState(() => _phase = ThrowPhase.transitioning);
    await _beats.to(GameBeat.transition);
    if (!mounted) return;
    widget.onNextRound();
  }

  // ----------------------------------------------------------------- reading

  FlagKind? _kindOf(String? key) => switch (key) {
    kRedFlagKey => FlagKind.red,
    kGreenFlagKey => FlagKind.green,
    _ => null,
  };

  String _label(L10n l10n, FlagKind kind) =>
      kind == FlagKind.red ? l10n.rgfRedFlag : l10n.rgfGreenFlag;

  /// The flag named INSIDE a sentence. A separate string rather than a
  /// lower-cased label: how a noun is capitalised mid-sentence is a property
  /// of the language, and fr-CA does not follow English's rule.
  String _inline(L10n l10n, FlagKind kind) =>
      kind == FlagKind.red ? l10n.rgfRedFlagInline : l10n.rgfGreenFlagInline;

  String _shape(L10n l10n, FlagKind kind) =>
      kind == FlagKind.red ? l10n.rgfA11yShapeRed : l10n.rgfA11yShapeGreen;

  /// The reveal, as two flags of equal weight — or null where the server's
  /// answer cannot be read as one. **Nothing is inferred locally.**
  ({FlagKind own, FlagKind other, bool same})? _shown() {
    final r = _reveal;
    if (r == null || !r.revealed) return null;
    final own = _kindOf(r.ownOptionKey);
    final other = _kindOf(r.otherOptionKey);
    if (own == null || other == null) return null;
    return (own: own, other: other, same: own == other);
  }

  String _reading(L10n l10n) {
    switch (_phase) {
      case ThrowPhase.entering:
      case ThrowPhase.choosing:
        return l10n.rgfThrowOne;
      case ThrowPhase.planted:
        return l10n.rgfPlanted(_inline(l10n, _planted ?? FlagKind.red));
      case ThrowPhase.waiting:
        return l10n.rgfWaiting(
          _inline(l10n, _planted ?? FlagKind.red),
          widget.counterpartyName,
        );
      case ThrowPhase.revealing:
      case ThrowPhase.resolved:
      case ThrowPhase.transitioning:
        final shown = _shown();
        if (shown == null) return l10n.errorUnavailableBody;
        return shown.same ? l10n.rgfSameFlag : l10n.rgfDifferentFlags;
    }
  }

  @override
  Widget build(BuildContext context) {
    final treatment = IntensityTreatment.of(widget.level);
    final l10n = L10n.of(context);
    _measureSoon();

    return GameStage(
      revealed: _reveal != null,
      slot: BackdropSlot.redGreenFlag,
      treatment: treatment,
      beats: _beats,
      promptText: widget.prompt.promptText,
      roundLabel: widget.roundLabel,
      levelLabel: widget.levelLabel,
      onLeave: widget.onLeave,
      onSafety: widget.onSafety,
      // The pool is centred on the SCENARIO, high on the stage (M4 §3.2), and
      // the flags stand below it in the spill.
      lightFrom: const Alignment(0, -0.36),
      failure: _failure,
      backdrop: ListenableBuilder(
        listenable: Listenable.merge([
          _wind,
          _flight,
          _tension,
          _beats.repaint,
          _ground,
        ]),
        builder: (context, _) => CustomPaint(
          key: _worldKey,
          painter: _FieldPainter(
            band: _band.value,
            ground: _ground.value,
            light: _beats.light.intensity.clamp(0.0, 1.0),
            hue: treatment.hue.hue,
            phase: _wind.value * math.pi * 2,
            flight: _flight.value,
            front: _tension.value * 1.2,
            frontForce: _force * (1 - _tension.value * 0.55),
            carried: _carried,
            planted: _planted,
            speed: _speed,
            reveal: _shown(),
            revealing:
                _phase == ThrowPhase.revealing ||
                _phase == ThrowPhase.resolved ||
                _phase == ThrowPhase.transitioning,
            presence: _phase != ThrowPhase.entering,
          ),
        ),
      ),
      footer: _Footer(
        phase: _phase,
        idle: _sending,
        onCommit: _commit,
        onTakeDown: _takeDown,
        onNext: _next,
      ),
      child: _Field(
        fieldKey: _fieldKey,
        baseKey: _baseKey,
        reading: _reading(l10n),
        phase: _phase,
        planted: _planted,
        reveal: _shown(),
        counterpartyName: widget.counterpartyName,
        enabled: _open,
        label: (k) => _label(l10n, k),
        shape: (k) => _shape(l10n, k),
        onCarry: _carry,
        onRelease: _release,
        onChoose: _plant,
      ),
    );
  }
}

/// The interaction layer. It paints no flag — the field behind it does — and
/// exists for the hit geometry, the accessible controls and the reading line.
class _Field extends StatelessWidget {
  const _Field({
    required this.fieldKey,
    required this.baseKey,
    required this.reading,
    required this.phase,
    required this.planted,
    required this.reveal,
    required this.counterpartyName,
    required this.enabled,
    required this.label,
    required this.shape,
    required this.onCarry,
    required this.onRelease,
    required this.onChoose,
  });

  final GlobalKey fieldKey;
  final GlobalKey baseKey;
  final String reading;
  final ThrowPhase phase;
  final FlagKind? planted;
  final ({FlagKind own, FlagKind other, bool same})? reveal;
  final String counterpartyName;
  final bool enabled;
  final String Function(FlagKind) label;
  final String Function(FlagKind) shape;
  final void Function(FlagKind, double, double) onCarry;
  final void Function(FlagKind, double) onRelease;
  final void Function(FlagKind) onChoose;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final hidden = ReviewFlags.silhouette;
    const brightness = GameStage.stageBrightness;

    return Column(
      key: fieldKey,
      children: [
        // THE READING, directly under the scenario rather than down by the
        // base. FOUND ON A DEVICE: at the bottom it sat in the flight path,
        // and a thrown flag passed straight through the sentence describing
        // the throw.
        Padding(
          padding: const EdgeInsets.fromLTRB(Space.s6, 0, Space.s6, Space.s4),
          child: Text(
            reading,
            textAlign: TextAlign.center,
            style: TypeScale.body.copyWith(
              color: hidden ? const Color(0x00000000) : Inks.mid.of(brightness),
              decoration: TextDecoration.none,
            ),
          ),
        ),
        Expanded(
          child: reveal == null
              ? const SizedBox.expand()
              : _RevealLabels(
                  reveal: reveal!,
                  counterpartyName: counterpartyName,
                  label: label,
                  hidden: hidden,
                ),
        ),
        // THE AIR THE FLAGS STAND IN. Reserved, not assumed: the cloth rises
        // from the floor into this space, and without it the reading line was
        // drawn straight across both flags on a device.
        const SizedBox(height: Space.s18 * 2),
        // THE BASE. The painter stands the flags on this row's TOP edge and
        // the names sit at its bottom, on the floor, so a flag can never be
        // drawn through its own label.
        SizedBox(
          key: baseKey,
          height: Layout.touchTarget * 1.15,
          child: Row(
            children: [
              Expanded(
                child: _FlagHandle(
                  kind: FlagKind.red,
                  name: label(FlagKind.red),
                  shape: shape(FlagKind.red),
                  a11y: l10n.rgfA11yFlagChoice(
                    label(FlagKind.red),
                    shape(FlagKind.red),
                  ),
                  enabled: enabled && planted != FlagKind.red,
                  onCarry: onCarry,
                  onRelease: onRelease,
                  onChoose: onChoose,
                  hidden: hidden,
                ),
              ),
              Expanded(
                child: _FlagHandle(
                  kind: FlagKind.green,
                  name: label(FlagKind.green),
                  shape: shape(FlagKind.green),
                  a11y: l10n.rgfA11yFlagChoice(
                    label(FlagKind.green),
                    shape(FlagKind.green),
                  ),
                  enabled: enabled && planted != FlagKind.green,
                  onCarry: onCarry,
                  onRelease: onRelease,
                  onChoose: onChoose,
                  hidden: hidden,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// One flag's hit area and its accessible control.
///
/// **The accessible route is the same route.** Activating this node calls
/// `onChoose`, which is the same `_plant` the throw reaches — not a parallel
/// path that skips the domain state.
class _FlagHandle extends StatelessWidget {
  const _FlagHandle({
    required this.kind,
    required this.name,
    required this.shape,
    required this.a11y,
    required this.enabled,
    required this.onCarry,
    required this.onRelease,
    required this.onChoose,
    required this.hidden,
  });

  final FlagKind kind;
  final String name;
  final String shape;
  final String a11y;
  final bool enabled;
  final void Function(FlagKind, double, double) onCarry;
  final void Function(FlagKind, double) onRelease;
  final void Function(FlagKind) onChoose;
  final bool hidden;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      button: true,
      enabled: enabled,
      label: a11y,
      onTap: enabled ? () => onChoose(kind) : null,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: enabled ? () => onChoose(kind) : null,
        onVerticalDragUpdate: enabled
            ? (d) => onCarry(kind, d.delta.dy, d.primaryDelta ?? 0)
            : null,
        onVerticalDragEnd: enabled
            ? (d) => onRelease(kind, d.velocity.pixelsPerSecond.dy)
            : null,
        child: Align(
          alignment: Alignment.bottomCenter,
          child: Padding(
            padding: const EdgeInsets.only(bottom: Space.s2),
            child: Text(
              name,
              style: TypeScale.label.copyWith(
                color: hidden
                    ? const Color(0x00000000)
                    : Inks.mid.of(GameStage.stageBrightness),
                decoration: TextDecoration.none,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The two planted flags, named, at equal weight.
///
/// **Neither is graded.** They sit side by side in the same type at the same
/// size, and the only difference between them is whose they are.
class _RevealLabels extends StatelessWidget {
  const _RevealLabels({
    required this.reveal,
    required this.counterpartyName,
    required this.label,
    required this.hidden,
  });

  final ({FlagKind own, FlagKind other, bool same}) reveal;
  final String counterpartyName;
  final String Function(FlagKind) label;
  final bool hidden;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    const brightness = GameStage.stageBrightness;
    final caption = TypeScale.caption.copyWith(
      color: hidden ? const Color(0x00000000) : Inks.lo.of(brightness),
      decoration: TextDecoration.none,
    );
    final body = TypeScale.body.copyWith(
      color: hidden ? const Color(0x00000000) : Inks.hi.of(brightness),
      decoration: TextDecoration.none,
    );

    Widget one(String title, FlagKind kind) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(title, style: caption),
        const SizedBox(height: Space.s1),
        Text(label(kind), style: body),
      ],
    );

    return Align(
      alignment: const Alignment(0, 0.72),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: Space.s6),
        // SCALE DOWN, NEVER OVERFLOW (2026-11-26): on a short screen with the reaction row present, this pair of
        // labels had ~5 px less than it needed at 360x760 (test/reaction_layout_test.dart). It now shrinks a little
        // in that case instead of overflowing; at every size where it fits, it renders exactly as before.
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              one(l10n.rgfYourFlag, reveal.own),
              const SizedBox(width: Space.s10),
              one(l10n.rgfTheirFlag(counterpartyName), reveal.other),
            ],
          ),
        ),
      ),
    );
  }
}

class _Footer extends StatelessWidget {
  const _Footer({
    required this.phase,
    required this.idle,
    required this.onCommit,
    required this.onTakeDown,
    required this.onNext,
  });

  final ThrowPhase phase;
  final bool idle;
  final VoidCallback onCommit;
  final VoidCallback onTakeDown;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);

    if (phase == ThrowPhase.resolved) {
      return _Control(label: l10n.rgfNextScenario, onTap: onNext, lead: true);
    }
    if (phase != ThrowPhase.planted || idle) {
      // Nothing to commit and nothing to undo. Empty rather than disabled: a
      // dimmed control is a question the player has to answer every time they
      // look at it.
      return const SizedBox(height: Layout.touchTarget);
    }
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: _Control(label: l10n.rgfTakeItDown, onTap: onTakeDown),
        ),
        Expanded(
          child: _Control(label: l10n.rgfPlantIt, onTap: onCommit, lead: true),
        ),
      ],
    );
  }
}

class _Control extends StatelessWidget {
  const _Control({required this.label, required this.onTap, this.lead = false});

  final String label;
  final VoidCallback onTap;

  /// The one element per screen permitted to carry the accent (rule 22). The
  /// flags' material colours are not accents and do not compete for it.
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
            child: Text(
              label,
              style: TypeScale.label.copyWith(
                color: ReviewFlags.silhouette
                    ? const Color(0x00000000)
                    : lead
                    ? Accents.emberText
                    : Inks.mid.of(GameStage.stageBrightness),
                decoration: TextDecoration.none,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The world: ground, the scenario's light, the presence cue, and the flags.
class _FieldPainter extends CustomPainter {
  const _FieldPainter({
    required this.band,
    required this.ground,
    required this.front,
    required this.frontForce,
    required this.light,
    required this.hue,
    required this.phase,
    required this.flight,
    required this.carried,
    required this.planted,
    required this.speed,
    required this.reveal,
    required this.revealing,
    required this.presence,
  });

  final Rect? band;

  /// The floor, measured from the base row rather than derived from the band.
  /// Null before the first layout.
  final double? ground;

  /// The tension front's position along the cloth, and how hard it hit.
  final double front;
  final double frontForce;
  final double light;
  final Color hue;
  final double phase;
  final double flight;
  final FlagKind? carried;
  final FlagKind? planted;
  final double speed;
  final ({FlagKind own, FlagKind other, bool same})? reveal;
  final bool revealing;
  final bool presence;

  @override
  void paint(Canvas canvas, Size size) {
    final silhouette = ReviewFlags.silhouette;
    final field =
        band ??
        Rect.fromLTWH(0, size.height * 0.34, size.width, size.height * 0.5);
    final floor = ground ?? field.bottom - size.height * 0.015;

    _floor(canvas, size, floor, silhouette);
    if (presence) _presence(canvas, size, floor, silhouette);

    // THEIR FLAG, and only once the server has released it. It plants from the
    // opposite side (M4 §3.2). Before the reveal there is nothing here at all —
    // not a dimmed flag, not a placeholder, not a pole.
    final shown = reveal;
    if (revealing && shown != null) {
      _flag(
        canvas,
        size,
        kind: shown.other,
        x: size.width * 0.54,
        lift: 1,
        silhouette: silhouette,
        ground: floor,
      );
    }

    // YOURS. Carried, planted, or resting at the base.
    final mine = planted ?? carried;
    if (mine != null) {
      _flag(
        canvas,
        size,
        kind: mine,
        x: size.width * (revealing && shown != null ? 0.14 : 0.30),
        lift: flight,
        silhouette: silhouette,
        ground: floor,
      );
    }

    // The two at rest, behind everything, whichever is not in play.
    for (final kind in FlagKind.values) {
      if (kind == mine) continue;
      if (revealing && shown != null && kind == shown.other) continue;
      _flag(
        canvas,
        size,
        kind: kind,
        x: kind == FlagKind.red ? size.width * 0.10 : size.width * 0.46,
        lift: 0,
        silhouette: silhouette,
        ground: floor,
      );
    }
  }

  /// The floor. This renderer is the only one with one, and it is what makes
  /// the throw read as upward rather than merely across.
  void _floor(Canvas canvas, Size size, double y, bool silhouette) {
    final rect = Rect.fromLTRB(0, y, size.width, size.height);
    canvas.drawRect(
      rect,
      Paint()
        ..shader = _linear(
          rect.topCenter,
          rect.bottomCenter,
          silhouette
              ? const [Color(0xFF242424), Color(0xFF0A0A0A)]
              : [
                  Color.lerp(const Color(0xFF17161C), hue, 0.10 * light)!,
                  const Color(0xFF07070A),
                ],
        ),
    );
    // The lit ellipse where the scenario's lamp reaches the floor.
    canvas.save();
    canvas.translate(size.width / 2, y);
    canvas.scale(1, 0.18);
    canvas.drawCircle(
      Offset.zero,
      size.width * 0.46,
      Paint()
        ..shader = _radial(Offset.zero, size.width * 0.46, [
          (silhouette ? const Color(0xFFFFFFFF) : hue).withValues(
            alpha: 0.16 * light,
          ),
          const Color(0x00000000),
        ]),
    );
    canvas.restore();
    // The floor's own edge: a hairline only where a real edge exists.
    canvas.drawLine(
      Offset(0, y),
      Offset(size.width, y),
      Paint()
        ..color = const Color(0xFFFFFFFF).withValues(alpha: 0.05 + 0.04 * light)
        ..strokeWidth = 1,
    );
  }

  /// The other participant, standing beside the scenario.
  ///
  /// **It says only that someone is there.** Its treatment never changes with
  /// their answer, their progress, or whether they have answered at all —
  /// a presence cue that moved when they committed would be a disclosure.
  void _presence(Canvas canvas, Size size, double ground, bool silhouette) {
    final h = size.height * 0.085;
    // Clear of the green flag's fly edge, which reaches ~0.81 of the width.
    final cx = size.width * 0.91;
    final headR = h * 0.26;
    final headY = ground - h + headR;
    final body = Path()
      ..addOval(Rect.fromCircle(center: Offset(cx, headY), radius: headR))
      ..moveTo(cx - headR * 1.5, ground)
      ..quadraticBezierTo(
        cx - headR * 1.5,
        headY + headR * 1.5,
        cx - headR * 0.85,
        headY + headR * 1.5,
      )
      ..lineTo(cx + headR * 0.85, headY + headR * 1.5)
      ..quadraticBezierTo(
        cx + headR * 1.5,
        headY + headR * 1.5,
        cx + headR * 1.5,
        ground,
      )
      ..close();
    canvas.drawPath(
      body,
      Paint()
        ..color =
            (silhouette ? const Color(0xFFFFFFFF) : const Color(0xFFBFB6AC))
                .withValues(alpha: 0.40 * (0.6 + 0.4 * light)),
    );
  }

  void _flag(
    Canvas canvas,
    Size size, {
    required FlagKind kind,
    required double x,
    required double lift,
    required bool silhouette,
    required double ground,
  }) {
    final h = size.height * 0.082;
    final w = h * 1.9;
    // The throw: up from the floor into the scenario's light.
    final top = ground - h * 1.35 - (ground - size.height * 0.44) * lift;
    final cloth = Cloth(
      kind: kind,
      rect: Rect.fromLTWH(x, top, w, h),
      phase: phase + (kind == FlagKind.red ? 0 : 1.9),
      lift: lift,
      speed: speed,
      front: front,
      frontForce: frontForce,
      // Slack falls away as it flies and returns as it settles.
      slack: 1 - 0.55 * lift,
    );
    ClothPainter(
      cloth: cloth,
      light: light,
    ).paint(canvas, silhouette: silhouette);
  }

  @override
  bool shouldRepaint(_FieldPainter old) => true;
}

Shader _linear(Offset from, Offset to, List<Color> colors) => LinearGradient(
  begin: Alignment.topCenter,
  end: Alignment.bottomCenter,
  colors: colors,
).createShader(Rect.fromPoints(from, to));

Shader _radial(Offset centre, double radius, List<Color> colors) =>
    RadialGradient(
      colors: colors,
    ).createShader(Rect.fromCircle(center: centre, radius: radius));
