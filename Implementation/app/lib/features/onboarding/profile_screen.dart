/// PB — "About you". The profile another person will be shown.
///
/// Name, how you describe your gender, and one line about yourself. **Not your date of birth**: that is age
/// eligibility's input, with its own screen and its own audit trail, and putting it behind a cosmetic edit would make
/// an eligibility input look like a preference.
///
/// **SPARK PROFILE (Neon Heart, 2026-12-10)** — a visual redesign only. The fields, their limits (name 40, line 500,
/// self-description 60), what Continue waits for, and what is saved are unchanged. The line is still ONE stored field,
/// `bio`; the Spark Line's prompt is its opening phrase exactly as the old starters wrote it ("My perfect weekend looks
/// like …"), so nothing new is stored and an existing line is never lost — one that does not open with a prompt is
/// shown "in your own words", whole.
///
/// **F1 and F6 are applied; F2 is rejected** (rule 20). Gender identity is a broad list with a self-describe option,
/// and trans visibility is **never** folded under it — that was considered and refused at M1, and this screen does not
/// quietly reintroduce it by adding an option to the list.
///
/// The hidden matching category (M0 10.1) is derived **server-side** and is never sent from here, because a client
/// that could set it could also read its own, and it is never shown to anybody including its owner.
///
/// Every input, chip and preview is OPAQUE over the painted heart (rule 27: never translucent behind body text); the
/// "glass" of the concept is carried by the gold edges and the light, never by see-through fields.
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
import '../../domain/profile_details.dart' show genderIdentities;
import '../../l10n/app_localizations.dart';

// The identity options are ONE list, `genderIdentities` in domain/profile_details.dart (M0 10.1, CR-079), shared by
// onboarding and the About You editor so the two can never offer different sets.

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

/// One Spark Line prompt: its opening PHRASE (written into the line, as the old starters did) and its short chip
/// label. The last prompt has no phrase: the line is the person's own words, whole.
typedef _Prompt = ({String? phrase, String shown, String chip, IconData icon});

class _ProfileScreenState extends State<ProfileScreen> {
  late final TextEditingController _name = TextEditingController(
    text: widget.initialName ?? '',
  );

  /// The ANSWER — what follows the prompt's phrase. The stored line is [_line].
  final TextEditingController _answer = TextEditingController();
  late final TextEditingController _describe = TextEditingController(
    text: widget.initialSelfDescribe ?? '',
  );
  // Owned here and disposed: the field used to create a new FocusNode on every build.
  final _nameFocus = FocusNode();
  final _answerFocus = FocusNode();
  final _describeFocus = FocusNode();
  late String? _identity = widget.initialIdentity;

  static const _bioLimit = 500;

