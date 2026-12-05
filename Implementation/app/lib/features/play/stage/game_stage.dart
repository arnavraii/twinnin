/// The stage — shared by all five renderers, and the reason the product reads as
/// one thing rather than five minigames.
///
/// `M2-Game-Visual-Language.md` §1 and §4 fix what is shared: the surround, the
/// light pool, the vignette, the chrome, the prompt typography, the six named
/// beats and their timing, the waiting behaviour, the mismatch posture and the
/// intensity light system. What is **never** shared is composition, gesture,
/// material and reveal path — those four are each renderer's identity, so this
/// file contains none of them. It gives a renderer a lit stage and a beat clock
/// and gets out of the way.
///
/// The one thing worth saying twice: **the light is the escalation signal.** As
/// intimacy rises the pool closes in, the surround darkens, the hue warms and the
/// type draws tighter — two people leaning in. There is no badge, no bar and no
/// label on the stage itself (D-M2-16), which is also why the level is announced
/// by name to a screen reader and printed in the lobby: light and radius alone
/// would leave that user without it.
library;

import 'reactions.dart';
import 'dart:math' as math;

import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';

import '../../../config/environment.dart';
import '../../../design/tokens/colours.dart';
import '../../../design/tokens/motion.dart';
import '../../../design/tokens/space.dart';
import '../../../design/tokens/typography.dart';
import '../../../domain/game.dart';
import '../../../l10n/app_localizations.dart';
import 'game_backdrop.dart';

/// The six named beats (`M2-Motion-Haptics-Sound.md` §3), plus the two states a
/// renderer needs either side of them.
enum GameBeat {
  /// Objects arriving on the stage. Per-game; the stage only supplies the light.
  entering,

  /// The prompt is readable and the choice is open.
  choosing,

  /// Committed. Light holds on the chosen object, the other falls back.
  locked,

  /// §3.2 — the most-seen beat in the product. A slow light breath, the
  /// partner's avatar present at 40%, and **no progress indicator**: we cannot
  /// know how long another human will take, and a bar that stalls is worse than
  /// none.
  waiting,

  /// §3.3 — 480 ms, and both answers arrive at the SAME instant. Staggering them
  /// would imply one matters more.
  revealing,

  /// §3.4 — warm bloom, the pair draws together.
  matched,

  /// §3.4 — light HOLDS. No red, no shake, no cross, no error sound. A mismatch
  /// is content, not failure.
  mismatched,

  /// §3 — the round transition. 320 ms, light dips to 70%.
  transition,
}

/// The light state of the stage at one instant, in multiples of the level's
/// nominal intensity.
///
/// Expressed as a value rather than an animation so that the reduced-motion form
/// is the *same state* at a fixed value rather than a second code path — "reduce
/// motion removes movement, never the state change" (§4).
class StageLight {
  const StageLight({required this.intensity, required this.poolRadius});

  final double intensity;
  final double poolRadius;
}

/// Per-level light, straight from `M2-Game-Visual-Language.md` §3.
///
/// As intimacy rises: hue warms, pool tightens, vignette deepens, surround
/// darkens, tracking draws in.
class IntensityTreatment {
  const IntensityTreatment({
    required this.level,
    required this.hue,
    required this.poolRadius,
    required this.vignette,
    required this.surroundIsGround0,
    required this.tracking,
  });

  factory IntensityTreatment.of(IntensityLevel level) => switch (level) {
    IntensityLevel.icebreaker => const IntensityTreatment(
      level: IntensityLevel.icebreaker,
      hue: IntensityLight.icebreaker,
      poolRadius: 0.86,
      vignette: 0.10,
      surroundIsGround0: false,
      tracking: 0,
    ),
    IntensityLevel.romantic => const IntensityTreatment(
      level: IntensityLevel.romantic,
      hue: IntensityLight.romantic,
      poolRadius: 0.70,
      vignette: 0.20,
      surroundIsGround0: false,
      tracking: -0.005,
    ),
    IntensityLevel.flirty => const IntensityTreatment(
      level: IntensityLevel.flirty,
      hue: IntensityLight.flirty,
      poolRadius: 0.58,
      vignette: 0.30,
      surroundIsGround0: true,
      tracking: -0.01,
    ),
    IntensityLevel.chemistry => const IntensityTreatment(
      level: IntensityLevel.chemistry,
      hue: IntensityLight.chemistry,
      poolRadius: 0.46,
      vignette: 0.40,
      surroundIsGround0: true,
      tracking: -0.015,
    ),
    // Modelled, no content authored (M0 §4.2). Present so the system is complete,
    // never reachable from a session the server would serve.
    IntensityLevel.spicy => const IntensityTreatment(
      level: IntensityLevel.spicy,
      hue: IntensityLight.spicy,
      poolRadius: 0.38,
      vignette: 0.48,
      surroundIsGround0: true,
      tracking: -0.015,
    ),
  };

