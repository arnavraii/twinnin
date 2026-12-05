/// M2-Design-Tokens §2 — grid and spacing. 4pt base, named steps only.
///
/// No arbitrary values. A layout that needs 14pt needs a design decision, not a
/// literal.
library;

abstract final class Space {
  /// Icon-to-label.
  static const s1 = 4.0;

  /// Within a group.
  static const s2 = 8.0;

  /// Related elements.
  static const s3 = 12.0;

  /// **Screen gutter**, standard separation.
  static const s4 = 16.0;

  /// Comfortable separation.
  static const s5 = 20.0;

  /// Between groups.
  static const s6 = 24.0;

  /// Section break.
  static const s8 = 32.0;

  /// Major break.
  static const s10 = 40.0;

  /// Above a primary action.
  static const s14 = 56.0;

  /// Display headline breathing room.
  static const s18 = 72.0;
}

abstract final class Layout {
  /// The 390pt base the type scale and content width are specified against.
  static const baseWidth = 390.0;

  /// 16pt side gutter.
  static const gutter = Space.s4;

  /// Content width at the base width. Wider viewports do not widen the column —
  /// mobile is the shipping product (CLAUDE.md rule 72) and a 1200pt reading line
  /// would be a desktop affordance driving a mobile decision.
  static const contentWidth = 358.0;

  /// The bottom action area reserves this plus the safe-area inset.
  static const actionArea = Space.s14;

  /// Minimum **visual** touch target (M2-Design-Tokens §9). The icon inside it
  /// may be smaller. This is the approved baseline figure and does not move.
  static const touchTarget = 44.0;

  /// Minimum **hit and semantic** target (CR-031).
  ///
  /// 44 is the iOS Human Interface Guidelines figure and is correct there.
  /// Android requires **48 dp**, and an Android device run measured every
  /// primary control at 44.2 dp. Both platforms ship (rule 72), so a minimum
  /// that satisfies one and fails the other is not a minimum.
  ///
  /// These are deliberately two numbers rather than one raised number: the
  /// painted object stays at [touchTarget], so no approved composition changes
  /// and no frozen baseline moves. What a finger and a screen reader address is
  /// [hitTarget]. 48 satisfies Android and also satisfies iOS, where 44 is a
  /// minimum rather than a maximum.
  static const hitTarget = 48.0;
}
