/// Full-bleed media, and an honest stand-in for it.
///
/// M2-Design-Tokens §7: photography is **full-bleed by default**, `radius 0`,
/// reaching screen edges — the primary anti-card device — and any text over it
/// sits on a scrim token. Never text on raw media.
///
/// [PlaceholderMedia] exists because production photography is not an M6
/// deliverable and inventing brand imagery would be a frozen-baseline change
/// without a CR. It paints the approved **warm grade** (+4 warmth, −6 saturation,
/// lifted blacks to `#17141A`) as an abstract field, and says what it is: the
/// same posture as the photo manager showing a moderation state honestly rather
/// than greying a cell (AP-13).
library;

import 'package:flutter/widgets.dart';

import '../surface.dart';
import '../tokens/colours.dart';
import '../tokens/space.dart';
import 'text.dart';

/// Media with the mandatory scrim beneath any overlaid content.
class FullBleedMedia extends StatelessWidget {
  const FullBleedMedia({
    required this.child,
    this.media,
    this.topChrome,
    super.key,
  });

  /// The image. Null draws [PlaceholderMedia].
  final Widget? media;

  /// Content overlaid on the lower third, over `scrim.text`.
  ///
  /// It is anchored to the bottom, so it must size itself — a `Spacer` or
  /// `Expanded` in here has no bounded height to expand into. Content that
  /// belongs at the top goes in [topChrome].
  final Widget child;

  /// Overlaid controls at the top, over `scrim.top` and inside the safe area:
  /// a back control, or the report-and-block control a profile carries at every
  /// scroll position.
  final Widget? topChrome;

  @override
  Widget build(BuildContext context) {
    final surface = SurfaceScope.of(context);

    return Stack(
      fit: StackFit.expand,
      children: [
        // radius 0, edge to edge. The default for media.
        media ?? const PlaceholderMedia(),

        // The scrim is not optional and not a parameter. Contrast over a user's
        // own photograph cannot be left to the photograph.
        DecoratedBox(
          decoration: BoxDecoration(gradient: Scrims.text(surface.brightness)),
        ),

        // `scrim.top` — the status area and any overlaid controls (§1.7). It is
        // what lets media run under the status bar without the clock becoming
        // dependent on the photograph behind it.
        const DecoratedBox(decoration: BoxDecoration(gradient: Scrims.top)),

        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: Padding(
            padding: const EdgeInsets.all(Layout.gutter),
            child: child,
          ),
        ),

        if (topChrome != null)
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            // The media runs under the status bar, so the chrome on top of it
            // has to inset itself — the screen's SafeArea deliberately did not.
            child: SafeArea(bottom: false, child: topChrome!),
          ),
      ],
    );
  }
}

/// A painted stand-in for photography, in the approved warm grade.
class PlaceholderMedia extends StatelessWidget {
  const PlaceholderMedia({this.label = true, super.key});

  /// Whether to say so on the surface. True everywhere a reviewer might
  /// otherwise read it as a design proposal.
  final bool label;

  /// Lifted blacks, per the grade. Not pure black — raw black would read as a
  /// failed image load.
  static const _liftedBlack = Color(0xFF17141A);

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      const DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color(0xFF3A2A2E),
              Color(0xFF59403A),
              Color(0xFF2A2026),
              _liftedBlack,
            ],
            stops: [0.0, 0.34, 0.72, 1.0],
          ),
        ),
      ),
      // A soft directional light so the field reads as a lit space rather than a
      // flat swatch — lighting is lever 5, and a gradient alone is not lighting.
      const DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(-0.3, -0.6),
            radius: 1.1,
            colors: [Color(0x22F0906E), Color(0x00F0906E)],
          ),
        ),
      ),
      if (label)
        Positioned(
          top: Space.s4,
          right: Space.s4,
          left: Space.s4,
          // A **review annotation, not product copy.** It does not scale with
          // the viewer's text setting, because at 200% a fixed-width dev label
          // overflowed its box and collided with the headline on a real device.
          // Pinning it is the right fix rather than widening the box: nothing
          // here is content a user needs to read larger.
          child: MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.noScaling),
            child: SurfaceScope(
              surface: const Surface(
                surfaceClass: SurfaceClass.gallery,
                brightness: Brightness.dark,
              ),
              child: const TwinninText.caption(
                'PLACEHOLDER — not an M6 deliverable',
                ink: InkLevel.lo,
                align: TextAlign.right,
              ),
            ),
          ),
        ),
    ],
  );
}