  final IntensityLevel level;
  final IntensityLight hue;
  final double poolRadius;
  final double vignette;
  final bool surroundIsGround0;

  /// A fraction of the font size, applied as letter spacing.
  final double tracking;
}

/// Drives the shared beat timings so that five renderers cannot drift apart on
/// them. A renderer reads [light] and [progress]; the paths are its own.
class StageBeatController extends ChangeNotifier {
  StageBeatController({required TickerProvider vsync, required this.reduced})
    : _breath = AnimationController(
        vsync: vsync,
        duration: MotionDuration.breath,
      ),
      _beat = AnimationController(
        vsync: vsync,
        duration: MotionDuration.reveal,
      );

  final bool reduced;
  final AnimationController _breath;
  final AnimationController _beat;

  GameBeat _current = GameBeat.entering;
  GameBeat get beat => _current;

  /// 0 → 1 across the current beat. A renderer times its own travel against this
  /// so the reveal lands with the light rather than near it.
  double get progress => _beat.value;

  Listenable get repaint => Listenable.merge([_breath, _beat]);

  Future<void> to(GameBeat next) async {
    _current = next;
    notifyListeners();

    if (next == GameBeat.waiting) {
      // §3.2 — a continuous breath, 2,400 ms, and NOT a spinner. Under reduced
      // motion it is a static 94%: the state is still legible, the movement is
      // gone (§4).
      if (!reduced) {
        _breath.repeat(reverse: true);
      } else {
        _breath.stop();
      }
      return;
    }

    _breath.stop();
    _breath.value = 0;

    _beat.duration = switch (next) {
      GameBeat.revealing => MotionDuration.reveal,
      GameBeat.matched || GameBeat.mismatched => MotionDuration.celebrate,
      GameBeat.transition => MotionDuration.transition,
      GameBeat.locked => MotionDuration.micro,
      _ => MotionDuration.standard,
    };

    if (reduced) {
      // The state arrives; the travel does not. A cross-fade survives at
      // `motion.micro` because an instantaneous swap reads as a glitch.
      _beat.duration = MotionDuration.micro;
    }

    _beat.value = 0;
    await _beat.forward().orCancel.catchError((_) {});
  }

  /// The light at this instant, as a multiple of the level's nominal intensity.
  ///
  /// The reveal curve is §3.3 exactly: 70% at rest, rising to 110% over the first
  /// 120 ms as anticipation while nothing has moved yet, then settling to 100%
  /// as the pool tightens around the pair.
  StageLight get light {
    switch (_current) {
      case GameBeat.waiting:
        if (reduced) return const StageLight(intensity: 0.94, poolRadius: 1);
        // 100 → 88 → 100. The controller reverses, so `value` is a triangle.
        final t = Curves.easeInOut.transform(_breath.value);
        return StageLight(intensity: 1.0 - 0.12 * t, poolRadius: 1);

      case GameBeat.revealing:
        if (reduced) return const StageLight(intensity: 1.0, poolRadius: 0.94);
        final t = _beat.value;
        if (t < 0.25) {
          return StageLight(
            intensity: 0.70 + 0.40 * (t / 0.25),
            poolRadius: 1.0 + 0.08 * (t / 0.25),
          );
        }
        if (t < 0.667) {
          return const StageLight(intensity: 1.10, poolRadius: 1.08);
        }
        final s = (t - 0.667) / 0.333;
        return StageLight(
          intensity: 1.10 - 0.10 * s,
          poolRadius: 1.08 - 0.14 * s,
        );

      case GameBeat.matched:
        if (reduced) return const StageLight(intensity: 1.0, poolRadius: 0.94);
        // §3.4 — a warm bloom, 100 → 125 → 100 over `motion.celebrate`.
        final t = Curves.easeInOut.transform(
          _beat.value < 0.5 ? _beat.value * 2 : (1 - _beat.value) * 2,
        );
        return StageLight(intensity: 1.0 + 0.25 * t, poolRadius: 0.94);

      case GameBeat.mismatched:
        // NO CHANGE. The light holds steady, which is the whole point: a
        // mismatch gets no negative treatment and no treatment at all beyond
        // the pair separating (rule 24).
        return const StageLight(intensity: 1.0, poolRadius: 0.94);

      case GameBeat.transition:
        final t = _beat.value;
        final dip = t < 0.5
            ? 1.0 - 0.30 * (t * 2)
            : 0.70 + 0.30 * ((t - 0.5) * 2);
        return StageLight(intensity: reduced ? 1.0 : dip, poolRadius: 1);

      case GameBeat.locked:
        // §3.1 — the chosen option's pool tightens 12% and holds.
        return const StageLight(intensity: 1.0, poolRadius: 0.88);

      case GameBeat.entering:
      case GameBeat.choosing:
        return const StageLight(intensity: 1.0, poolRadius: 1);
    }
  }

