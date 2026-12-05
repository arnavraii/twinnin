/// M2-Design-Tokens §4 — shape. **Three shape roles. There is no general-purpose card.**
///
/// This is the load-bearing anti-boxes rule (D-M2-08). The forbidden shape is
/// explicitly a 12pt-radius rectangle with a 1pt border used to group unrelated
/// content; if content needs grouping, the devices are light, proximity or a
/// single hairline where a real edge exists.
library;

import 'package:flutter/painting.dart';

abstract final class Radii {
  /// Only where the content *is* a discrete physical thing. §4 permits exactly
  /// four: a playing card, a venue, a date plan, a message bubble.
  static const object = 20.0;

  /// Sheets — top corners only.
  static const sheet = 28.0;

  /// Media deliberately inset, e.g. a photo thumbnail in a list. The one place
  /// media gets a radius.
  static const mediaInset = 12.0;
}

/// The three roles, named so a review can check which one a widget claimed.
enum ShapeRole {
  /// Photography, game stages, anything reaching a screen edge. The default for
  /// media.
  bleed,

  /// Anything interactive that floats: buttons, chips, toggles.
  pill,

  /// A discrete physical object. See [Radii.object] for what qualifies.
  object,
}

abstract final class Shapes {
  static const bleed = BorderRadius.zero;

  /// `height / 2` — resolved from the measured height, never guessed.
  static BorderRadius pill(double height) =>
      BorderRadius.all(Radius.circular(height / 2));

  /// A pill whose height is not yet known. `StadiumBorder` is the same rule
  /// expressed as a shape rather than a radius.
  static const pillBorder = StadiumBorder();

  static const object = BorderRadius.all(Radius.circular(Radii.object));

  static const sheet = BorderRadius.vertical(top: Radius.circular(Radii.sheet));

  static const mediaInset = BorderRadius.all(Radius.circular(Radii.mediaInset));

  /// Message bubbles: 20/20/20/4, so the tail indicates the speaker without a
  /// pointer graphic (§4).
  static BorderRadius bubble({required bool isMine}) => BorderRadius.only(
    topLeft: const Radius.circular(Radii.object),
    topRight: const Radius.circular(Radii.object),
    bottomLeft: Radius.circular(isMine ? Radii.object : 4),
    bottomRight: Radius.circular(isMine ? 4 : Radii.object),
  );
}

/// M2-Design-Tokens §6 — iconography.
abstract final class IconSpec {
  static const grid = 24.0;
  static const strokeWidth = 1.5;

  static const inline = 20.0;
  static const standard = 24.0;
  static const prominent = 32.0;
}
