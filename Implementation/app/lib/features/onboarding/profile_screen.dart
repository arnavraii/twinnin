/// PB — "About you". The profile another person will be shown.
///
/// Name, a line about yourself, and how you describe your gender. **Not your
/// date of birth**: that is age eligibility's input, with its own screen and its
/// own audit trail, and putting it behind a cosmetic edit would make an
/// eligibility input look like a preference.
///
/// **F1 and F6 are applied; F2 is rejected** (rule 20). Gender identity is a
/// broad list with a self-describe option, and trans visibility is **never**
/// folded under it — that was considered and refused at M1, and this screen
/// does not quietly reintroduce it by adding an option to the list.
///
/// The hidden matching category (M0 10.1) is derived **server-side** and is
/// never sent from here, because a client that could set it could also read its
/// own, and it is never shown to anybody including its owner.
library;

import 'package:flutter/material.dart' show Icons;
import 'package:flutter/services.dart' show LengthLimitingTextInputFormatter;
import 'package:flutter/gestures.dart' show kTouchSlop;
import 'package:flutter/widgets.dart';

import '../../design/components/brand_gold.dart';
import '../../design/components/brand_step.dart';
import '../shared/action_failure.dart';
import '../../design/tokens/colours.dart';
import '../../design/tokens/motion.dart';
import '../../design/tokens/space.dart';
import '../../design/tokens/typography.dart';
import '../../l10n/app_localizations.dart';