  @override
  void dispose() {
    _breath.dispose();
    _beat.dispose();
    super.dispose();
  }
}

/// Paints the surround, the light pool and the vignette. Nothing else — every
/// object on the stage belongs to the renderer.
class _StagePainter extends CustomPainter {
  _StagePainter({
    required this.treatment,
    required this.light,
    required this.lightFrom,
    required this.brightness,
  });

  final IntensityTreatment treatment;
  final StageLight light;

  /// Where the light hangs. Per-game: Chemistry Cards centres its pool on the
  /// deck at 46% height, Who Is More Likely runs it wide along the beam.
  final Alignment lightFrom;
  final Brightness brightness;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;

    // Surround. `ground.0` is Class A Theatre only (D-M3-08) — a game stage IS
    // that class, and the level decides which of the two grounds applies (§3).
    final surround = treatment.surroundIsGround0
        ? Grounds.ground0.of(brightness)
        : Grounds.ground1.of(brightness);
    canvas.drawRect(rect, Paint()..color = surround);

    // The pool. Radius is the level's, scaled by the beat.
    final radius = treatment.poolRadius * light.poolRadius;
    final hue = treatment.hue.hue;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(
          center: lightFrom,
          radius: radius,
          colors: [
            hue.withValues(alpha: (0.30 * light.intensity).clamp(0.0, 1.0)),
            hue.withValues(alpha: (0.09 * light.intensity).clamp(0.0, 1.0)),
            hue.withValues(alpha: 0.0),
          ],
          stops: const [0.0, 0.52, 1.0],
        ).createShader(rect),
    );

    // Vignette, one step deeper per level.
    canvas.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(
          radius: 0.95,
          colors: [
            const Color(0x000B0A0C),
            Color(0xFF0B0A0C).withValues(alpha: treatment.vignette),
          ],
          stops: const [0.5, 1.0],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(_StagePainter old) =>
      old.light.intensity != light.intensity ||
      old.light.poolRadius != light.poolRadius ||
      old.treatment.level != treatment.level ||
      old.lightFrom != lightFrom;
}

/// The stage shell: surround, pool, vignette, chrome and the prompt.
///
/// The tab bar is suppressed here (M1-UX-Architecture §3.2) — the stage is
/// full-bleed Class A Theatre, and navigation chrome on it would break the room.
/// CHEMISTRY THEATRE (2026-12-05, page 16): the DUO STAGE — who is playing, for the shared chrome. Provided by the
/// session; absent in a renderer test, where the chrome simply has no avatars. Names only: it carries NOTHING about
/// whether the other person has answered (rule 29 — the length of a wait is the answer).
class DuoStage extends InheritedWidget {
  const DuoStage({required this.youLabel, required this.themName, required super.child, super.key});

  final String youLabel;
  final String themName;

  static DuoStage? maybeOf(BuildContext context) => context.dependOnInheritedWidgetOfExactType<DuoStage>();

  @override
  bool updateShouldNotify(DuoStage old) => old.youLabel != youLabel || old.themName != themName;
}

