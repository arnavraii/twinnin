/// M3-Surface-Luminance-Strategy — the Class A / B / C architecture, and the two
/// hard rules, made enforceable.
///
/// The dark in Nocturne is **dramaturgical, not thematic**: it exists so that a lit
/// stage means something. Spending `ground.0` on a settings screen spends the
/// product's only dramatic device on a surface that does not need drama.
///
/// So `ground.0` is not reachable from this file by a Class B or Class C surface at
/// all. The resolver substitutes the correct ground instead of trusting every
/// future screen to remember rule 1 — including navigation chrome, where the
/// proposed exception was **rejected** at M3 approval (D-M3-08).
library;

import 'package:flutter/widgets.dart';

import 'tokens/colours.dart';
import 'tokens/space.dart';

enum SurfaceClass {
  /// **Always dark, immune to the system appearance setting.** A game at noon is
  /// still a lit stage.
  ///
  /// Game stage and all five renderers · answer-locked waiting · reveal · score ·
  /// level complete · chemistry result · Keep Talking · session closed · active
  /// voice and video calls.
  theatre,

  /// **Media-led. Mode-responsive. The photography is the surface.**
  ///
  /// Discover feed and empty states · full profile story · match celebration ·
  /// connections list · chat thread · temporary match conversation · connection
  /// profile.
  gallery,

  /// **Light-biased. Practical, text-dense, often used outdoors.** Deepens
  /// whitespace rather than the ground in dark mode.
  ///
  /// Onboarding and account creation · age-eligibility flow · profile builder and
  /// photo manager · preferences · date planning · account and settings · safety
  /// centre · all blocking interstitials.
  workshop,
}

/// The resolved luminance context for one screen.
///
/// Obtain it with [Surface.of]; it is published by [SurfaceScope], which every
/// screen wraps itself in. A widget that needs a ground colour asks this, never
/// [Grounds] directly — that is what keeps rule 1 checkable in review.
@immutable
class Surface {
  const Surface({required this.surfaceClass, required this.brightness});

  final SurfaceClass surfaceClass;

  /// The *effective* brightness. Theatre forces dark regardless of the system
  /// setting; the other two classes follow it.
  final Brightness brightness;

  factory Surface.resolve({
    required SurfaceClass surfaceClass,
    required Brightness systemBrightness,
  }) => Surface(
    surfaceClass: surfaceClass,
    brightness: surfaceClass == SurfaceClass.theatre
        ? Brightness.dark
        : systemBrightness,
  );

  bool get isDark => brightness == Brightness.dark;
  bool get isTheatre => surfaceClass == SurfaceClass.theatre;

  /// The app ground for this surface.
  ///
  /// **Rule 1 applied here.** Theatre gets `ground.0`. Gallery and Workshop never
  /// do: in dark mode they take `ground.1`, and in daylight Workshop takes the
  /// bone `ground.0` — which is a *light* value and so is not the theatre floor.
  Color get ground => switch (surfaceClass) {
    SurfaceClass.theatre => Grounds.ground0.dark,
    SurfaceClass.gallery => Grounds.ground1.of(brightness),
    SurfaceClass.workshop =>
      isDark ? Grounds.ground1.dark : Grounds.ground0.light,
  };

  /// A raised plane — a sheet, a lit region, a list object.
  Color get raised => Grounds.ground2.of(brightness);

  /// The highest plane — floating controls, the pinned action row.
  Color get floating => Grounds.ground3.of(brightness);

  /// Navigation chrome. **`ground.2` with a hairline top edge, never `ground.0`.**
  /// D-M3-08: the chrome exception was proposed and rejected.
  Color get chrome => Grounds.ground2.of(brightness);

  Color get inkHi => Inks.hi.of(brightness);
  Color get inkMid => Inks.mid.of(brightness);
  Color get inkLo => Inks.lo.of(brightness);

  /// Hairlines and disabled only. It fails text contrast by design.
  Color get hairline => Inks.faint.of(brightness);

  /// The accent permitted to fill the screen's single primary action (rule 2).
  Color get action => Accents.action(brightness);

  /// The accent permitted to carry small text. Below 24pt `accent.ember` itself
  /// is not permitted to carry text.
  Color get actionText => Accents.text(brightness);

  /// Ink to place *on* a filled accent element.
  Color get onAction => Grounds.ground0.dark;

  /// §3 — Workshop deepens **whitespace** rather than the ground in dark mode.
  /// That is the whole mechanism by which a dark Workshop surface reads as calm
  /// rather than dim, so it is a token, not a per-screen judgement.
  double get passageAir => switch (surfaceClass) {
    SurfaceClass.workshop => isDark ? Space.s10 : Space.s8,
    SurfaceClass.gallery => Space.s8,
    SurfaceClass.theatre => Space.s6,
  };

  @override
  bool operator ==(Object other) =>
      other is Surface &&
      other.surfaceClass == surfaceClass &&
      other.brightness == brightness;

  @override
  int get hashCode => Object.hash(surfaceClass, brightness);
}

/// Publishes the active [Surface] to a screen's subtree.
class SurfaceScope extends InheritedWidget {
  const SurfaceScope({required this.surface, required super.child, super.key});

  final Surface surface;

  static Surface of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<SurfaceScope>();
    assert(
      scope != null,
      'No SurfaceScope found. Every screen declares its surface class — see '
      'M3-Surface-Luminance-Strategy §2. Wrap the screen in a TwinninScreen.',
    );
    return scope!.surface;
  }

  @override
  bool updateShouldNotify(SurfaceScope oldWidget) =>
      oldWidget.surface != surface;
}
