/// PB-09 Preferences — M3 board `C6-Preferences`. Class C Workshop.
///
/// §2.5: one surface with the decisions on it, `space.6` between groups. No
/// nested settings pages, no accordion.
///
/// This screen carries the **D-M5-10 "hide my distance entirely"** control,
/// decided at M6. The note beneath it is load-bearing rather than reassurance:
/// it states that hiding costs no reach. A privacy control whose cost is unclear
/// is one people switch off, and the implementation genuinely has no cost — the
/// distance filter runs server-side on a band the viewer never receives.
///
/// The age floor is not adjustable below 18. The control's range starts there,
/// and the server refuses a lower value rather than clamping it.
library;

import '../shared/action_failure.dart';
import 'package:flutter/widgets.dart';

import '../../design/tokens/colours.dart';
import '../../design/components/back.dart';
import '../../design/components/hit_target.dart';
import '../../design/components/pill.dart';
import '../../design/components/screen.dart';
import '../../design/components/text.dart';
import '../../design/surface.dart';
import '../../design/theme.dart';
import '../../design/tokens/shape.dart';
import '../../design/tokens/space.dart';
import '../../domain/discovery.dart';
import '../../l10n/app_localizations.dart';

class PreferencesScreen extends StatefulWidget {
  const PreferencesScreen({
    required this.initial,
    required this.onSave,
    required this.onBack,
    this.busy = false,
    this.failure,
    super.key,
  });

  final DiscoveryPreferences initial;
  final void Function(DiscoveryPreferences prefs) onSave;
  final VoidCallback onBack;
  final bool busy;

  /// The last save's failure, in the reader's language; null when there is none (rule 5).
  final String? failure;

  @override
  State<PreferencesScreen> createState() => _PreferencesScreenState();
}

class _PreferencesScreenState extends State<PreferencesScreen> {
  late DiscoveryPreferences _prefs = widget.initial;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);

    return TwinninScreen(
      surfaceClass: SurfaceClass.workshop,
      chrome: BackChrome(onBack: widget.onBack),
      padBottomAction: false,
      bottomAction: ActionWithFailure(
        failure: widget.failure,
        action: PillAccentScope(
          screenName: 'PB-09 Preferences',
          child: ContentColumn(
            child: Padding(
              padding: const EdgeInsets.only(bottom: Space.s4),
              child: Pill(
                label: l10n.prefsSave,
                onPressed: widget.busy ? null : () => widget.onSave(_prefs),
                emphasis: PillEmphasis.filled,
                expand: true,
              ),
            ),
          ),
        ),
      ),
      child: ContentColumn(
        child: ListView(
          children: [
            const SizedBox(height: Space.s4),
            TwinninText.displayL(l10n.prefsTitle),
            const SizedBox(height: Space.s8),

            _Group(
              label: l10n.prefsAgeRange,
              value: '${_prefs.ageMin} – ${_prefs.ageMax}',
              child: _RangeRow(
                min: _prefs.ageMin,
                max: _prefs.ageMax,
                // The floor is 18 and the control cannot express less.
                floor: 18,
                ceiling: 99,
                onChanged: (lo, hi) => setState(
                  () => _prefs = _prefs.copyWith(ageMin: lo, ageMax: hi),
                ),
              ),
            ),

            const SizedBox(height: Space.s6),

            _Group(
              label: l10n.prefsDistance,
              value: l10n.prefsDistanceValue(_prefs.maxDistanceKm),
              child: _StepRow(
                value: _prefs.maxDistanceKm,
                floor: 1,
                ceiling: 500,
                step: 5,
                onChanged: (v) =>
                    setState(() => _prefs = _prefs.copyWith(maxDistanceKm: v)),
              ),
            ),

            const SizedBox(height: Space.s6),
            _HideDistance(
              value: _prefs.hideDistance,
              onChanged: (v) =>
                  setState(() => _prefs = _prefs.copyWith(hideDistance: v)),
            ),

            const SizedBox(height: Space.s10),
          ],
        ),
      ),
    );
  }
}

/// A labelled group. A small uppercase label, the current value at title scale,
/// then the control — the same label/value rhythm the consent surface uses, and
/// not a Material `ListTile` with a trailing widget.
class _Group extends StatelessWidget {
  const _Group({required this.label, required this.value, required this.child});

  final String label;
  final String value;
  final Widget child;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      TwinninText.caption(label.toUpperCase(), ink: InkLevel.lo),
      const SizedBox(height: Space.s2),
      TwinninText.title(value),
      const SizedBox(height: Space.s3),
      child,
    ],
  );
}

class _RangeRow extends StatelessWidget {
  const _RangeRow({
    required this.min,
    required this.max,
    required this.floor,
    required this.ceiling,
    required this.onChanged,
  });