/// The duo light: rose along one edge, teal along the other — two people — and gold in the centre ONLY once the server
/// has revealed the round (both answered). Shared surround, never a renderer axis (rule 79).
class _DuoLight extends CustomPainter {
  const _DuoLight({required this.revealed});

  final bool revealed;

  @override
  void paint(Canvas canvas, Size s) {
    void pool(Offset c, double r, Color colour, double a) => canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = RadialGradient(colors: [colour.withValues(alpha: a), colour.withValues(alpha: 0)])
            .createShader(Rect.fromCircle(center: c, radius: r)),
    );
    pool(Offset(-s.width * 0.2, s.height * 0.45), s.width * 0.75, BrandGold.rose, 0.16);
    pool(Offset(s.width * 1.2, s.height * 0.45), s.width * 0.75, BrandGold.teal, 0.16);
    if (revealed) pool(Offset(s.width / 2, s.height * 0.45), s.width * 0.55, BrandGold.brightGold, 0.14);
  }

  @override
  bool shouldRepaint(covariant _DuoLight old) => old.revealed != revealed;
}

class GameStage extends StatelessWidget {
  const GameStage({
    required this.treatment,
    required this.beats,
    required this.promptText,
    required this.roundLabel,
    required this.levelLabel,
    required this.onLeave,
    required this.onSafety,
    required this.child,
    required this.slot,
    this.lightFrom = const Alignment(0, -0.08),
    this.footer,
    this.backdrop,
    this.failure,
    this.revealed = false,
    super.key,
  });

  /// PL-22: the renderer has REVEALED this round (both answers in, per the server). Only then does the stage add
  /// the shared reaction strip, and only where its host provided [StageReactions]. A renderer reports the fact and
  /// nothing else; the strip is chrome, never part of a renderer's identity (rule 79).
  final bool revealed;

  final IntensityTreatment treatment;
  final StageBeatController beats;

  /// A LIVE TEXT LAYER, never baked into an asset: a baked prompt would need
  /// re-rendering per locale and multiply the art cost by the locale count
  /// (`M2-Game-Visual-Language.md` §5).
  final String promptText;
  final String roundLabel;
  final String levelLabel;
  final VoidCallback onLeave;
  final VoidCallback onSafety;
  final Widget child;

  /// WHICH GAME'S BACKDROP ART THIS STAGE CARRIES.
  ///
  /// Backdrop art is supplied as an image per game, not designed in code
  /// (product owner, 2026-11-11). The stage positions it and nothing else; it
  /// is the same kind of slot as [backdrop], one layer further back. Required
  /// rather than optional, because a renderer that forgets it would quietly
  /// have no place to put the art it was given.
  final BackdropSlot slot;

  final Alignment lightFrom;
  final Widget? footer;

  /// A FAILURE THIS STAGE'S OWN OPERATION PRODUCED, reported here.
  ///
  /// FOUND ON A DEVICE. A refused answer returned `false`, the renderer put the
  /// choice back to merely placed, and the only explanation was written to a
  /// notice in the Play lobby — a screen the player is not on while they are
  /// playing. From the stage it read as *I committed, nothing happened, my
  /// choice quietly became uncommitted*.
  ///
  /// It is a shared slot because the failure is shared: all four renderers send
  /// an answer through one call and all four had the same silence. Null for a
  /// stage with nothing to report, which is almost always.
  final StageFailure? failure;

  /// A FULL-BLEED composition layer, above the stage light and below the chrome.
  ///
  /// Some renderers are not objects standing in a pool — they are the whole
  /// room. Would You Rather's diptych runs edge to edge with its seam the full
  /// height of the screen, and Guess Me's mirror will do the same. Those cannot
  /// live in [child], which is the band between the prompt and the footer.
  ///
  /// It is a slot, not a component: the stage supplies the position and nothing
  /// else, so two renderers using it share no composition.
  final Widget? backdrop;

  /// **A THEATRE IS DARK.** The stage does not follow the system appearance:
  /// D-M2-38 makes the daylight system first-class and then names the exception —
  /// theatre surfaces (the game stage, the reveal, chemistry, calls) take
  /// Nocturne's **darkest expression**. A game stage in daylight would put the
  /// light pool, the vignette and every lit object on a bone ground, which is
  /// not a dimmer version of the design: it is the absence of it.
  ///
  /// This is also the one place `ground.0` is permitted (D-M3-08), because this
  /// IS Class A Theatre.
  static const stageBrightness = Brightness.dark;

