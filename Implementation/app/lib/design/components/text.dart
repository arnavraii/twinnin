/// Text, with the Dynamic Type contract applied.
///
/// Screens use these rather than a bare `Text` with a style from [TypeScale],
/// because two of M2's typography rules are behavioural and cannot live in a
/// static `TextStyle`:
///
/// * Display steps down to `title` metrics beyond 150% rather than wrapping a
///   44pt serif to five lines.
/// * `type.caption` never scales below its 11.5pt floor.
///
/// [DynamicType.resolve] holds both; these widgets are what call it.
library;

import 'package:flutter/widgets.dart';

import '../surface.dart';
import '../tokens/typography.dart';

enum InkLevel { hi, mid, lo, action }

class TwinninText extends StatelessWidget {
  const TwinninText(
    this.data, {
    required this.style,
    this.ink = InkLevel.hi,
    this.isDisplay = false,
    this.align,
    this.maxLines,
    super.key,
  }) : _scale = _Scale.none;

  /// Screen headlines — Fraunces. Carries the step-down behaviour.
  const TwinninText.displayL(
    this.data, {
    this.ink = InkLevel.hi,
    this.align,
    this.maxLines,
    super.key,
  }) : style = null,
       isDisplay = true,
       _scale = _Scale.displayL;

  /// Game prompt, severity 2/3 interstitial headline.
  const TwinninText.displayM(
    this.data, {
    this.ink = InkLevel.hi,
    this.align,
    this.maxLines,
    super.key,
  }) : style = null,
       isDisplay = true,
       _scale = _Scale.displayM;

  /// Section titles, names — Instrument Sans 600.
  const TwinninText.title(
    this.data, {
    this.ink = InkLevel.hi,
    this.align,
    this.maxLines,
    super.key,
  }) : style = null,
       isDisplay = false,
       _scale = _Scale.title;

  /// Primary reading, chat.
  const TwinninText.bodyL(
    this.data, {
    this.ink = InkLevel.hi,
    this.align,
    this.maxLines,
    super.key,
  }) : style = null,
       isDisplay = false,
       _scale = _Scale.bodyL;

  const TwinninText.body(
    this.data, {
    this.ink = InkLevel.mid,
    this.align,
    this.maxLines,
    super.key,
  }) : style = null,
       isDisplay = false,
       _scale = _Scale.body;

  const TwinninText.label(
    this.data, {
    this.ink = InkLevel.hi,
    this.align,
    this.maxLines,
    super.key,
  }) : style = null,
       isDisplay = false,
       _scale = _Scale.label;

  /// Metadata. The floor — nothing smaller.
  const TwinninText.caption(
    this.data, {
    this.ink = InkLevel.lo,
    this.align,
    this.maxLines,
    super.key,
  }) : style = null,
       isDisplay = false,
       _scale = _Scale.caption;

  final String data;
  final TextStyle? style;
  final InkLevel ink;
  final bool isDisplay;
  final TextAlign? align;
  final int? maxLines;
  final _Scale _scale;

  @override
  Widget build(BuildContext context) {
    final surface = SurfaceScope.of(context);
    final base = style ?? _scale.style;

    // `accent.ember` carries text only at >= 24pt; below that the token is
    // `accent.ember.text`. Surface.actionText is already the correct one per mode,
    // and the large sizes are display sizes, so routing every accent-coloured
    // string through it is both correct and the simplest rule to review.
    final colour = switch (ink) {
      InkLevel.hi => surface.inkHi,
      InkLevel.mid => surface.inkMid,
      InkLevel.lo => surface.inkLo,
      InkLevel.action =>
        (base.fontSize ?? 0) >= 24 ? surface.action : surface.actionText,
    };

    return Text(
      data,
      textAlign: align,
      maxLines: maxLines,
      // **`noScaling`, because the size is already scaled.**
      //
      // `DynamicType.resolve` applies the viewer's scale itself — it has to, in
      // order to implement the display step-down and the caption floor, neither
      // of which a plain multiplier can express. Leaving `Text` to scale as
      // well multiplied the two: at a 200% setting the headline rendered at
      // 400%, which looked plausible in a golden and was obvious the moment it
      // ran on a device.
      textScaler: TextScaler.noScaling,
      // Never truncate a label in fr-CA (M2-Accessibility §3); where a line must
      // be bounded the design steps the size down instead. So no ellipsis
      // default: a caller that genuinely needs one asks for it explicitly.
      style: DynamicType.resolve(
        base.copyWith(color: colour),
        scaler: MediaQuery.textScalerOf(context),
        isDisplay: isDisplay,
      ),
    );
  }
}

enum _Scale {
  displayL,
  displayM,
  title,
  bodyL,
  body,
  label,
  caption,
  none;

  TextStyle get style => switch (this) {
    _Scale.displayL => TypeScale.displayL,
    _Scale.displayM => TypeScale.displayM,
    _Scale.title => TypeScale.title,
    _Scale.bodyL => TypeScale.bodyL,
    _Scale.body => TypeScale.body,
    _Scale.label => TypeScale.label,
    _Scale.caption => TypeScale.caption,
    _Scale.none => TypeScale.body,
  };
}
