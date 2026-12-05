/// AC — Profile prompts (owner, 2026-12-04; 0126). Up to three questions from the catalogue, each answered in the
/// person's own words (1-150 characters); the answers appear in their Discover profile story.
///
/// The screen edits a local copy and saves the WHOLE set in one call; the server validates it (rule 6) and the board
/// is read back. Nothing here is logged, scored or translated (rules 9, 31, 50). Reached from the You tab only —
/// never an onboarding step (rule 19).
library;

import 'package:flutter/material.dart' show Icons, showModalBottomSheet;
import 'package:flutter/services.dart' show LengthLimitingTextInputFormatter;
import 'package:flutter/widgets.dart';

import '../../design/components/brand_gold.dart';
import '../../design/components/brand_step.dart';
import '../../design/tokens/colours.dart';
import '../../design/tokens/space.dart';
import '../../design/tokens/typography.dart';
import '../../domain/profile.dart';
import '../../l10n/app_localizations.dart';

/// The longest answer the server accepts (`app.set_profile_prompts`). Shown as a count, enforced there.
const promptAnswerMax = 150;

class ProfilePromptsScreen extends StatefulWidget {
  const ProfilePromptsScreen({
    required this.board,
    required this.onSave,
    required this.onBack,
    this.busy = false,
    this.stale = false,
    super.key,
  });

  final PromptBoard board;

  /// Saves the whole set; resolves true when the server accepted it.
  final Future<bool> Function(List<PromptAnswer> answers) onSave;
  final VoidCallback onBack;
  final bool busy;

  /// The last save was refused because a newer one exists (another device) — said so, never overwritten.
  final bool stale;

  @override
  State<ProfilePromptsScreen> createState() => _ProfilePromptsScreenState();
}

class _Slot {
  _Slot(this.question, String answer)
    : text = TextEditingController(text: answer),
      focus = FocusNode();

  String question;
  final TextEditingController text;
  final FocusNode focus;

  void dispose() {
    text.dispose();
    focus.dispose();
  }
}

class _ProfilePromptsScreenState extends State<ProfilePromptsScreen> {
  late final List<_Slot> _slots = [
    for (final a in widget.board.answers) _Slot(a.question, a.answer),
  ];
  bool? _saved;

  @override
  void dispose() {
    for (final s in _slots) {
      s.dispose();
    }
    super.dispose();
  }

  String _questionText(String code) =>
      widget.board.questions.where((q) => q.code == code).firstOrNull?.text ??
      code;

  bool get _valid => _slots.every((s) {
    final n = s.text.text.trim().length;
    return n >= 1 && n <= promptAnswerMax;
  });

