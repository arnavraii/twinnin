/// Pills — the shape role for "anything interactive that floats".
///
/// Press feedback is M2-Motion §3.1: `motion.instant`, scale 0.975, light pool
/// brightens 6%, haptic light. Not an expanding ink circle.
///
/// **Rule 2 is enforced here, not trusted.** `accent.ember` fills exactly one
/// element per screen. [PillAccentScope] counts the filled pills mounted beneath
/// it and asserts in debug builds if a second one appears — the rule is
/// "checkable in review without a judgement call" (M3 §3), so it is also
/// checkable at runtime.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../depth.dart';
import '../surface.dart';
import '../tokens/colours.dart';
import '../tokens/motion.dart';
import '../tokens/shape.dart';
import '../tokens/typography.dart';
import 'hit_target.dart';
import '../tokens/space.dart';
import 'text.dart';

enum PillEmphasis {
  /// `accent.ember` filled. The screen's single most important action.
  filled,

  /// A hairline and ink. The default for everything else.
  outlined,

  /// Ink only, no edge. For a tertiary route that is still a real control, not a
  /// text link — §2.3 of M3-Screen-Designs rejects the text-link decline.
  quiet,
}

class Pill extends StatefulWidget {
  const Pill({
    required this.label,
    required this.onPressed,
    this.emphasis = PillEmphasis.outlined,
    this.expand = false,
    this.leading,
    super.key,
  });

  final String label;

  /// Null disables the control. The pill dims; it does not grey out into
  /// illegibility, and `ink.lo` remains the text floor.
  final VoidCallback? onPressed;

  final PillEmphasis emphasis;

  /// Full width. M3 §2.3: both actions on a consent surface are full-width and
  /// equally weighted.
  final bool expand;

  final Widget? leading;

  @override
  State<Pill> createState() => _PillState();
}

class _PillState extends State<Pill> {
  bool _pressed = false;

  bool get _enabled => widget.onPressed != null;

  /// Captured in [initState], released in [dispose].
  ///
  /// Looking an ancestor up in `dispose()` is unsafe — by then the element tree
  /// is no longer stable — so the counter is held directly rather than found
  /// again on the way out.
  AccentFill? _accents;

  @override
  void initState() {
    super.initState();
    if (widget.emphasis == PillEmphasis.filled) {
      _accents = PillAccentScope.registerAccentFill(context);
    }
  }

  @override
  void dispose() {
    _accents?.value--;
    super.dispose();
  }

  void _setPressed(bool value) {
    if (!_enabled || value == _pressed) return;
    if (value) HapticFeedback.lightImpact();
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final surface = SurfaceScope.of(context);
    final motion = MotionPolicy.of(context);
    final filled = widget.emphasis == PillEmphasis.filled;

    final background = filled
        ? surface.action
        : widget.emphasis == PillEmphasis.outlined
        ? Depth.d3.groundOn(surface)
        : null;

    final ink = filled
        ? InkLevel.hi
        : widget.emphasis == PillEmphasis.quiet
        ? InkLevel.mid
        : InkLevel.hi;

    Widget content = Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: Space.s6,
        vertical: Space.s3,
      ),
      child: Row(
        mainAxisSize: widget.expand ? MainAxisSize.max : MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (widget.leading != null) ...[
            widget.leading!,
            const SizedBox(width: Space.s1),
          ],
          // fr-CA may step a label down one size; it may never truncate. So the
          // label wraps rather than ellipsing, and the pill grows.
          Flexible(
            child: filled
                ? _OnAccentLabel(widget.label, surface: surface)
                : TwinninText.label(
                    widget.label,
                    ink: _enabled ? ink : InkLevel.lo,
                    align: TextAlign.center,
                  ),
          ),
        ],
      ),
    );

    content = Container(
      constraints: const BoxConstraints(minHeight: Layout.touchTarget),
      alignment: Alignment.center,
      // `StadiumBorder`, not a border radius computed from the minimum height.
      //
      // M2-Design-Tokens §4 defines the pill role as `height / 2`, and a fixed
      // 22pt radius only satisfies that while the pill happens to be 44pt tall.
      // A taller pill — one stretched by the row it sits in — rendered as a
      // rounded rectangle, which is precisely the shape §4 forbids. A stadium
      // is the rule expressed as a shape, so it cannot drift.
      // CR-065 app-wide: on a dark surface the filled pill is the brand's METALLIC GOLD and the outlined pill a thin
      // gold edge on charcoal — the same treatment as the Welcome screen's buttons.
      decoration: ShapeDecoration(
        color: filled && surface.isDark ? null : background,
        gradient: filled && surface.isDark ? BrandGold.buttonGradient : null,
        shape: widget.emphasis == PillEmphasis.outlined
            ? StadiumBorder(
                side: BorderSide(
                  color: surface.isDark ? BrandGold.edge : surface.hairline,
                ),
              )
            : Shapes.pillBorder,
        shadows: filled || widget.emphasis == PillEmphasis.outlined
            ? Depth.d3.shadowOn(surface)
            : null,
      ),
      child: content,
    );

    // Press: scale 0.975 with a 6% light lift. Opacity and transform only
    // (§2.3) — never layout.
    content = AnimatedScale(
      scale: _pressed ? 0.975 : 1.0,
      duration: motion.duration(MotionDuration.instant),
      curve: motion.curve(Easings.standard),
      child: AnimatedOpacity(
        opacity: _enabled ? (_pressed ? 1.0 : 0.94) : 0.5,
        duration: motion.duration(MotionDuration.instant, isMovement: false),
        child: content,
      ),
    );

    return Semantics(
      button: true,
      enabled: _enabled,
      label: widget.label,
      // THE LABEL IS THE WHOLE ANNOUNCEMENT. Without this the visible text below added the
      // same words again, and a screen reader said every button twice (found M9-B.1).
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => _setPressed(true),
        onTapUp: (_) => _setPressed(false),
        onTapCancel: () => _setPressed(false),
        onTap: widget.onPressed,
        // CR-031. The painted stadium stays at Layout.touchTarget; the box
        // the gesture and the semantics node describe is Layout.hitTarget.
        child: widget.expand
            ? SizedBox(
                width: double.infinity,
                child: HitTarget(child: content),
              )
            : HitTarget(child: content),
      ),
    );
  }
}