  @override
  Widget build(BuildContext context) {
    const brightness = stageBrightness;

    // THE FOUR-AXIS SILHOUETTE TEST, as a thing that can actually be run.
    //
    // M2 §2.6's first test is: with all text removed and in pure black and
    // white, can the game be identified from its composition alone? That is an
    // M7 exit requirement for all five renderers, so it needs to be repeatable
    // on a device rather than judged from a screenshot someone edited. A review
    // build passes `TWINNIN_SILHOUETTE=true` and the stage renders itself in
    // greyscale with every text layer invisible — the composition and nothing
    // else. Like the review session it is compiled in, dev-only, and absent
    // from any build that does not ask for it.
    final silhouette = ReviewFlags.silhouette;

    return Semantics(
      container: true,
      // M4 §5 — stage entry announces the round and the intensity level BY
      // NAME. A game is mostly non-text; without this it is unplayable, and the
      // level is carried by light and radius, which cannot be heard.
      label: L10n.of(context).a11yStageEntry(roundLabel, levelLabel),
      // THE CHILDREN KEEP THEIR OWN NODES.
      //
      // Without this the default applies, descendants annotate THIS node, and
      // the entire stage collapses into one unreachable sentence: the prompt,
      // both choices and the footer arrive as a single run of text with no
      // buttons in it. Verified on a device — the accessibility tree held
      // three nodes for the whole game, of which two were Leave and Safety.
      //
      // It is a shared-stage change made for Who Is More Likely, whose
      // accessible route is a button per participant and therefore cannot
      // exist at all while the children are merged. It is an improvement for
      // the other renderers on the same grounds and changes nothing visual:
      // the stage still announces round and level on entry, and each control
      // is now reachable instead of being read out as part of a paragraph.
      explicitChildNodes: true,
      child: _Greyscale(
        enabled: silhouette,
        child: DefaultTextStyle(
          // Outside a Material ancestor, Flutter paints text with a yellow debug
          // underline. The stage is deliberately not a Material surface, so it
          // states its own default rather than inheriting one.
          style: TypeScale.body.copyWith(
            color: Inks.hi.of(brightness),
            decoration: TextDecoration.none,
          ),
          child: ColoredBox(
            color: Grounds.ground0.of(brightness),
            child: GameBackdrop(
              slot: slot,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ListenableBuilder(
                    listenable: beats.repaint,
                    builder: (context, _) => CustomPaint(
                      painter: _StagePainter(
                        treatment: treatment,
                        light: beats.light,
                        lightFrom: lightFrom,
                        brightness: brightness,
                      ),
                    ),
                  ),
                  if (DuoStage.maybeOf(context) != null)
                    Positioned.fill(
                      child: IgnorePointer(
                        child: CustomPaint(painter: _DuoLight(revealed: revealed)),
                      ),
                    ),
                  if (backdrop != null) ...[
                    Positioned.fill(child: backdrop!),
                    // THE CHROME SCRIM. Once a renderer paints a world behind the
                    // chrome, the back and safety controls can no longer rely on the
                    // stage being dark where they happen to sit — a bright sky, a lit
                    // window or a water specular could land under either of them.
                    // `scrim.top` is the approved token for exactly this (M2 §1.7),
                    // and it is a gradient over the top 18% rather than a bar, so
                    // neither control acquires a container.
                    const Positioned(
                      left: 0,
                      right: 0,
                      top: 0,
                      height: 260,
                      child: DecoratedBox(
                        decoration: BoxDecoration(gradient: Scrims.top),
                      ),
                    ),
                  ],
                  SafeArea(
                    child: Column(
                      children: [
                        _Chrome(
                          roundLabel: roundLabel,
                          onLeave: onLeave,
                          onSafety: onSafety,
                          hidden: silhouette,
                        ),
                        _Prompt(
                          text: promptText,
                          treatment: treatment,
                          hidden: silhouette,
                        ),
                        Expanded(child: child),
                        if (failure != null)
                          _Failure(failure: failure!, hidden: silhouette),
                        if (revealed &&
                            !silhouette &&
                            StageReactions.maybeOf(context) != null)
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: Space.s6,
                            ),
                            child: ReactionStrip(
                              key: ValueKey(
                                'reactions-${StageReactions.maybeOf(context)!.roundIndex}',
                              ),
                              scope: StageReactions.maybeOf(context)!,
                            ),
                          ),
                        if (footer != null)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(
                              Space.s6,
                              0,
                              Space.s6,
                              Space.s6,
                            ),
                            child: footer,
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Pure black and white, for the silhouette test. The luminance coefficients are
/// the standard ones, so a colour that is merely *different* from another does
/// not survive as a tonal difference it never had.
class _Greyscale extends StatelessWidget {
  const _Greyscale({required this.enabled, required this.child});

  final bool enabled;
  final Widget child;

  @override
  Widget build(BuildContext context) => enabled
      ? ColorFiltered(
          colorFilter: const ColorFilter.matrix(<double>[
            0.2126, 0.7152, 0.0722, 0, 0, //
            0.2126, 0.7152, 0.0722, 0, 0, //
            0.2126, 0.7152, 0.0722, 0, 0, //
            0, 0, 0, 1, 0, //
          ]),
          child: child,
        )
      : child;
}

class _Chrome extends StatelessWidget {
  const _Chrome({
    required this.roundLabel,
    required this.onLeave,
    required this.onSafety,
    this.hidden = false,
  });

  final String roundLabel;
  final VoidCallback onLeave;
  final VoidCallback onSafety;

  /// Silhouette review: the round indicator is text too. "With all text
  /// removed" has to mean all of it, or the test is answered partly by reading.
  final bool hidden;

  @override
  Widget build(BuildContext context) {
    const brightness = GameStage.stageBrightness;
    final ink = Inks.mid.of(brightness);
    final l10n = L10n.of(context);
    final duo = DuoStage.maybeOf(context);

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: Space.s5,
        vertical: Space.s4,
      ),
      child: Row(
        children: [
          _ChromeControl(
            glyph: _Glyph.leave,
            label: l10n.gameLeave,
            onTap: onLeave,
            colour: ink,
          ),
          Expanded(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (duo != null && !hidden) ...[
                  _DuoAvatar(name: duo.youLabel, ring: BrandGold.rose),
                  const SizedBox(width: Space.s2),
                ],
                Flexible(
                  child: Text(
                    roundLabel,
                    textAlign: TextAlign.center,
                    style: TypeScale.caption.copyWith(
                      color: hidden ? const Color(0x00000000) : ink,
                    ),
                  ),
                ),
                if (duo != null && !hidden) ...[
                  const SizedBox(width: Space.s2),
                  _DuoAvatar(name: duo.themName, ring: BrandGold.teal),
                ],
              ],
            ),
          ),
          _ChromeControl(
            glyph: _Glyph.safety,
            label: l10n.gameSafety,
            onTap: onSafety,
            colour: ink,
          ),
        ],
      ),
    );
  }
}

/// One player, opposite the other: an initial in a ring of their colour, named for assistive technology. Never a
/// status — not "answered", not "waiting".
class _DuoAvatar extends StatelessWidget {
  const _DuoAvatar({required this.name, required this.ring});

  final String name;
  final Color ring;

  @override
  Widget build(BuildContext context) => Semantics(
    label: name,
    excludeSemantics: true,
    child: Container(
      width: 30,
      height: 30,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: BrandGold.charcoal,
        border: Border.all(color: ring, width: 1.6),
      ),
      child: Text(
        name.isEmpty ? '' : name.characters.first.toUpperCase(),
        style: TypeScale.label.copyWith(color: BrandGold.textPrimary),
      ),
    ),
  );
}

enum _Glyph { leave, safety }

class _ChromeControl extends StatelessWidget {
  const _ChromeControl({
    required this.glyph,
    required this.label,
    required this.onTap,
    required this.colour,
  });

  final _Glyph glyph;
  final String label;
  final VoidCallback onTap;
  final Color colour;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    child: GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      // 48 dp, not 44: Android's minimum is the larger of the two and CR-031 was
      // raised because this was 44.2 dp (M6-Android-Validation §3).
      child: SizedBox(
        width: 48,
        height: 48,
        child: CustomPaint(
          painter: _GlyphPainter(glyph: glyph, colour: colour),
        ),
      ),
    ),
  );
}

class _GlyphPainter extends CustomPainter {
  _GlyphPainter({required this.glyph, required this.colour});