  Future<String?> _pick({String? current}) {
    final taken = {for (final s in _slots) s.question}..remove(current);
    final l10n = L10n.of(context);
    return showModalBottomSheet<String>(
      context: context,
      backgroundColor: const Color(0x00000000),
      barrierColor: BrandGold.veil,
      isScrollControlled: true,
      builder: (sheet) => Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(sheet).height * 0.8,
        ),
        decoration: const BoxDecoration(
          color: BrandGold.black,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          border: Border(top: BorderSide(color: BrandGold.ring)),
        ),
        child: SafeArea(
          top: false,
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(
              Layout.gutter,
              Space.s5,
              Layout.gutter,
              Space.s4,
            ),
            children: [
              BrandText(
                l10n.promptsChoose,
                TypeScale.title,
                BrandGold.textPrimary,
                header: true,
              ),
              const SizedBox(height: Space.s3),
              for (final q in widget.board.questions)
                if (!taken.contains(q.code))
                  Semantics(
                    button: true,
                    selected: q.code == current,
                    child: BrandTap(
                      radius: BorderRadius.circular(14),
                      onTap: () => Navigator.of(sheet).pop(q.code),
                      child: Container(
                        constraints: const BoxConstraints(minHeight: 52),
                        alignment: Alignment.centerLeft,
                        padding: const EdgeInsets.symmetric(
                          horizontal: Space.s3,
                          vertical: Space.s3,
                        ),
                        decoration: const BoxDecoration(
                          border: Border(
                            bottom: BorderSide(color: BrandGold.cardEdge),
                          ),
                        ),
                        child: BrandText(
                          q.text,
                          TypeScale.bodyL,
                          q.code == current
                              ? BrandGold.light
                              : BrandGold.textPrimary,
                        ),
                      ),
                    ),
                  ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _add() async {
    final code = await _pick();
    if (code == null || !mounted) return;
    final slot = _Slot(code, '');
    setState(() {
      _slots.add(slot);
      _saved = null;
    });
    slot.focus.requestFocus();
  }

  Future<void> _change(_Slot s) async {
    final code = await _pick(current: s.question);
    if (code == null || !mounted) return;
    setState(() {
      s.question = code;
      _saved = null;
    });
  }

  void _move(int i, int by) => setState(() {
    final s = _slots.removeAt(i);
    _slots.insert(i + by, s);
    _saved = null;
  });

  void _remove(_Slot s) => setState(() {
    _slots.remove(s);
    s.dispose();
    _saved = null;
  });

  Future<void> _save() async {
    final ok = await widget.onSave([
      for (final s in _slots)
        PromptAnswer(question: s.question, answer: s.text.text.trim()),
    ]);
    if (mounted) setState(() => _saved = ok);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final canAdd = _slots.length < widget.board.maximum;
    final saved = _saved;
    return BrandStepScreen(
      title: l10n.promptsTitle,
      intro: l10n.promptsIntro,
      onBack: widget.onBack,
      action: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (saved != null) ...[
            Semantics(
              liveRegion: true,
              child: BrandText(
                saved
                    ? l10n.promptsSaved
                    : (widget.stale
                          ? l10n.promptsStale
                          : l10n.promptsSaveFailed),
                TypeScale.body,
                BrandGold.textSecondary,
                align: TextAlign.center,
              ),
            ),
            const SizedBox(height: Space.s3),
          ],
          BrandButton(
            label: l10n.promptsSave,
            onPressed: widget.busy || !_valid ? null : _save,
          ),
        ],
      ),
      children: [
        for (final (i, s) in _slots.indexed) ...[
          _PromptCard(
            question: _questionText(s.question),
            slot: s,
            // REORDER (README §4.3): the answers' order is the story's question order; photos are untouched.
            onUp: widget.busy || i == 0 ? null : () => _move(i, -1),
            onDown: widget.busy || i == _slots.length - 1
                ? null
                : () => _move(i, 1),
            onChange: widget.busy ? null : () => _change(s),
            onRemove: widget.busy ? null : () => _remove(s),
            onEdited: () => setState(() => _saved = null),
          ),
          const SizedBox(height: Space.s4),
        ],
        if (canAdd)
          BrandButton(
            label: l10n.promptsChoose,
            kind: BrandButtonKind.outline,
            leading: const Icon(Icons.add, size: 22, color: BrandGold.light),
            onPressed: widget.busy ? null : _add,
          ),
      ],
    );
  }
}

/// One answered prompt: the question in gold, the answer field with its count, and Change / Remove.
class _PromptCard extends StatelessWidget {
  const _PromptCard({
    required this.question,
    required this.slot,
    required this.onChange,
    required this.onRemove,
    required this.onEdited,
    this.onUp,
    this.onDown,
  });

  final String question;
  final _Slot slot;
  final VoidCallback? onUp;
  final VoidCallback? onDown;
  final VoidCallback? onChange;
  final VoidCallback? onRemove;
  final VoidCallback onEdited;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final style = DynamicType.resolve(
      TypeScale.bodyL.copyWith(color: BrandGold.textPrimary),
      scaler: MediaQuery.textScalerOf(context),
    );
    return Container(
      padding: const EdgeInsets.fromLTRB(
        Space.s4,
        Space.s4,
        Space.s4,
        Space.s2,
      ),
      decoration: BoxDecoration(
        color: BrandGold.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: BrandGold.ring),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: BrandText(
                  question,
                  TypeScale.label.copyWith(fontWeight: FontWeight.w600),
                  BrandGold.light,
                ),
              ),
              _Move(
                icon: Icons.arrow_upward,
                label: l10n.promptsMoveUp,
                onTap: onUp,
              ),
              _Move(
                icon: Icons.arrow_downward,
                label: l10n.promptsMoveDown,
                onTap: onDown,
              ),
            ],
          ),
          const SizedBox(height: Space.s2),
          Semantics(
            textField: true,
            label: question,
            child: ListenableBuilder(
              listenable: slot.text,
              builder: (context, _) => Stack(
                children: [
                  if (slot.text.text.isEmpty)
                    ExcludeSemantics(
                      child: Text(
                        l10n.promptsAnswerHint,
                        textScaler: TextScaler.noScaling,
                        style: style.copyWith(color: BrandGold.textSecondary),
                      ),
                    ),
                  EditableText(
                    controller: slot.text,
                    focusNode: slot.focus,
                    minLines: 2,
                    maxLines: 4,
                    style: style,
                    textScaler: TextScaler.noScaling,
                    cursorColor: BrandGold.light,
                    backgroundCursorColor: BrandGold.edge,
                    selectionColor: BrandGold.mid.withValues(alpha: 0.3),
                    inputFormatters: [
                      LengthLimitingTextInputFormatter(promptAnswerMax),
                    ],
                    onChanged: (_) => onEdited(),
                  ),
                ],
              ),
            ),
          ),
          Row(
            children: [
              ListenableBuilder(
                listenable: slot.text,
                builder: (context, _) => BrandText(
                  '${slot.text.text.length} / $promptAnswerMax',
                  TypeScale.caption,
                  BrandGold.textSecondary,
                ),
              ),
              const Spacer(),
              _Quiet(label: l10n.promptsChange, onTap: onChange),
              _Quiet(label: l10n.promptsRemove, onTap: onRemove),
            ],
          ),
        ],
      ),
    );
  }
}

class _Quiet extends StatelessWidget {
  const _Quiet({required this.label, required this.onTap});

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    enabled: onTap != null,
    label: label,
    excludeSemantics: true,
    child: BrandTap(
      radius: BorderRadius.circular(24),
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: Space.s3),
        child: BrandText(label, TypeScale.label, BrandGold.light),
      ),
    ),
  );
}

/// A 48 dp move control — the non-gesture way to reorder answers.
class _Move extends StatelessWidget {
  const _Move({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    enabled: onTap != null,
    label: label,
    excludeSemantics: true,
    child: BrandTap(
      radius: BorderRadius.circular(24),
      onTap: onTap,
      child: SizedBox.square(
        dimension: 48,
        child: Icon(
          icon,
          size: 20,
          color: onTap == null ? BrandGold.cardEdge : BrandGold.light,
        ),
      ),
    ),
  );
}