/// A label sitting on an `accent.ember` fill. `ground.0` dark is the ink that
/// carries on ember at every size, which is why the accent-text size rule does
/// not apply here.
class _OnAccentLabel extends StatelessWidget {
  const _OnAccentLabel(this.label, {required this.surface});

  final String label;
  final Surface surface;

  @override
  Widget build(BuildContext context) => surface.isDark
      ? Text(
          label,
          textAlign: TextAlign.center,
          style: TypeScale.label.copyWith(
            color: BrandGold.onGold,
            fontWeight: FontWeight.w600,
          ),
        )
      : SurfaceScope(
          // The ember fill is a mid-dark warm orange in both modes, so the ink on it is
          // the light-mode `ink.hi` in both modes too. Flipping the scope's brightness
          // is how that reaches TwinninText without a colour override.
          surface: Surface(
            surfaceClass: surface.surfaceClass,
            brightness: Brightness.light,
          ),
          child: TwinninText.label(label, align: TextAlign.center),
        );
}

/// Counts `accent.ember` fills in its subtree.
///
/// Wrapped around a screen's body, it turns M3 rule 2 from a review convention
/// into an assertion. It is debug-only: in release it is an inherited widget
/// that does nothing, because a late-breaking second fill should not crash a
/// user's session over a design rule.
class PillAccentScope extends InheritedWidget {
  PillAccentScope({required super.child, this.screenName, super.key});

  final String? screenName;

  final AccentFill _count = AccentFill();

  /// Registers one accent fill and returns the counter to release on dispose,
  /// or null when there is nothing to count against.
  ///
  /// Public, because [Pill] is not the only thing that can carry an ember fill.
  /// Any widget that fills with `accent.ember` registers here, or rule 2 is
  /// enforced only for the component that happened to be written first — which
  /// is how a toggle and a primary action ended up ember-filled on the same
  /// preferences screen before this was opened up.
  ///
  /// The complaint is raised **after** the frame, not during `initState`.
  /// Throwing mid-build would leave the element tree half-constructed and bury
  /// the design complaint under framework errors about it — which is how a
  /// useful assertion becomes an unreadable stack trace.
  static AccentFill? registerAccentFill(BuildContext context) {
    if (!kDebugMode) return null;
    final scope = context.getInheritedWidgetOfExactType<PillAccentScope>();
    if (scope == null) return null;

    scope._count.value++;
    if (scope._count.value > 1 && !scope._count.reported) {
      scope._count.reported = true;
      final count = scope._count.value;
      final name = scope.screenName ?? 'This screen';
      WidgetsBinding.instance.addPostFrameCallback((_) {
        FlutterError.reportError(
          FlutterErrorDetails(
            exception: StateError(
              'M3-Surface-Luminance-Strategy rule 2: one accent-filled element '
              'per screen, maximum. $name mounted $count. A screen with two '
              'ember fills has no primary action.',
            ),
            library: 'twinnin design system',
            context: ErrorDescription('checking the accent-fill budget'),
          ),
        );
      });
    }
    return scope._count;
  }

  @override
  bool updateShouldNotify(PillAccentScope oldWidget) => false;
}

/// A live count of the accent fills in one scope. Held by the widget that
/// registered, and released on dispose.
class AccentFill {
  int value = 0;

  /// Reported once per scope. A screen that mounts three fills has one problem,
  /// not two, and three copies of the same complaint hide the rest of the log.
  bool reported = false;
}