  final _Glyph glyph;
  final Color colour;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = colour
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    final c = size.center(Offset.zero);

    switch (glyph) {
      case _Glyph.leave:
        // A chevron. Leaving is a back action, not a destructive one.
        canvas.drawPath(
          Path()
            ..moveTo(c.dx + 4, c.dy - 7)
            ..lineTo(c.dx - 4, c.dy)
            ..lineTo(c.dx + 4, c.dy + 7),
          p,
        );
      case _Glyph.safety:
        // A shield outline. Reachable from every game surface (FDD 7).
        canvas.drawPath(
          Path()
            ..moveTo(c.dx, c.dy - 8)
            ..lineTo(c.dx + 7, c.dy - 4)
            ..lineTo(c.dx + 7, c.dy + 2)
            ..quadraticBezierTo(c.dx + 7, c.dy + 7, c.dx, c.dy + 9)
            ..quadraticBezierTo(c.dx - 7, c.dy + 7, c.dx - 7, c.dy + 2)
            ..lineTo(c.dx - 7, c.dy - 4)
            ..close(),
          p,
        );
    }
  }

  @override
  bool shouldRepaint(_GlyphPainter old) =>
      old.glyph != glyph || old.colour != colour;
}

class _Prompt extends StatelessWidget {
  const _Prompt({
    required this.text,
    required this.treatment,
    this.hidden = false,
  });