/// The broad identity options settled at M0 (decision D-a). The wire values are
/// the server's allow-list; the labels are localized.
const genderIdentities = <String>[
  'woman',
  'man',
  'non_binary',
  'agender',
  'genderfluid',
  'two_spirit',
  'self_describe',
  'prefer_not_to_say',
];

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({
    required this.onSave,
    this.onBack,
    this.onEditStory,
    this.busy = false,
    this.failure,
    this.initialName,
    this.initialBio,
    this.initialIdentity,
    this.initialSelfDescribe,
    this.step,
    super.key,
  });

  final void Function({
    required String displayName,
    required String genderIdentity,
    String? bio,
    String? selfDescribe,
  })
  onSave;

  final VoidCallback? onBack;

  /// EDITING ONLY (README §4.7): You → Edit Profile → Edit Story.
  final VoidCallback? onEditStory;
  final bool busy;

  /// The last save's failure, in the reader's language; null when there is none (rule 5).
  final String? failure;
  final String? initialName;
  final String? initialBio;
  final String? initialIdentity;

  /// The self-described wording, when the person comes BACK to this step (it was saved; it is shown, not re-asked).
  final String? initialSelfDescribe;

  /// ONBOARDING ONLY: where this screen sits in the profile flow's REAL sequence, as (this step, all steps) — the
  /// flow derives it from its own steps, never an invented count. With it the screen speaks as a first impression
  /// and its action is Continue; without it (editing from You) it is "About you" and Save, with no progress.
  final (int, int)? step;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late final TextEditingController _name = TextEditingController(
    text: widget.initialName ?? '',
  );
  late final TextEditingController _bio = TextEditingController(
    text: widget.initialBio ?? '',
  );
  late final TextEditingController _describe = TextEditingController(
    text: widget.initialSelfDescribe ?? '',
  );
  // Owned here and disposed: the field used to create a new FocusNode on every build.
  final _nameFocus = FocusNode();
  final _bioFocus = FocusNode();
  final _describeFocus = FocusNode();
  late String? _identity = widget.initialIdentity;

  static const _bioLimit = 500;

  @override
  void dispose() {
    _name.dispose();
    _bio.dispose();
    _describe.dispose();
    _nameFocus.dispose();
    _bioFocus.dispose();
    _describeFocus.dispose();
    super.dispose();
  }

  bool get _ready =>
      _name.text.trim().isNotEmpty &&
      _identity != null &&
      (_identity != 'self_describe' || _describe.text.trim().isNotEmpty);

  String _label(L10n l10n, String code) => identityLabel(l10n, code);

  /// A starter puts its OPENING PHRASE into the line for the person to finish — never a written biography. It is
  /// added after anything already there, never replacing it, and only while it fits the limit.
  void _start(String starter) {
    final phrase =
        '${starter.replaceAll(RegExp(r'(…|\.\.\.)$'), '').trimRight()} ';
    final current = _bio.text;
    final joined = current.trim().isEmpty
        ? phrase
        : '${current.trimRight()} $phrase';
    if (joined.characters.length > _bioLimit) return;
    _bio.value = TextEditingValue(
      text: joined,
      selection: TextSelection.collapsed(offset: joined.length),
    );
    _bioFocus.requestFocus();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final step = widget.step;
    final onboarding = step != null;

    // The owner's About You mockup (2026-12-03): the ruby-wave frame and logo header, a two-tone title, a LIVE
    // preview of what others see, each field with a glyph tile and a plain prompt, starters for the line, the gender
    // question with its privacy line, and the screen's one gold fill. The fields, limits and rules are unchanged.
    return BrandStepScreen(
      title: onboarding ? l10n.profileOnboardTitle : l10n.profileTitle,
      goldWords: onboarding ? 2 : 1,
      breakBeforeGold: onboarding,
      titleTrailing: onboarding
          ? const Icon(Icons.auto_awesome, size: 26, color: BrandGold.light)
          : null,
      intro: onboarding ? l10n.profileOnboardWhy : l10n.profileWhy,
      step: step,
      onBack: widget.onBack,
      // Disabled until ready, and while busy; a refused save is stated beside it (rule 5).
      action: ActionWithFailure(
        failure: widget.failure,
        action: SizedBox(
          width: double.infinity,
          child: BrandButton(
            label: onboarding ? l10n.profileContinue : l10n.profileSave,
            trailing: onboarding
                ? const Icon(
                    Icons.arrow_forward,
                    size: 24,
                    color: BrandGold.onGold,
                  )
                : null,
            onPressed: _ready && !widget.busy
                ? () => widget.onSave(
                    displayName: _name.text.trim(),
                    genderIdentity: _identity!,
                    bio: _bio.text.trim().isEmpty ? null : _bio.text.trim(),
                    selfDescribe: _identity == 'self_describe'
                        ? _describe.text.trim()
                        : null,
                  )
                : null,
          ),
        ),
      ),
      children: [
        if (widget.onEditStory != null) ...[
          BrandButton(
            label: l10n.storyEditRow,
            kind: BrandButtonKind.outline,
            leading: const Icon(
              Icons.auto_stories_outlined,
              size: 20,
              color: BrandGold.light,
            ),
            onPressed: widget.busy ? null : widget.onEditStory,
          ),
          const SizedBox(height: Space.s5),
        ],
        _LivePreview(
          caption: l10n.profilePreviewLabel,
          name: _name.text.trim(),
          namePlaceholder: l10n.profileNameLabel,
          line: _bio.text.trim(),
        ),
        const SizedBox(height: Space.s8),

        _FieldLabel(
          icon: Icons.person_outline,
          text: l10n.profileNameLabel,
          prompt: l10n.profileNamePrompt,
        ),
        const SizedBox(height: Space.s3),
        _Field(
          controller: _name,
          focusNode: _nameFocus,
          hint: l10n.profileNameEnter,
          label: l10n.profileNameLabel,
          maxLength: 40,
          onChanged: () => setState(() {}),
        ),
        const SizedBox(height: Space.s8),

        _FieldLabel(
          icon: Icons.edit_outlined,
          text: l10n.profileVibeLabel,
          prompt: l10n.profileVibePrompt,
        ),
        const SizedBox(height: Space.s3),
        _Field(
          controller: _bio,
          focusNode: _bioFocus,
          hint: l10n.profileVibeHint,
          label: l10n.profileVibeLabel,
          maxLength: _bioLimit,
          lines: 3,
          showCount: true,
          onChanged: () => setState(() {}),
        ),
        const SizedBox(height: Space.s3),
        Wrap(
          spacing: Space.s2,
          runSpacing: Space.s2,
          children: [
            for (final (icon, starter) in [
              (Icons.auto_awesome, l10n.profileStarterWeekend),
              (Icons.landscape_outlined, l10n.profileStarterInto),
              (Icons.favorite_border, l10n.profileStarterFindMe),
            ])
              _Starter(
                icon: icon,
                text: starter,
                onTap: widget.busy ? null : () => _start(starter),
              ),
          ],
        ),
        const SizedBox(height: Space.s8),

        _FieldLabel(
          icon: Icons.transgender,
          text: l10n.profileIdentityLabel,
          prompt: l10n.profileIdentityPrompt,
        ),
        const SizedBox(height: Space.s3),
        _IdentityDropdown(
          codes: genderIdentities,
          label: (code) => _label(l10n, code),
          selected: _identity,
          placeholder: l10n.profileIdentityChoose,
          fieldLabel: l10n.profileIdentityLabel,
          enabled: !widget.busy,
          onSelected: (code) => setState(() => _identity = code),
        ),

        if (_identity == 'self_describe') ...[
          const SizedBox(height: Space.s4),
          _Field(
            controller: _describe,
            focusNode: _describeFocus,
            hint: l10n.profileSelfDescribeHint,
            label: l10n.profileSelfDescribeHint,
            maxLength: 60,
            onChanged: () => setState(() {}),
          ),
        ],
        const SizedBox(height: Space.s8),

        // The limit is stated where it applies, not discovered by hitting it.
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const ExcludeSemantics(
              child: Icon(
                Icons.shield_outlined,
                size: 20,
                color: BrandGold.light,
              ),
            ),
            const SizedBox(width: Space.s2),
            Expanded(
              child: BrandText(
                l10n.profileVisibilityShown,
                TypeScale.caption,
                BrandGold.textSecondary,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// What another person will see, updated as the person types: a placeholder avatar (never an invented photo — the
/// real one arrives on the photos step), the name, and the line. Silent to a screen reader: it repeats the fields.
class _LivePreview extends StatelessWidget {
  const _LivePreview({
    required this.caption,
    required this.name,
    required this.namePlaceholder,
    required this.line,
  });

  final String caption;
  final String name;
  final String namePlaceholder;
  final String line;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        BrandText(caption, TypeScale.caption, BrandGold.light),
        const SizedBox(height: Space.s2),
        DecoratedBox(
          decoration: const ShapeDecoration(
            gradient: BrandGold.providerRing,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.all(Radius.circular(20)),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(1.2),
            child: DecoratedBox(
              decoration: const ShapeDecoration(
                gradient: BrandGold.providerFill,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.all(Radius.circular(19)),
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.all(Space.s4),
                child: Row(
                  children: [
                    Container(
                      width: 56,
                      height: 56,
                      decoration: const ShapeDecoration(
                        color: BrandGold.card,
                        shape: CircleBorder(
                          side: BorderSide(color: BrandGold.mid, width: 1.4),
                        ),
                      ),
                      child: const Icon(
                        Icons.person_outline,
                        size: 30,
                        color: BrandGold.light,
                      ),
                    ),
                    const SizedBox(width: Space.s4),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          BrandText(
                            name.isEmpty ? namePlaceholder : name,
                            TypeScale.title.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                            name.isEmpty
                                ? BrandGold.textSecondary
                                : BrandGold.textPrimary,
                            maxLines: 1,
                          ),
                          if (line.isNotEmpty) ...[
                            const SizedBox(height: Space.s1),
                            BrandText(
                              line,
                              TypeScale.body,
                              BrandGold.textSecondary,
                              maxLines: 2,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

/// A field's heading: a glyph in a gold-edged tile, the label, and a plain prompt under it.
class _FieldLabel extends StatelessWidget {
  const _FieldLabel({
    required this.icon,
    required this.text,
    required this.prompt,
  });

  final IconData icon;
  final String text;
  final String prompt;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      ExcludeSemantics(
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: BrandGold.card,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: BrandGold.mid, width: 1.2),
          ),
          child: Icon(icon, size: 22, color: BrandGold.light),
        ),
      ),
      const SizedBox(width: Space.s4),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            BrandText(
              text,
              TypeScale.title.copyWith(
                fontWeight: FontWeight.w600,
                fontSize: 17,
              ),
              BrandGold.textPrimary,
            ),
            const SizedBox(height: 2),
            BrandText(prompt, TypeScale.caption, BrandGold.textSecondary),
          ],
        ),
      ),
    ],
  );
}

/// A line starter: a gold-edged pill that puts its opening phrase into the line (see `_start`).
class _Starter extends StatelessWidget {
  const _Starter({required this.icon, required this.text, required this.onTap});

  final IconData icon;
  final String text;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    enabled: onTap != null,
    label: text,
    excludeSemantics: true,
    child: BrandTap(
      radius: const BorderRadius.all(Radius.circular(24)),
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.symmetric(
          horizontal: Space.s4,
          vertical: Space.s2,
        ),
        decoration: const ShapeDecoration(
          color: BrandGold.card,
          shape: StadiumBorder(side: BorderSide(color: BrandGold.mid)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 18, color: BrandGold.light),
            const SizedBox(width: Space.s2),
            Flexible(
              child: BrandText(text, TypeScale.caption, BrandGold.textPrimary),
            ),
          ],
        ),
      ),
    ),
  );
}

/// A rounded charcoal input with a subtle gold edge (brighter while focused). The hint shows while it is empty; the
/// declared limit is ENFORCED and, where asked, counted.
class _Field extends StatefulWidget {
  const _Field({
    required this.controller,
    required this.focusNode,
    required this.hint,
    required this.label,
    required this.maxLength,
    required this.onChanged,
    this.lines = 1,
    this.showCount = false,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final String hint;
  final String label;
  final int maxLength;
  final VoidCallback onChanged;
  final int lines;
  final bool showCount;

  @override
  State<_Field> createState() => _FieldState();
}

class _FieldState extends State<_Field> {
  @override
  void initState() {
    super.initState();
    widget.focusNode.addListener(_repaint);
  }

  @override
  void dispose() {
    widget.focusNode.removeListener(_repaint);
    super.dispose();
  }

  void _repaint() => setState(() {});

  @override
  Widget build(BuildContext context) {
    final style = DynamicType.resolve(
      TypeScale.bodyL.copyWith(color: BrandGold.textPrimary),
      scaler: MediaQuery.textScalerOf(context),
    );
    final focused = widget.focusNode.hasFocus;
    final empty = widget.controller.text.isEmpty;
    return Semantics(
      textField: true,
      label: widget.label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.focusNode.requestFocus,
        child: Container(
          constraints: const BoxConstraints(minHeight: 56),
          padding: const EdgeInsets.fromLTRB(
            Space.s5,
            Space.s4,
            Space.s5,
            Space.s3,
          ),
          decoration: BoxDecoration(
            color: BrandGold.card,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: focused ? BrandGold.mid : BrandGold.edge,
              width: focused ? 1.4 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Stack(
                children: [
                  if (empty)
                    ExcludeSemantics(
                      child: Text(
                        widget.hint,
                        textScaler: TextScaler.noScaling,
                        style: style.copyWith(color: BrandGold.textSecondary),
                      ),
                    ),
                  EditableText(
                    controller: widget.controller,
                    focusNode: widget.focusNode,
                    maxLines: widget.lines,
                    minLines: widget.lines,
                    style: style,
                    textScaler: TextScaler.noScaling,
                    cursorColor: BrandGold.light,
                    backgroundCursorColor: BrandGold.edge,
                    selectionColor: BrandGold.mid.withValues(alpha: 0.3),
                    inputFormatters: [
                      LengthLimitingTextInputFormatter(widget.maxLength),
                    ],
                    onChanged: (_) => widget.onChanged(),
                  ),
                ],
              ),
              if (widget.showCount)
                Align(
                  alignment: Alignment.centerRight,
                  child: BrandText(
                    '${widget.controller.text.characters.length}/${widget.maxLength}',
                    TypeScale.caption,
                    BrandGold.textSecondary,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// THE GENDER DROPDOWN (owner's brief, 2026-11-28): one rounded field showing the current answer (or the prompt) with
/// a chevron; tapping it opens the options DIRECTLY BENEATH it, in their existing order with their existing values.
/// Choosing one selects it and closes the panel; tapping the field again, or anywhere outside, closes it unchanged.
/// The chevron turns while open (no motion when reduced motion is on). The selected option is gold with a check;
/// the others carry an empty ring, so the state is never colour alone.
class _IdentityDropdown extends StatefulWidget {
  const _IdentityDropdown({
    required this.codes,
    required this.label,
    required this.selected,
    required this.placeholder,
    required this.fieldLabel,
    required this.enabled,
    required this.onSelected,
  });

  final List<String> codes;
  final String Function(String code) label;
  final String? selected;
  final String placeholder;
  final String fieldLabel;
  final bool enabled;
  final ValueChanged<String> onSelected;

  @override
  State<_IdentityDropdown> createState() => _IdentityDropdownState();
}

class _IdentityDropdownState extends State<_IdentityDropdown> {
  bool _open = false;
  final _panelKey = GlobalKey();
  Offset? _outsideDown;

  void _toggle() {
    setState(() => _open = !_open);
    if (_open) {
      // The page scrolls the whole list into view (above the Save button) — ONE scroll surface, never a list
      // scrolling inside a page that also scrolls (the owner could not scroll the nested one, 2026-11-28).
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final panel = _panelKey.currentContext;
        if (panel == null || !mounted) return;
        Scrollable.ensureVisible(
          panel,
          alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
          duration: MotionPolicy.of(context).duration(MotionDuration.instant),
          curve: MotionPolicy.of(context).curve(Easings.standard),
        );
      });
    }
  }

  void _close() {
    if (_open) setState(() => _open = false);
  }

  @override
  Widget build(BuildContext context) {
    final motion = MotionPolicy.of(context);
    final selected = widget.selected;
    final value = selected == null ? null : widget.label(selected);
    return TapRegion(
      // Closes only on a TAP outside: a drag that starts outside is the person scrolling the page to see the list.
      onTapOutside: (e) => _outsideDown = e.position,
      onTapUpOutside: (e) {
        final down = _outsideDown;
        _outsideDown = null;
        if (down != null && (e.position - down).distance < kTouchSlop) _close();
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            button: true,
            enabled: widget.enabled,
            expanded: _open,
            label: widget.fieldLabel,
            value: value ?? widget.placeholder,
            excludeSemantics: true,
            child: BrandTap(
              radius: const BorderRadius.all(Radius.circular(18)),
              onTap: widget.enabled ? _toggle : null,
              child: Container(
                constraints: const BoxConstraints(minHeight: 56),
                padding: const EdgeInsets.symmetric(
                  horizontal: Space.s5,
                  vertical: Space.s3,
                ),
                decoration: BoxDecoration(
                  color: BrandGold.card,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: _open || value != null
                        ? BrandGold.mid
                        : BrandGold.edge,
                    width: _open ? 1.4 : 1,
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: BrandText(
                        value ?? widget.placeholder,
                        TypeScale.bodyL,
                        value == null
                            ? BrandGold.textSecondary
                            : BrandGold.textPrimary,
                      ),
                    ),
                    const SizedBox(width: Space.s2),
                    AnimatedRotation(
                      turns: _open ? 0.5 : 0,
                      duration: motion.duration(MotionDuration.instant),
                      curve: motion.curve(Easings.standard),
                      child: const Icon(
                        Icons.expand_more,
                        size: 26,
                        color: BrandGold.light,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (_open) ...[
            const SizedBox(height: Space.s2),
            Container(
              key: _panelKey,
              // FULL LENGTH, no inner scroll: on a small phone or at 200% text the PAGE scrolls (see _toggle).
              decoration: BoxDecoration(
                color: BrandGold.card,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: BrandGold.edge),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: Space.s2),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final code in widget.codes)
                        _IdentityOption(
                          label: widget.label(code),
                          selected: code == selected,
                          onTap: () {
                            widget.onSelected(code);
                            _close();
                          },
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _IdentityOption extends StatelessWidget {
  const _IdentityOption({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    inMutuallyExclusiveGroup: true,
    label: label,
    excludeSemantics: true,
    child: BrandTap(
      radius: const BorderRadius.all(Radius.circular(14)),
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 52),
        margin: const EdgeInsets.symmetric(
          horizontal: Space.s2,
          vertical: Space.s1,
        ),
        padding: const EdgeInsets.symmetric(
          horizontal: Space.s4,
          vertical: Space.s3,
        ),
        decoration: BoxDecoration(
          color: selected ? BrandGold.mineBubble : null,
          borderRadius: BorderRadius.circular(14),
          border: selected
              ? Border.all(color: BrandGold.mid, width: 1.4)
              : null,
        ),
        child: Row(
          children: [
            Expanded(
              child: BrandText(
                label,
                TypeScale.bodyL,
                selected ? BrandGold.light : BrandGold.textPrimary,
              ),
            ),
            const SizedBox(width: Space.s3),
            Container(
              width: 24,
              height: 24,
              decoration: selected
                  ? const ShapeDecoration(
                      gradient: BrandGold.sheen,
                      shape: CircleBorder(),
                    )
                  : const ShapeDecoration(
                      shape: CircleBorder(
                        side: BorderSide(
                          color: BrandGold.textSecondary,
                          width: 1.5,
                        ),
                      ),
                    ),
              child: selected
                  ? const Icon(Icons.check, size: 16, color: BrandGold.onGold)
                  : null,
            ),
          ],
        ),
      ),
    ),
  );
}

/// The localized label for a stored gender-identity code — one mapping, shared with Edit Your Story.
String identityLabel(L10n l10n, String code) => switch (code) {
  'woman' => l10n.identityWoman,
  'man' => l10n.identityMan,
  'non_binary' => l10n.identityNonBinary,
  'agender' => l10n.identityAgender,
  'genderfluid' => l10n.identityGenderfluid,
  'two_spirit' => l10n.identityTwoSpirit,
  'self_describe' => l10n.identitySelfDescribe,
  _ => l10n.identityPreferNotToSay,
};
