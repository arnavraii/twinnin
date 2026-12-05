/// M2-Design-Tokens §3 — typography. 390pt base.
///
/// Both families are variable, so `opsz` and `wght` are set as real font
/// variations rather than approximated by picking a static cut. That matters for
/// Fraunces specifically: §3.1 chose it *because* optical sizing keeps large
/// display tight, and a static instance would throw that away.
library;

import 'package:flutter/widgets.dart';

abstract final class Families {
  /// Display. Variable: `opsz`, `SOFT`, `WONK`, `wght`.
  static const display = 'Fraunces';

  /// The Welcome headline (owner spec, 2026-12-02: Playfair Display preferred). Fraunces until Playfair Display is
  /// bundled; the headline reads only this constant, so the swap is one line.
  static const headline = display;

  /// Text and numerals. Variable: `wdth`, `wght`.
  static const text = 'InstrumentSans';
}

/// §3.2 — the scale.
///
/// Tracking (§3.3) is specified as a percentage of the size, so it is computed
/// rather than written as a literal: display −1.5%, text 0, caption +1%.
abstract final class TypeScale {
  static TextStyle _display({
    required double size,
    required double height,
    required double opsz,
    required double weight,
  }) => TextStyle(
    fontFamily: Families.display,
    fontSize: size,
    height: height / size,
    letterSpacing: size * -0.015,
    fontVariations: [
      FontVariation('opsz', opsz),
      FontVariation('wght', weight),
    ],
  );

  static TextStyle _text({
    required double size,
    required double height,
    required double weight,
    double trackingRatio = 0,
    bool tabularNumerals = false,
  }) => TextStyle(
    fontFamily: Families.text,
    fontSize: size,
    height: height / size,
    letterSpacing: size * trackingRatio,
    fontVariations: [FontVariation('wght', weight)],
    fontFeatures: tabularNumerals ? const [FontFeature.tabularFigures()] : null,
  );

  /// Chemistry score, match celebration.
  static final displayXl = _display(
    size: 44,
    height: 48,
    opsz: 72,
    weight: 600,
  );

  /// Screen headlines.
  static final displayL = _display(size: 34, height: 38, opsz: 48, weight: 600);

  /// Game prompt. Carries a per-game character budget set from the fr-CA length.
  static final displayM = _display(size: 27, height: 32, opsz: 36, weight: 500);

  /// Section titles, names.
  static final title = _text(size: 21, height: 26, weight: 600);

  /// Primary reading, chat.
  static final bodyL = _text(size: 17, height: 25, weight: 400);

  /// Standard.
  static final body = _text(size: 15, height: 22, weight: 400);

  /// Buttons, chips, tabs.
  static final label = _text(size: 13, height: 18, weight: 500);

  /// Metadata. **Floor — nothing smaller, and it never scales below it.**
  static final caption = _text(
    size: 11.5,
    height: 16,
    weight: 500,
    trackingRatio: 0.01,
  );

  /// Scores, timers, counts. Tabular so values do not jitter (§3.1).
  static final numeral = _text(
    size: 15,
    height: 22,
    weight: 500,
    tabularNumerals: true,
  );

  /// The smallest size any text may be rendered at, before or after scaling.
  static const captionFloor = 11.5;
}

/// §3.3 — Dynamic Type to 200%.
///
/// Two behaviours the platform will not give us for free:
///
/// * **Display steps down to `title` metrics beyond 150%** rather than wrapping a
///   44pt serif headline to five lines. The headline stays a headline; it stops
///   being a display headline.
/// * **`caption` never scales below its floor.** It only ever scales up.
///
/// Both are applied at the point of use through [resolve], so a caller cannot
/// forget: the theme's text styles are the raw scale, and widgets ask for the
/// resolved one.
abstract final class DynamicType {
  static const displayStepDownAt = 1.5;
  static const maxScale = 2.0;

  static TextStyle resolve(
    TextStyle style, {
    required TextScaler scaler,
    bool isDisplay = false,
  }) {
    final size = style.fontSize ?? TypeScale.body.fontSize!;
    final scaled = scaler.scale(size).clamp(size, size * maxScale);

    if (isDisplay && scaled > size * displayStepDownAt) {
      // Step down to title metrics: Instrument Sans at the title size, scaled.
      final titleSize = TypeScale.title.fontSize!;
      return TypeScale.title.copyWith(
        fontSize: scaler
            .scale(titleSize)
            .clamp(titleSize, titleSize * maxScale),
        color: style.color,
      );
    }

    return style.copyWith(
      fontSize: scaled < TypeScale.captionFloor
          ? TypeScale.captionFloor
          : scaled,
      letterSpacing: style.letterSpacing == null
          ? null
          : style.letterSpacing! / size * scaled,
    );
  }
}