  final String text;
  final IntensityTreatment treatment;

  /// Silhouette review: the text layer is still laid out, so the composition
  /// keeps the space the prompt occupies, and simply does not paint.
  final bool hidden;

  /// The longest line the prompt is allowed to run.
  ///
  /// A prompt that runs the full width of a phone is already at the edge of a
  /// comfortable measure; on anything wider it becomes a paragraph. 420 dp is
  /// about 26–30 characters of `display.m`, which is what the type was sized
  /// for.
  static const maxMeasure = 420.0;

  /// The horizontal safe area. Wider than the stage gutter on purpose: the
  /// prompt sits over two lit worlds and a seam, and text that runs to the
  /// screen edge crowds both.
  static const gutter = Space.s8;

  /// The share of the stage the prompt may occupy before the type steps down.
  static const bandFraction = 0.34;

  @override
  Widget build(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context);
    final size = MediaQuery.sizeOf(context);
    final maxWidth = math.min(size.width - gutter * 2, maxMeasure);
    final maxHeight = size.height * bandFraction;

    // ONE documented step down, never free shrinking.
    //
    // The authoring budget is the real control — 90 characters for Would You
    // Rather, measured in fr-CA, and a prompt over budget cannot reach
    // `reviewed` (M4 D-M4-02). So at normal text size the prompt always fits and
    // this never fires. It exists for the case the budget cannot cover: a user
    // at 180% text, where even a short prompt needs more room than the band
    // has. The alternative at that size is a prompt that collides with the
    // worlds or with the chrome, and a reader who needs 180% text is exactly
    // the reader who cannot afford either.
    final base = TypeScale.displayM;
    final stepped = base.copyWith(
      fontSize: (base.fontSize ?? 27) * 0.82,
      height: 32 / ((base.fontSize ?? 27) * 0.82),
    );

    final style = _fits(base, maxWidth, maxHeight, scale) ? base : stepped;

    return Padding(
      padding: const EdgeInsets.fromLTRB(gutter, Space.s2, gutter, Space.s6),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth, maxHeight: maxHeight),
        // Top of the band, not the middle of it: the band is a MAXIMUM, and a
        // short prompt centred in it floats away from the chrome and pushes the
        // composition down for no reason.
        child: Align(
          alignment: Alignment.topCenter,
          child: Text(
            text,
            textAlign: TextAlign.center,
            // No maxLines: the prompt WRAPS rather than truncating. A truncated
            // question is not a question, and the band plus the step-down are
            // what keep it from growing into the composition.
            style: style.copyWith(
              color: hidden
                  ? const Color(0x00000000)
                  : Inks.hi.of(brightnessOf),
              // ADDITIVE. The type scale's own optical tracking stays; the
              // level's tracking draws in on top of it, so the prompt tightens
              // as the room closes.
              letterSpacing:
                  (style.fontSize ?? 27) * (-0.015 + treatment.tracking),
            ),
          ),
        ),
      ),
    );
  }

  static Brightness get brightnessOf => GameStage.stageBrightness;

  /// Measures the prompt at a candidate style, at the user's own text scale.
  bool _fits(
    TextStyle style,
    double maxWidth,
    double maxHeight,
    TextScaler scale,
  ) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      textAlign: TextAlign.center,
      textScaler: scale,
    )..layout(maxWidth: maxWidth);
    return painter.height <= maxHeight;
  }
}

