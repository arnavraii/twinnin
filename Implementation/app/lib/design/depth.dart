/// M2-Design-Tokens §5 — elevation and material.
///
/// **Depth is light falloff, never a drop shadow** in dark mode (CLAUDE.md rule 22).
/// In daylight, depth 2 and 3 *do* add a soft warm shadow, because on a light ground
/// shadow is the honest depth cue. Both halves of that are here so no screen has to
/// decide.
library;

import 'package:flutter/widgets.dart';

import 'surface.dart';
import 'tokens/colours.dart';

enum Depth {
  /// Behind everything. Theatre floor.
  d0,

  /// The app surface.
  d1,

  /// A lit plane.
  d2,

  /// Floating.
  d3,
}

/// Where translucency is permitted. Used in exactly **three** places; everywhere
/// else is opaque.
///
/// **Never translucent:** anything carrying body text over photography, any consent
/// surface, any blocking interstitial. Translucency makes contrast
/// content-dependent, and a consent notice whose legibility depends on the photo
/// behind it is not a consent notice.
enum Material3Use {
  /// blur 24, saturate 1.35, ground.3 at 72%.
  inGameChatDrawer,

  /// blur 32, saturate 1.2, ground.2 at 78%.
  sheetOverLiveSession,

  /// blur 16, saturate 1.1, ground.0 at 40%, **plus** scrim.top.
  controlsOnFullBleedMedia,
}

extension DepthRendering on Depth {
  /// The ground this depth sits on.
  Color groundOn(Surface surface) => switch (this) {
    Depth.d0 => Grounds.ground0.of(surface.brightness),
    Depth.d1 => surface.ground,
    Depth.d2 => surface.raised,
    Depth.d3 => surface.floating,
  };

  /// §5.1 — the daylight shadow. Returns null in dark mode by design, not by
  /// omission: a drop shadow on a dark UI surface is prohibited.
  List<BoxShadow>? shadowOn(Surface surface) {
    if (surface.isDark) return null;
    if (this == Depth.d0 || this == Depth.d1) return null;
    return const [
      BoxShadow(
        color: Color(0x1A5A4A3A), // #5A4A3A at 10%
        offset: Offset(0, 6),
        blurRadius: 20,
      ),
    ];
  }

  /// `depth.3` carries a hairline in dark mode — `ink.faint` at 8% — which is the
  /// dark-mode substitute for the shadow above.
  Border? hairlineOn(Surface surface) {
    if (this != Depth.d3 || !surface.isDark) return null;
    return Border.all(
      color: surface.hairline.withValues(alpha: 0.08),
      width: 1,
    );
  }

  /// `depth.2` adds `scrim.stage` at 8% over its ground — a lit plane rather than
  /// a lighter box.
  Gradient? litOn(Surface surface, {IntensityLight? level}) {
    if (this != Depth.d2) return null;
    final hue = (level ?? IntensityLight.icebreaker).hue;
    return RadialGradient(
      center: Alignment.topCenter,
      radius: 1.1,
      colors: [hue.withValues(alpha: 0.08), hue.withValues(alpha: 0.0)],
    );
  }
}