  final int min;
  final int max;
  final int floor;
  final int ceiling;
  final void Function(int lo, int hi) onChanged;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: _StepRow(
          value: min,
          floor: floor,
          ceiling: max,
          step: 1,
          onChanged: (v) => onChanged(v, max),
        ),
      ),
      const SizedBox(width: Space.s3),
      Expanded(
        child: _StepRow(
          value: max,
          floor: min,
          ceiling: ceiling,
          step: 1,
          onChanged: (v) => onChanged(min, v),
        ),
      ),
    ],
  );
}

/// A stepper built from two pills.
///
/// Not a Material `Slider`: a slider is a pointer affordance that is imprecise
/// under a thumb and unusable with a screen reader without extra work, and the
/// values here are discrete. Each end disables at its bound rather than
/// silently refusing.
class _StepRow extends StatelessWidget {
  const _StepRow({
    required this.value,
    required this.floor,
    required this.ceiling,
    required this.step,
    required this.onChanged,
  });

  final int value;
  final int floor;
  final int ceiling;
  final int step;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final surface = SurfaceScope.of(context);

    // CR-031. The painted plane stays 44pt; the two step buttons sit in a 48pt
    // box **above** it rather than inside it. A child cannot exceed a parent
    // that fixes its height, which is why wrapping the buttons alone left them
    // 48 wide and still 44 tall — the first attempt at this did exactly that.
    return SizedBox(
      height: Layout.hitTarget,
      child: Stack(
        children: [
          Positioned.fill(
            child: Center(
              child: Container(
                height: Layout.touchTarget,
                decoration: BoxDecoration(
                  color: surface.raised,
                  borderRadius: Shapes.pill(Layout.touchTarget),
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _StepButton(
                  label: '−',
                  onPressed: value > floor
                      ? () => onChanged((value - step).clamp(floor, ceiling))
                      : null,
                ),
                TwinninText.label('$value'),
                _StepButton(
                  label: '+',
                  onPressed: value < ceiling
                      ? () => onChanged((value + step).clamp(floor, ceiling))
                      : null,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StepButton extends StatelessWidget {
  const _StepButton({required this.label, required this.onPressed});

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    enabled: onPressed != null,
    label: label,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onPressed,
      // CR-031: 44pt glyph plane, 48pt hit and semantic box.
      child: HitTarget(
        child: SizedBox(
          width: Layout.touchTarget,
          height: Layout.touchTarget,
          child: Center(
            child: TwinninText.title(
              label,
              ink: onPressed == null ? InkLevel.lo : InkLevel.hi,
            ),
          ),
        ),
      ),
    ),
  );
}

/// D-M5-10. A pill toggle plus the note that makes it usable.
class _HideDistance extends StatelessWidget {
  const _HideDistance({required this.value, required this.onChanged});

  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final surface = SurfaceScope.of(context);

    return Semantics(
      toggled: value,
      label: l10n.prefsHideDistance,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => onChanged(!value),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: TwinninText.title(l10n.prefsHideDistance)),
                const SizedBox(width: Space.s3),
                _Switch(value: value),
              ],
            ),
            const SizedBox(height: Space.s2),
            // The sentence that keeps this control from being avoided.
            TwinninText.body(l10n.prefsHideDistanceNote, ink: InkLevel.mid),
            const SizedBox(height: Space.s3),
            Container(height: 1, color: surface.hairline),
          ],
        ),
      ),
    );
  }
}

/// A pill-shaped toggle. State is carried by **position and fill**, not colour
/// alone — the knob moves and the track changes ground, so it reads without
/// colour perception.
///
/// It deliberately does **not** fill with `accent.ember`. M3 rule 2 allows one
/// accent-filled element per screen, and on this screen that element is Save.
/// An ember toggle beside an ember button is the "no primary action" failure the
/// rule names — and it is what this screen rendered before the fill was changed
/// to ink.
class _Switch extends StatelessWidget {
  const _Switch({required this.value});

  final bool value;

  @override
  Widget build(BuildContext context) {
    final surface = SurfaceScope.of(context);

    return Container(
      width: 52,
      height: 32,
      padding: const EdgeInsets.all(3),
      alignment: value ? Alignment.centerRight : Alignment.centerLeft,
      // CR-065 app-wide: on dark, ON is a gold knob on a gold-tinted track with a gold edge; OFF is charcoal with a
      // grey knob. Position, edge and knob all change — never colour alone — and the track is a tint, not a fill.
      decoration: BoxDecoration(
        color: value
            ? (surface.isDark
                  ? BrandGold.mid.withValues(alpha: 0.28)
                  : surface.inkMid)
            : surface.raised,
        borderRadius: Shapes.pill(32),
        border: Border.all(
          color: value && surface.isDark ? BrandGold.mid : surface.hairline,
        ),
      ),
      child: Container(
        width: 26,
        height: 26,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: value
              ? (surface.isDark ? BrandGold.light : surface.ground)
              : surface.inkLo,
        ),
      ),
    );
  }
}
