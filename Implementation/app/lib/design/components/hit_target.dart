/// The gap between what a control looks like and what it answers to.
///
/// CR-031. An Android device run measured every primary control at **44.2 dp**
/// against Android's **48 dp** minimum. 44 pt is the iOS figure and is correct
/// there; both platforms ship (rule 72), so a minimum that satisfies one and
/// fails the other is not a minimum.
///
/// The resolution separates two things that had been one number, rather than
/// raising the one:
///
/// * `Layout.touchTarget` (44) stays the **visual** minimum from
///   `M2-Design-Tokens.md` §9. **No approved composition changes and no frozen
///   baseline moves** — a 44 pt pill still paints as a 44 pt pill.
/// * `Layout.hitTarget` (48) is the **hit and semantic** minimum. This widget
///   is how a control reaches it: it grows the box that receives the gesture
///   and that the semantics tree reports, and leaves the painting alone.
///
/// It belongs **inside** the control's `Semantics` and `GestureDetector`, so
/// that the enlarged box is what both of them describe. A generous hit area
/// under a small semantic node would pass a widget-size check and still fail on
/// a device, which is the exact shape of the defect CR-031 records.
///
/// This is a design-system primitive, not a generic container: it adds no
/// ground, no shape and no padding of its own, so it cannot flatten a distinct
/// approved composition (rule 71).
library;

import 'package:flutter/widgets.dart';

import '../tokens/space.dart';

class HitTarget extends StatelessWidget {
  const HitTarget({required this.child, this.minimum, super.key});

  final Widget child;

  /// Defaults to [Layout.hitTarget]. Overridable only so a control that is
  /// genuinely larger can state its own floor; it is never lowered below the
  /// accessibility minimum in product code, and `hit_target_test.dart` measures
  /// the rendered result rather than trusting the argument.
  final double? minimum;

  @override
  Widget build(BuildContext context) {
    final m = minimum ?? Layout.hitTarget;
    return ConstrainedBox(
      constraints: BoxConstraints(minWidth: m, minHeight: m),
      // The factors are what make this safe in a Column: without them Center
      // expands to the incoming constraints, which are unbounded vertically, and
      // the control would swallow the screen. With them it sizes to the child
      // and the ConstrainedBox raises that to the minimum.
      child: Center(widthFactor: 1.0, heightFactor: 1.0, child: child),
    );
  }
}
