/// M2-Motion-Haptics-Sound §2 — motion tokens.
///
/// Governing principle: **light moves, objects settle.** Light carries change and
/// objects carry weight. Nothing bounces.
///
/// Reduced motion is handled by [MotionPolicy], not by scattering
/// `MediaQuery.disableAnimations` checks through widgets — and per CLAUDE.md
/// rule 37, **copy inherits the job motion was doing**: where full motion is
/// evocative, reduced motion must be literal. Durations collapsing to zero is
/// only half of that contract; the other half is the widget providing the words.
library;

import 'package:flutter/widgets.dart';

abstract final class MotionDuration {
  /// Press feedback, haptic-synced.
  static const instant = Duration(milliseconds: 90);

  /// Selection, toggle, chip.
  static const micro = Duration(milliseconds: 140);

  /// Sheet, drawer, inline state change.
  static const standard = Duration(milliseconds: 220);

  /// Screen-to-screen, lobby to stage.
  static const transition = Duration(milliseconds: 320);

  /// The reveal beat.
  static const reveal = Duration(milliseconds: 480);

  /// Match, connection, chemistry score.
  static const celebrate = Duration(milliseconds: 720);

  /// §3.2 — the waiting light breath: 100% → 88% → 100%.
  static const breath = Duration(milliseconds: 2400);

  /// Nothing exceeds this. A user waiting on another human must never also wait
  /// on our animation.
  static const ceiling = celebrate;
}

/// §2.2 — easing. **No spring curves, no overshoot, no bounce anywhere.** The one
/// documented exception is the chemistry-score numeral, and it is a settle.
abstract final class Easings {
  static const standard = Cubic(0.2, 0, 0, 1);

  /// Objects arriving — long tail, no overshoot.
  static const settle = Cubic(0.16, 1, 0.3, 1);

  /// Light intensity and temperature changes.
  static const light = Cubic(0.4, 0, 0.6, 1);

  /// Leaving — accelerate out.
  static const exit = Cubic(0.4, 0, 1, 1);
}

/// Resolves motion against the platform's reduced-motion preference.
///
/// Read it from the context rather than from `MediaQuery` directly, so that the
/// one place deciding what reduced motion *means* is this class.
class MotionPolicy {
  const MotionPolicy({required this.reduced});

  /// True when the OS asks for reduced motion. On iOS and Android this maps to
  /// the accessibility setting; on web and desktop to `prefers-reduced-motion`.
  final bool reduced;

  static MotionPolicy of(BuildContext context) =>
      MotionPolicy(reduced: MediaQuery.disableAnimationsOf(context));

  /// A duration that respects the preference. Cross-fades survive at
  /// [MotionDuration.micro] because an instantaneous swap reads as a glitch; movement
  /// collapses to zero.
  Duration duration(Duration token, {bool isMovement = true}) {
    if (!reduced) return token;
    return isMovement ? Duration.zero : MotionDuration.micro;
  }

  Curve curve(Curve token) => reduced ? Curves.linear : token;

  /// §2.3 — transform discipline. Animate opacity, transform and light tokens.
  /// Never layout, width, height or text size: that is both a performance problem
  /// and the reason text reflows mid-animation.
  ///
  /// Kept as a named constant so a reviewer can point at it.
  static const animatesLayout = false;
}