  List<_Prompt> _prompts = const [];
  int _prompt = 0;
  bool _seeded = false;
  bool _previewOpen = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final l10n = L10n.of(context);
    String phrase(String starter) =>
        starter.replaceAll(RegExp(r'(…|\.\.\.)$'), '').trimRight();
    _prompts = [
      (
        phrase: phrase(l10n.profileStarterWeekend),
        shown: l10n.profileStarterWeekend,
        chip: l10n.profileSparkChipWeekend,
        icon: Icons.wb_sunny_outlined,
      ),
      (
        phrase: phrase(l10n.profileStarterInto),
        shown: l10n.profileStarterInto,
        chip: l10n.profileStarterInto,
        icon: Icons.landscape_outlined,
      ),
      (
        phrase: phrase(l10n.profileStarterFindMe),
        shown: l10n.profileStarterFindMe,
        chip: l10n.profileStarterFindMe,
        icon: Icons.favorite_border,
      ),
      (
        phrase: null,
        shown: l10n.profileSparkOwnWords,
        chip: l10n.profileSparkChipOwn,
        icon: Icons.edit_outlined,
      ),
    ];
    if (_seeded) return;
    _seeded = true;
    // An existing line is read back into prompt + answer when it opens with a prompt's phrase; otherwise it is shown
    // whole, in the person's own words. Nothing is ever dropped.
    final text = (widget.initialBio ?? '').trim();
    if (text.isEmpty) {
      _prompt = 0;
      return;
    }
    for (var i = 0; i < _prompts.length; i++) {
      final p = _prompts[i].phrase;
      if (p == null) continue;
      if (text == p || text.startsWith('$p ')) {
        _prompt = i;
        _answer.text = text.substring(p.length).trimLeft();
        return;
      }
    }
    _prompt = _prompts.length - 1;
    _answer.text = text;
  }

  @override
  void dispose() {
    _name.dispose();
    _answer.dispose();
    _describe.dispose();
    _nameFocus.dispose();
    _answerFocus.dispose();
    _describeFocus.dispose();
    super.dispose();
  }

  bool get _ready =>
      _name.text.trim().isNotEmpty &&
      _identity != null &&
      (_identity != 'self_describe' || _describe.text.trim().isNotEmpty);

  String _label(L10n l10n, String code) => identityLabel(l10n, code);

  /// The room the answer has under prompt [i]: the line's 500 less the phrase and its space.
  int _answerLimit(int i) {
    final p = _prompts[i].phrase;
    return p == null ? _bioLimit : _bioLimit - p.characters.length - 1;
  }

  /// A prompt can be chosen only while the answer already written still fits under it — the old starters' rule
  /// ("only while it fits the limit"): switching never cuts the answer.
  bool _fits(int i) => _answer.text.characters.length <= _answerLimit(i);

  /// The line as it is stored: the phrase, a space, the answer. No answer, no line (a bare phrase says nothing).
  String? get _line {
    final answer = _answer.text.trim();
    if (answer.isEmpty) return null;
    final p = _prompts[_prompt].phrase;
    return p == null ? answer : '$p $answer';
  }

  void _choose(int i) {
    if (i == _prompt || !_fits(i)) return;
    setState(() => _prompt = i);
  }

  /// The arrows (and a swipe) step to the next prompt that fits, wrapping round.
  void _step(int by) {
    for (var n = 1; n < _prompts.length; n++) {
      final i = (_prompt + by * n) % _prompts.length;
      if (_fits(i)) return _choose(i);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final step = widget.step;
    final onboarding = step != null;
    final line = _line;

    return BrandStepScreen(
      title: onboarding
          ? l10n.profileSparkHeading(l10n.profileSparkWord)
          : l10n.profileTitle,
      heading: onboarding ? const _SparkHeading() : null,
      goldWords: 1,
      intro: onboarding ? l10n.profileSparkIntro : l10n.profileWhy,
      step: step,
      stepLabel: onboarding,
      onBack: widget.onBack,
      scene: TheatreScene.heart,
      // Disabled until ready, and while busy; a refused save is stated beside it (rule 5).
      action: ActionWithFailure(
        failure: widget.failure,
        action: _PressScale(
          enabled: _ready && !widget.busy,
          child: SizedBox(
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
                      bio: line,
                      selfDescribe: _identity == 'self_describe'
                          ? _describe.text.trim()
                          : null,
                    )
                  : null,
            ),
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

        // ---- Your name
        _SparkLabel(l10n.profileNameLabel),
        const SizedBox(height: Space.s2),
        _SparkField(
          controller: _name,
          focusNode: _nameFocus,
          icon: Icons.person_outline,
          hint: l10n.profileNameEnter,
          label: l10n.profileNameLabel,
          maxLength: 40,
          onChanged: () => setState(() {}),
        ),
        const SizedBox(height: Space.s5),

        // ---- Your gender: the existing list and values, opened in place. Used for matching, not shown as a label.
        _SparkLabel(l10n.profileGenderLabel),
        const SizedBox(height: Space.s2),
        _IdentityDropdown(
          codes: genderIdentities,
          label: (code) => _label(l10n, code),
          selected: _identity,
          placeholder: l10n.profileGenderSelect,
          fieldLabel: l10n.profileGenderLabel,
          enabled: !widget.busy,
          onSelected: (code) => setState(() => _identity = code),
        ),
        const SizedBox(height: Space.s2),
        BrandText(
          l10n.profileIdentityPrompt,
          TypeScale.caption,
          BrandGold.textSecondary,
        ),
        if (_identity == 'self_describe') ...[
          const SizedBox(height: Space.s3),
          _SparkField(
            controller: _describe,
            focusNode: _describeFocus,
            icon: Icons.edit_outlined,
            hint: l10n.profileSelfDescribeHint,
            label: l10n.profileSelfDescribeHint,
            maxLength: 60,
            onChanged: () => setState(() {}),
          ),
        ],
        const SizedBox(height: Space.s8),

        // ---- Your Spark Line: the screen's centrepiece.
        Row(
          children: [
            const ExcludeSemantics(
              child: Icon(Icons.auto_awesome, size: 22, color: BrandGold.light),
            ),
            const SizedBox(width: Space.s2),
            Expanded(
              child: BrandText(
                l10n.profileSparkLineTitle,
                TypeScale.title,
                BrandGold.textPrimary,
                header: true,
              ),
            ),
          ],
        ),
        const SizedBox(height: Space.s1),
        BrandText(
          l10n.profileSparkLineSub,
          TypeScale.body,
          BrandGold.textSecondary,
        ),
        const SizedBox(height: Space.s4),
        _PromptCarousel(
          text: _prompts[_prompt].shown,
          index: _prompt,
          previousLabel: l10n.profileSparkPrevious,
          nextLabel: l10n.profileSparkNext,
          enabled: !widget.busy,
          onStep: _step,
        ),
        const SizedBox(height: Space.s3),
        _SparkField(
          key: const ValueKey('spark-answer'),
          controller: _answer,
          focusNode: _answerFocus,
          icon: Icons.edit_outlined,
          hint: l10n.profileSparkAnswerHint,
          label: _prompts[_prompt].shown,
          maxLength: _answerLimit(_prompt),
          maxLines: 5,
          count: '${line?.characters.length ?? 0}/$_bioLimit',
          onChanged: () => setState(() {}),
        ),
        const SizedBox(height: Space.s3),
        Wrap(
          spacing: Space.s2,
          runSpacing: Space.s2,
          children: [
            for (var i = 0; i < _prompts.length; i++)
              _PromptChip(
                label: _prompts[i].chip,
                icon: _prompts[i].icon,
                selected: i == _prompt,
                onTap: widget.busy || !_fits(i) ? null : () => _choose(i),
              ),
          ],
        ),
        const SizedBox(height: Space.s5),

        // ---- Preview: built from what is typed, nothing else, and nothing is fetched.
        _SparkPreview(
          open: _previewOpen,
          label: l10n.profileSparkPreview,
          name: _name.text.trim(),
          namePlaceholder: l10n.profileNameLabel,
          line: line,
          linePlaceholder: l10n.profileSparkPreviewEmpty,
          onToggle: () => setState(() => _previewOpen = !_previewOpen),
        ),
        const SizedBox(height: Space.s6),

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

/// "Create Your Spark Profile": ivory words with the one gold word mid-line, in the display face's italic. The gold is
/// the metal sheen (a gradient on the glyphs), never a glow behind them. ONE heading for a screen reader.
class _SparkHeading extends StatelessWidget {
  const _SparkHeading();

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    const mark = '\u0001';
    final parts = l10n.profileSparkHeading(mark).split(mark);
    final before = parts.first;
    final after = parts.length > 1 ? parts[1] : '';
    final style = DynamicType.resolve(
      TypeScale.displayL.copyWith(color: BrandGold.headlineIvory),
      scaler: MediaQuery.textScalerOf(context),
      isDisplay: true,
    );
    final size = style.fontSize ?? 34;
    return Semantics(
      header: true,
      label: l10n.profileSparkHeading(l10n.profileSparkWord),
      excludeSemantics: true,
      child: Text.rich(
        TextSpan(
          style: style,
          children: [
            TextSpan(text: before),
            TextSpan(
              text: l10n.profileSparkWord,
              style: TextStyle(
                fontStyle: FontStyle.italic,
                fontSize: size * 1.08,
                fontVariations: const [FontVariation('wght', 700)],
                foreground: Paint()
                  ..shader = BrandGold.sheen.createShader(
                    Rect.fromLTWH(0, 0, size * 3, size * 1.2),
                  ),
              ),
            ),
            TextSpan(text: after),
          ],
        ),
        textScaler: TextScaler.noScaling,
      ),
    );
  }
}

/// A field's label: plain, above its field.
class _SparkLabel extends StatelessWidget {
  const _SparkLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    // The field itself carries the same label for a screen reader.
    child: BrandText(
      text,
      TypeScale.label.copyWith(fontSize: 15),
      BrandGold.textPrimary,
    ),
  );
}

/// The focus GLOW: a soft gold ring outside the field's edge, present only while focused. The ring's space is always
/// reserved, so focusing never moves anything.
BoxDecoration _halo(bool on, {double radius = 21}) => BoxDecoration(
  borderRadius: BorderRadius.circular(radius),
  border: Border.all(
    color: on ? BrandGold.mid.withValues(alpha: 0.32) : const Color(0x00000000),
    width: 3,
  ),
);

/// A rounded charcoal input with a gold glyph and a thin gold edge, brighter and haloed while focused. The hint shows
/// while it is empty; the declared limit is ENFORCED and, where asked, counted. It grows with its text up to
/// [maxLines] — the one-line look never truncates a longer line.
class _SparkField extends StatefulWidget {
  const _SparkField({
    required this.controller,
    required this.focusNode,
    required this.icon,
    required this.hint,
    required this.label,
    required this.maxLength,
    required this.onChanged,
    this.maxLines = 1,
    this.count,
    super.key,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final IconData icon;
  final String hint;
  final String label;
  final int maxLength;
  final VoidCallback onChanged;
  final int maxLines;

  /// The counter's text ("n/500"), or null for none.
  final String? count;

  @override
  State<_SparkField> createState() => _SparkFieldState();
}

class _SparkFieldState extends State<_SparkField> {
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
    final motion = MotionPolicy.of(context);
    final style = DynamicType.resolve(
      TypeScale.bodyL.copyWith(color: BrandGold.textPrimary),
      scaler: MediaQuery.textScalerOf(context),
    );
    final focused = widget.focusNode.hasFocus;
    final empty = widget.controller.text.isEmpty;
    final count = widget.count;
    return AnimatedContainer(
      duration: motion.duration(MotionDuration.micro, isMovement: false),
      decoration: _halo(focused),
      child: Semantics(
        textField: true,
        label: widget.label,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.focusNode.requestFocus,
          child: Container(
            constraints: const BoxConstraints(minHeight: 56),
            padding: const EdgeInsets.fromLTRB(
              Space.s4,
              Space.s3,
              Space.s4,
              Space.s3,
            ),
            decoration: BoxDecoration(
              color: BrandGold.card,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: focused ? BrandGold.light : BrandGold.mid,
                width: focused ? 1.4 : 1,
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: ExcludeSemantics(
                    child: Icon(widget.icon, size: 20, color: BrandGold.light),
                  ),
                ),
                const SizedBox(width: Space.s3),
                Expanded(
                  child: Stack(
                    children: [
                      if (empty)
                        ExcludeSemantics(
                          child: Text(
                            widget.hint,
                            textScaler: TextScaler.noScaling,
                            style: style.copyWith(
                              color: BrandGold.textSecondary,
                            ),
                          ),
                        ),
                      EditableText(
                        controller: widget.controller,
                        focusNode: widget.focusNode,
                        minLines: 1,
                        maxLines: widget.maxLines,
                        keyboardType: widget.maxLines > 1
                            ? TextInputType.multiline
                            : TextInputType.text,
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
                ),
                if (count != null) ...[
                  const SizedBox(width: Space.s2),
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: BrandText(
                      count,
                      TypeScale.caption,
                      BrandGold.textSecondary,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The prompt selector: the current prompt in the display face between two arrows, inside a gold-and-pink edged band.
/// A swipe does what the arrows do. The prompt is a LIVE REGION, so an arrow press is heard as the new prompt.
class _PromptCarousel extends StatelessWidget {
  const _PromptCarousel({
    required this.text,
    required this.index,
    required this.previousLabel,
    required this.nextLabel,
    required this.enabled,
    required this.onStep,
  });

  final String text;
  final int index;
  final String previousLabel;
  final String nextLabel;
  final bool enabled;
  final ValueChanged<int> onStep;

  @override
  Widget build(BuildContext context) {
    final motion = MotionPolicy.of(context);
    return GestureDetector(
      onHorizontalDragEnd: enabled
          ? (d) {
              final v = d.primaryVelocity ?? 0;
              if (v.abs() < 120) return;
              onStep(v < 0 ? 1 : -1);
            }
          : null,
      child: DecoratedBox(
        decoration: const ShapeDecoration(
          gradient: LinearGradient(
            colors: [BrandGold.mid, BrandGold.neonPink, BrandGold.mid],
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(22)),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(1.2),
          child: DecoratedBox(
            decoration: const ShapeDecoration(
              gradient: BrandGold.providerFill,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.all(Radius.circular(21)),
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: Space.s2),
              child: Row(
                children: [
                  _Arrow(
                    icon: Icons.chevron_left,
                    label: previousLabel,
                    onTap: enabled ? () => onStep(-1) : null,
                  ),
                  Expanded(
                    child: Semantics(
                      liveRegion: true,
                      child: AnimatedSwitcher(
                        duration: motion.duration(MotionDuration.standard),
                        switchInCurve: motion.curve(Easings.standard),
                        switchOutCurve: motion.curve(Easings.exit),
                        transitionBuilder: (child, a) => FadeTransition(
                          opacity: a,
                          child: SlideTransition(
                            position: Tween(
                              begin: Offset(motion.reduced ? 0 : 0.06, 0),
                              end: Offset.zero,
                            ).animate(a),
                            child: child,
                          ),
                        ),
                        child: Padding(
                          key: ValueKey(index),
                          padding: const EdgeInsets.symmetric(
                            vertical: Space.s2,
                          ),
                          child: BrandText(
                            text,
                            TypeScale.displayM.copyWith(
                              fontSize: 20,
                              height: 26 / 20,
                              fontStyle: FontStyle.italic,
                            ),
                            BrandGold.titleGold,
                            align: TextAlign.center,
                            isDisplay: true,
                          ),
                        ),
                      ),
                    ),
                  ),
                  _Arrow(
                    icon: Icons.chevron_right,
                    label: nextLabel,
                    onTap: enabled ? () => onStep(1) : null,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A 48 × 48 arrow, named for a screen reader.
class _Arrow extends StatelessWidget {
  const _Arrow({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    enabled: onTap != null,
    label: label,
    excludeSemantics: true,
    child: BrandTap(
      onTap: onTap,
      child: SizedBox(
        width: 48,
        height: 48,
        child: Icon(icon, size: 26, color: BrandGold.light),
      ),
    ),
  );
}

/// A prompt chip: chosen = gold metal with dark text and a check (never colour alone); otherwise charcoal with a gold
/// edge. One group, one chosen.
class _PromptChip extends StatelessWidget {
  const _PromptChip({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final motion = MotionPolicy.of(context);
    final ink = selected ? BrandGold.onGold : BrandGold.textPrimary;
    return Semantics(
      button: true,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      enabled: onTap != null,
      label: label,
      excludeSemantics: true,
      child: BrandTap(
        radius: const BorderRadius.all(Radius.circular(24)),
        onTap: onTap,
        child: AnimatedContainer(
          duration: motion.duration(MotionDuration.standard, isMovement: false),
          curve: motion.curve(Easings.standard),
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(
            horizontal: Space.s4,
            vertical: Space.s2,
          ),
          decoration: ShapeDecoration(
            // Both states are gradients (a solid one when not chosen), so the change cross-fades cleanly.
            gradient: selected
                ? BrandGold.sheen
                : const LinearGradient(
                    colors: [BrandGold.card, BrandGold.card],
                  ),
            shape: StadiumBorder(
              side: BorderSide(
                color: selected
                    ? BrandGold.light
                    : (onTap == null ? BrandGold.edge : BrandGold.mid),
              ),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                selected ? Icons.check : icon,
                size: 18,
                color: selected ? BrandGold.onGold : BrandGold.light,
              ),
              const SizedBox(width: Space.s2),
              Flexible(
                child: BrandText(
                  label,
                  TypeScale.label,
                  onTap == null && !selected ? BrandGold.textSecondary : ink,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// "Preview": a toggle that reveals how the introduction will read on the profile — the name and line AS TYPED (a
/// placeholder avatar, never an invented photo; a neutral line when none is written). Collapsed until asked for.
class _SparkPreview extends StatelessWidget {
  const _SparkPreview({
    required this.open,
    required this.label,
    required this.name,
    required this.namePlaceholder,
    required this.line,
    required this.linePlaceholder,
    required this.onToggle,
  });

  final bool open;
  final String label;
  final String name;
  final String namePlaceholder;
  final String? line;
  final String linePlaceholder;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final motion = MotionPolicy.of(context);
    final line = this.line;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          button: true,
          expanded: open,
          label: label,
          excludeSemantics: true,
          child: BrandTap(
            radius: const BorderRadius.all(Radius.circular(14)),
            onTap: onToggle,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Row(
                children: [
                  Icon(
                    open
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                    size: 20,
                    color: BrandGold.light,
                  ),
                  const SizedBox(width: Space.s2),
                  Expanded(
                    child: BrandText(
                      label,
                      TypeScale.label.copyWith(fontSize: 15),
                      BrandGold.light,
                    ),
                  ),
                  AnimatedRotation(
                    turns: open ? 0.5 : 0,
                    duration: motion.duration(MotionDuration.instant),
                    curve: motion.curve(Easings.standard),
                    child: const Icon(
                      Icons.expand_more,
                      size: 24,
                      color: BrandGold.light,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        AnimatedSwitcher(
          duration: motion.duration(MotionDuration.standard, isMovement: false),
          child: !open
              ? const SizedBox(width: double.infinity)
              : Padding(
                  key: const ValueKey('spark-preview'),
                  padding: const EdgeInsets.only(top: Space.s2),
                  child: DecoratedBox(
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
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              ExcludeSemantics(
                                child: Container(
                                  width: 52,
                                  height: 52,
                                  decoration: const ShapeDecoration(
                                    color: BrandGold.card,
                                    shape: CircleBorder(
                                      side: BorderSide(
                                        color: BrandGold.mid,
                                        width: 1.4,
                                      ),
                                    ),
                                  ),
                                  child: const Icon(
                                    Icons.person_outline,
                                    size: 28,
                                    color: BrandGold.light,
                                  ),
                                ),
                              ),
                              const SizedBox(width: Space.s4),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    BrandText(
                                      name.isEmpty ? namePlaceholder : name,
                                      TypeScale.title,
                                      name.isEmpty
                                          ? BrandGold.textSecondary
                                          : BrandGold.textPrimary,
                                      maxLines: 1,
                                    ),
                                    const SizedBox(height: Space.s1),
                                    BrandText(
                                      line ?? linePlaceholder,
                                      TypeScale.body,
                                      line == null
                                          ? BrandGold.textSecondary
                                          : BrandGold.textPrimary,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
        ),
      ],
    );
  }
}

/// A subtle press: the action eases to 97% while held (a transform, never a layout change), only when it can act.
class _PressScale extends StatefulWidget {
  const _PressScale({required this.enabled, required this.child});

  final bool enabled;
  final Widget child;

  @override
  State<_PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<_PressScale> {
  bool _down = false;

  void _set(bool v) {
    if (_down != v) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    final motion = MotionPolicy.of(context);
    return Listener(
      onPointerDown: (_) => _set(widget.enabled),
      onPointerUp: (_) => _set(false),
      onPointerCancel: (_) => _set(false),
      child: AnimatedScale(
        scale: _down && !motion.reduced ? 0.97 : 1,
        duration: motion.duration(MotionDuration.instant),
        curve: motion.curve(Easings.standard),
        child: widget.child,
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
                  horizontal: Space.s4,
                  vertical: Space.s3,
                ),
                decoration: BoxDecoration(
                  color: BrandGold.card,
                  borderRadius: BorderRadius.circular(18),
                  // Open: the gold edge warms toward the heart's pink (light, never a state colour).
                  border: Border.all(
                    color: _open ? BrandGold.neonPink : BrandGold.mid,
                    width: _open ? 1.4 : 1,
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.transgender,
                      size: 20,
                      color: BrandGold.light,
                    ),
                    const SizedBox(width: Space.s3),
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
  // CR-079: M0 10.1's other two identities.
  'genderqueer' => l10n.identityGenderqueer,
  'bigender' => l10n.identityBigender,
  'two_spirit' => l10n.identityTwoSpirit,
  'self_describe' => l10n.identitySelfDescribe,
  _ => l10n.identityPreferNotToSay,
};
