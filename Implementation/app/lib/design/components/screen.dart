/// [TwinninScreen] — every screen's root.
///
/// It exists to make two things impossible to forget rather than merely
/// documented:
///
/// * A screen must **declare its surface class** (M3-Surface-Luminance-Strategy
///   §2). There is no default, so a new screen cannot drift into whatever ground
///   happened to look fine.
/// * `ground.0` resolution goes through [Surface], so rule 1 holds without each
///   screen remembering it.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../surface.dart';
import '../tokens/colours.dart';
import '../tokens/space.dart';

class TwinninScreen extends StatelessWidget {
  const TwinninScreen({
    required this.surfaceClass,
    required this.child,
    this.bottomAction,
    this.chrome,
    this.lightPool = true,
    this.mediaToTopEdge = false,
    this.padBottomAction = true,
    this.background,
    super.key,
  });

  /// CHEMISTRY FIELD (2026-12-06): a painted atmosphere between the ground and the content — background only, it
  /// ignores pointers and carries no meaning ([TwinninChemistryBackground]).
  final Widget? background;

  final SurfaceClass surfaceClass;
  final Widget child;

  /// The pinned action area. Reserves `space.14` plus the safe-area inset
  /// (M2-Design-Tokens §2).
  final Widget? bottomAction;

  /// Navigation chrome, if this screen carries any.
  final Widget? chrome;

  /// §3 — the class's lighting character. Workshop is broad and soft with no
  /// vignette; Gallery passages are lit from one edge; Theatre is a tight pool
  /// with falloff. Switched off for full-bleed media screens that supply their
  /// own light.
  final bool lightPool;

  /// Lets media reach the physical top edge, under the status bar.
  ///
  /// M2-Design-Tokens §7 and M3 §2.1: photography is full-bleed **to the screen
  /// edges**, and on ON-02 the headline overlaps the scrim's lower edge so the
  /// type sits *in* the image. Insetting for the status bar would leave a band of
  /// ground above the photograph and break that composition — which is exactly
  /// what the first Android run showed.
  ///
  /// `scrim.top` is what makes the status area legible over media (§1.7), and
  /// [FullBleedMedia] applies it. A text screen leaves this false.
  final bool mediaToTopEdge;

  /// CR-065 app-wide: a bottom action (a pill, an action with its failure line) sits inside the screen gutter with room
  /// above and below. False for chrome that lays itself out edge to edge — the tab bar, Discover's action row, a
  /// bottom action that already carries its own column.
  final bool padBottomAction;

  @override
  Widget build(BuildContext context) {
    final surface = Surface.resolve(
      surfaceClass: surfaceClass,
      systemBrightness: MediaQuery.platformBrightnessOf(context),
    );

    // The status-bar icons have to contrast with whatever is actually beneath
    // them: the media (always dark-grounded) when it reaches the top edge,
    // otherwise the screen's own ground. Android needs to be told; getting this
    // wrong gives dark icons on a dark photograph.
    final overlay = SystemUiOverlayStyle(
      statusBarColor: const Color(0x00000000),
      statusBarIconBrightness: mediaToTopEdge || surface.isDark
          ? Brightness.light
          : Brightness.dark,
      statusBarBrightness: mediaToTopEdge || surface.isDark
          ? Brightness.dark
          : Brightness.light,
      systemNavigationBarColor: surface.chrome,
      systemNavigationBarIconBrightness: surface.isDark
          ? Brightness.light
          : Brightness.dark,
    );

    return SurfaceScope(
      surface: surface,
      child: Builder(
        builder: (context) => DecoratedBox(
          // The ground is a solid. The light pool is a separate layer above it
          // (`foregroundDecoration`), not a gradient in the same decoration:
          // `BoxDecoration` paints a gradient *instead of* its colour, so
          // combining them silently drops the ground and leaves the pool
          // compositing against whatever happens to be behind the screen.
          decoration: BoxDecoration(color: surface.ground),
          position: DecorationPosition.background,
          // A transparent Material. Not a visual component — it is the ancestor
          // Flutter requires for text defaults and selection, and without it
          // every string renders with the framework's yellow "text outside a
          // Material" error decoration. `transparency` contributes no ground,
          // no elevation and no shape, so the Nocturne surface above is still
          // what gets drawn.
          child: Stack(
            fit: StackFit.expand,
            children: [
              ?background,
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: lightPool ? _pool(surface) : null,
                ),
                child: AnnotatedRegion<SystemUiOverlayStyle>(
                  value: overlay,
                  child: Material(
                    type: MaterialType.transparency,
                    child: SafeArea(
                      // Media reaching the top edge passes under the status bar;
                      // `scrim.top` keeps the status area legible over it.
                      top: !mediaToTopEdge,
                      bottom: bottomAction == null,
                      // The keyboard inset, applied to the WHOLE screen body.
                      //
                      // There is no Scaffold here, so nothing shrinks the layout
                      // when the IME appears — and a device run found what that
                      // costs. On the date-of-birth screen the Continue action is
                      // the last item in a ListView. With the viewport still at
                      // full height the list had nothing to scroll, so the action
                      // sat under a docked keyboard and could not be reached at
                      // all: not by scrolling, not by tapping. The only way out was
                      // to dismiss a keyboard nobody had said to dismiss.
                      //
                      // Insetting here rather than around the action fixes every
                      // screen at once, and for the right reason: a scroll view
                      // whose viewport is honest about its height becomes
                      // scrollable by itself. `SafeArea` consumes `padding`, which
                      // the framework already reduces by the insets, so the two do
                      // not double up.
                      child: Padding(
                        padding: EdgeInsets.only(
                          bottom: MediaQuery.viewInsetsOf(context).bottom,
                        ),
                        child: Column(
                          children: [
                            ?chrome,
                            Expanded(child: child),
                            if (bottomAction != null)
                              _BottomAction(
                                child: padBottomAction
                                    ? Padding(
                                        padding: const EdgeInsets.fromLTRB(
                                          Layout.gutter,
                                          Space.s3,
                                          Layout.gutter,
                                          Space.s4,
                                        ),
                                        child: bottomAction,
                                      )
                                    : bottomAction!,
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// The lighting lever (M3 §4, lever 5), per class.
  Gradient? _pool(Surface surface) => switch (surface.surfaceClass) {
    // Broad, soft, no vignette, no tight pools.
    SurfaceClass.workshop => RadialGradient(
      center: const Alignment(0, -0.75),
      radius: 1.2,
      tileMode: TileMode.clamp,
      stops: const [0.0, 1.0],
      colors: [
        surface.inkHi.withValues(alpha: surface.isDark ? 0.04 : 0.0),
        surface.inkHi.withValues(alpha: 0.0),
      ],
    ),
    // Directional, from one edge.
    SurfaceClass.gallery => LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      stops: const [0.0, 1.0],
      colors: [
        surface.inkHi.withValues(alpha: surface.isDark ? 0.03 : 0.0),
        surface.inkHi.withValues(alpha: 0.0),
      ],
    ),
    // Tight pool with heavy falloff, plus the vignette.
    SurfaceClass.theatre => Scrims.stage(IntensityLight.icebreaker),
  };
}

class _BottomAction extends StatelessWidget {
  const _BottomAction({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    // The gesture bar only. The keyboard inset is applied once, around the
    // whole body in TwinninScreen — taking the larger of the two here as well
    // would pad twice and leave a keyboard-sized gap above the keyboard.
    final inset = MediaQuery.viewPaddingOf(context).bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: inset),
      child: child,
    );
  }
}
