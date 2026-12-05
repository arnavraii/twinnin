/// The `ThemeData` the app runs on — assembled from tokens, and deliberately
/// hostile to Material defaults.
///
/// CLAUDE.md rule 71: a default Material component standing in for an approved
/// composition is a defect. So the Material widget defaults that would silently
/// produce one are neutralised here — `cardTheme` has no elevation and no
/// rounded rectangle, dividers are the hairline token, and the splash is removed
/// because an expanding ink circle is not in `M2-Motion-Haptics-Sound`.
///
/// The theme exists at all because `MaterialApp` needs one for routing,
/// localization delegates and text direction. Screens take their colours from
/// [Surface], not from `Theme.of(context).colorScheme`.
library;

import 'package:flutter/material.dart';

import 'tokens/colours.dart';
import 'tokens/motion.dart';
import 'tokens/shape.dart';
import 'tokens/space.dart';
import 'tokens/typography.dart';

abstract final class TwinninTheme {
  static ThemeData of(Brightness brightness) {
    final ink = Inks.hi.of(brightness);
    final ground = Grounds.ground1.of(brightness);

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      scaffoldBackgroundColor: ground,
      canvasColor: ground,
      fontFamily: Families.text,

      colorScheme: ColorScheme(
        brightness: brightness,
        primary: Accents.action(brightness),
        onPrimary: Grounds.ground0.dark,
        secondary: Accents.gold,
        onSecondary: Grounds.ground0.dark,
        error: States.danger.of(brightness),
        onError: Grounds.ground0.dark,
        surface: ground,
        onSurface: ink,
        surfaceContainerHighest: Grounds.ground3.of(brightness),
        outline: Inks.faint.of(brightness),
      ),

      textTheme: TextTheme(
        displayLarge: TypeScale.displayXl,
        displayMedium: TypeScale.displayL,
        displaySmall: TypeScale.displayM,
        titleLarge: TypeScale.title,
        bodyLarge: TypeScale.bodyL,
        bodyMedium: TypeScale.body,
        labelLarge: TypeScale.label,
        labelSmall: TypeScale.caption,
      ).apply(bodyColor: ink, displayColor: ink),

      // No expanding ink circle. Press feedback is `motion.instant` at scale
      // 0.975 with a light lift (M2-Motion §3.1), which PillButton implements.
      splashFactory: NoSplash.splashFactory,
      highlightColor: const Color(0x00000000),
      splashColor: const Color(0x00000000),

      dividerTheme: DividerThemeData(
        color: Inks.faint.of(brightness),
        thickness: 1,
        space: 1,
      ),

      // There is no general-purpose card (D-M2-08). Leaving the Material default
      // in place would make one available by accident.
      cardTheme: const CardThemeData(
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(borderRadius: Shapes.bleed),
      ),

      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: _LightLeadsTransitionBuilder(),
          TargetPlatform.iOS: _LightLeadsTransitionBuilder(),
          TargetPlatform.windows: _LightLeadsTransitionBuilder(),
          TargetPlatform.macOS: _LightLeadsTransitionBuilder(),
          TargetPlatform.linux: _LightLeadsTransitionBuilder(),
        },
      ),

      visualDensity: VisualDensity.standard,
      materialTapTargetSize: MaterialTapTargetSize.padded,
    );
  }
}

/// Screen-to-screen transition: `motion.transition`, `ease.standard`, and **light
/// leads** — the incoming screen fades up before it finishes arriving, and it
/// travels a short distance rather than a full screen width.
///
/// A full-width slide is a Material/Cupertino convention, not a Nocturne one, and
/// §2.3 forbids animating layout.
class _LightLeadsTransitionBuilder extends PageTransitionsBuilder {
  const _LightLeadsTransitionBuilder();

  @override
  Duration get transitionDuration => MotionDuration.transition;

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final motion = MotionPolicy.of(context);
    if (motion.reduced) {
      return FadeTransition(opacity: animation, child: child);
    }

    final eased = CurvedAnimation(parent: animation, curve: Easings.standard);
    return FadeTransition(
      // Light leads: opacity completes in the first 60% of the beat.
      opacity: CurvedAnimation(
        parent: animation,
        curve: const Interval(0, 0.6, curve: Easings.light),
      ),
      child: SlideTransition(
        position: Tween(
          begin: const Offset(0, 0.02),
          end: Offset.zero,
        ).animate(eased),
        child: child,
      ),
    );
  }
}

/// The screen gutter and a content column capped at the base width.
///
/// A wide viewport does not widen the reading column: desktop and web are review
/// conveniences, and letting a 1400pt window set the line length would be a
/// desktop affordance driving a mobile decision (CLAUDE.md rule 72).
class ContentColumn extends StatelessWidget {
  const ContentColumn({
    required this.child,
    this.gutter = Layout.gutter,
    super.key,
  });

  final Widget child;
  final double gutter;

  @override
  Widget build(BuildContext context) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: Layout.contentWidth),
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: gutter),
        child: child,
      ),
    ),
  );
}