/// Announces a beat to a screen reader, once per entry.
///
/// M4 §5 is explicit that a reveal is announced as "You chose x. [Name] chose y"
/// followed by "You matched" or "You chose differently" — **never "incorrect"**.
/// The announcement carries the same posture as the visuals: nothing here grades
/// an answer.
void announceBeat(String message, TextDirection direction) {
  SemanticsService.announce(message, direction);
}

// ignore_for_file: deprecated_member_use

/// What a stage says when its own authoritative operation did not go through.
///
/// Not an error type and not a status: two short lines and, where re-sending is
/// genuinely valid, one quiet action.
class StageFailure {
  const StageFailure({required this.onRetry});

  /// Re-sends the SAME thing the player already chose. Null where retrying
  /// would be refused the same way, and then the stage states the situation and
  /// offers nothing — an action that cannot work is worse than no action.
  ///
  /// **Never sends a different option.** Substituting a choice to make a request
  /// succeed would be the client deciding the answer (rule 6).
  final VoidCallback? onRetry;
}

/// The failure state, in Theatre.
///
/// Deliberately NOT: a snackbar (it leaves, and the stage is where the problem
/// is), a red card (`state.danger` is for danger, and a dropped request is not
/// one — rule 24 keeps red out of this surface entirely), a modal (the round is
/// recoverable, so taking the screen away would be a bigger interruption than
/// the fault), or any motion (nothing happened that is worth animating, and
/// reduced motion would have to undo it anyway).
///
/// It is two lines of type and one quiet control on the stage's own ground: the
/// same vocabulary the footer already uses, so it reads as part of the room
/// rather than as chrome that arrived from somewhere else.
///
/// **It says nothing about the other participant.** Not whether they have
/// answered, not whether they are waiting, not whether the round is theirs to
/// finish — a failure line that varied with their state would be a side channel
/// (rule 78), and a player who learns something about the counterparty by
/// failing to send would have found a way to ask.
class _Failure extends StatelessWidget {
  const _Failure({required this.failure, required this.hidden});

  final StageFailure failure;
  final bool hidden;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    const brightness = GameStage.stageBrightness;
    final colour = hidden ? const Color(0x00000000) : Inks.mid.of(brightness);

    return Semantics(
      container: true,
      liveRegion: true,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(Space.s6, 0, Space.s6, Space.s2),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              l10n.gameAnswerNotSent,
              textAlign: TextAlign.center,
              style: TypeScale.body.copyWith(
                color: colour,
                decoration: TextDecoration.none,
              ),
            ),
            const SizedBox(height: Space.s1),
            Text(
              l10n.gameAnswerStillYours,
              textAlign: TextAlign.center,
              style: TypeScale.caption.copyWith(
                color: hidden
                    ? const Color(0x00000000)
                    : Inks.lo.of(brightness),
                decoration: TextDecoration.none,
              ),
            ),
            if (failure.onRetry != null)
              Semantics(
                container: true,
                button: true,
                label: l10n.gameAnswerTryAgain,
                onTap: failure.onRetry,
                excludeSemantics: true,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: failure.onRetry,
                  child: SizedBox(
                    height: Layout.touchTarget,
                    child: Center(
                      child: Text(
                        l10n.gameAnswerTryAgain,
                        // NOT THE ACCENT. The renderer's own lead control is
                        // already the one accent-carrying element on this
                        // screen, and a second would break rule 22 — which is
                        // exactly what the first device capture showed, with
                        // "Try again" and "Leave it there" both in ember. It
                        // takes the weight of a named control instead: the
                        // brightest ink, label type, full touch target.
                        style: TypeScale.label.copyWith(
                          color: hidden
                              ? const Color(0x00000000)
                              : Inks.hi.of(brightness),
                          decoration: TextDecoration.none,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
