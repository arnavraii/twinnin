/// BUILD YOUR STORY / EDIT STORY (TWINNIN_CHEMISTRY_STORIES_README §4).
///
/// One place to see the profile STORY in its canonical order (Photo 1 → Q1 → Photo 2 → Q2 → Q3 → Photo 3 → Photo 4,
/// `domain/story.dart`), to open the photo and answer editors (which own add / replace / remove / reorder and save
/// server-side), to PREVIEW the story as others will see it, and to manage the optional private SECRET SPARK — kept
/// visibly SEPARATE from the public photos.
///
/// Nothing here is mandatory (4 photos + 3 answers is a suggestion — README §2) and nothing here decides anything:
/// the photo order, the answers, the review states and every Secret Spark share are the server's.
library;

import 'dart:typed_data';

import 'package:flutter/material.dart' show Icons;
import 'package:flutter/widgets.dart';

import '../../design/components/brand_gold.dart';
import '../../design/components/brand_step.dart';
import '../../design/tokens/colours.dart';
import '../../design/tokens/shape.dart';
import '../../design/tokens/space.dart';
import '../../design/tokens/typography.dart';
import '../../domain/profile.dart';
import '../../domain/secret_spark.dart';
import '../../domain/story.dart';
import '../../l10n/app_localizations.dart';
import '../onboarding/photos_screen.dart' show HeldPhotoNote;

class StoryEditorScreen extends StatelessWidget {
  const StoryEditorScreen({
    required this.photos,
    required this.answers,
    required this.questionText,
    required this.onEditPhotos,
    required this.onEditAnswers,
    required this.onPreview,
    this.secret,
    this.secretHeld,
    this.secretBusy = false,
    this.secretFailed = false,
    this.onSecretAdd,
    this.onSecretRemove,
    this.onSecretUseHeld,
    this.onSecretChooseAnother,
    this.onSecretWithdraw,
    this.onBack,
    this.onContinue,
    this.step,
    super.key,
  });

  /// Live photos in the person's order (waiting ones included — this is their own screen).
  final List<ProfilePhoto> photos;

  /// Their answers in order.
  final List<PromptAnswer> answers;

  /// The question text for a code, in their language.
  final String Function(String code) questionText;

  final VoidCallback onEditPhotos;
  final VoidCallback onEditAnswers;
  final VoidCallback onPreview;

  /// Secret Spark status; null where there is no server (the section is then absent).
  final SecretSparkStatus? secret;
  final List<int>? secretHeld;
  final bool secretBusy;
  final bool secretFailed;
  final VoidCallback? onSecretAdd;
  final VoidCallback? onSecretRemove;
  final VoidCallback? onSecretUseHeld;
  final VoidCallback? onSecretChooseAnother;
  final void Function(String connectionId)? onSecretWithdraw;

  final VoidCallback? onBack;

  /// ONBOARDING: moves on (the step is optional).
  final VoidCallback? onContinue;
  final (int, int)? step;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    return BrandStepScreen(
      title: l10n.storyTitle,
      intro: l10n.storyIntro,
      step: step,
      onBack: onBack,
      action: onContinue == null
          ? null
          : SizedBox(
              width: double.infinity,
              child: BrandButton(
                label: l10n.storyContinue,
                trailing: const Icon(
                  Icons.arrow_forward,
                  size: 24,
                  color: BrandGold.onGold,
                ),
                onPressed: onContinue,
              ),
            ),
      children: [
        _Heading(l10n.storyOrderTitle),
        const SizedBox(height: Space.s3),
        _StoryOrder(
          photos: photos,
          answers: answers,
          questionText: questionText,
        ),
        const SizedBox(height: Space.s4),
        Row(
          children: [
            Expanded(
              child: BrandButton(
                label: l10n.storyEditPhotos,
                kind: BrandButtonKind.outline,
                leading: const Icon(
                  Icons.photo_library_outlined,
                  size: 20,
                  color: BrandGold.light,
                ),
                onPressed: onEditPhotos,
              ),
            ),
            const SizedBox(width: Space.s3),
            Expanded(
              child: BrandButton(
                label: l10n.storyEditAnswers,
                kind: BrandButtonKind.outline,
                leading: const Icon(
                  Icons.format_quote_outlined,
                  size: 20,
                  color: BrandGold.light,
                ),
                onPressed: onEditAnswers,
              ),
            ),
          ],
        ),
        const SizedBox(height: Space.s3),
        BrandButton(
          label: l10n.storyPreview,
          kind: BrandButtonKind.outline,
          leading: const Icon(
            Icons.visibility_outlined,
            size: 20,
            color: BrandGold.light,
          ),
          onPressed: onPreview,
        ),
        if (secret != null) ...[
          const SizedBox(height: Space.s8),
          _SecretSection(
            status: secret!,
            held: secretHeld,
            busy: secretBusy,
            failed: secretFailed,
            onAdd: onSecretAdd,
            onRemove: onSecretRemove,
            onUseHeld: onSecretUseHeld,
            onChooseAnother: onSecretChooseAnother,
            onWithdraw: onSecretWithdraw,
          ),
        ],
      ],
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: BrandText(
      text.toUpperCase(),
      TypeScale.label.copyWith(letterSpacing: 1.4, fontWeight: FontWeight.w600),
      BrandGold.light,
    ),
  );
}

/// The canonical slots, filled from the person's own order. Empty slots say so (and are skipped on the profile).
class _StoryOrder extends StatelessWidget {
  const _StoryOrder({
    required this.photos,
    required this.answers,
    required this.questionText,
  });

  final List<ProfilePhoto> photos;
  final List<PromptAnswer> answers;
  final String Function(String code) questionText;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    // The suggested 4 + 3, so empty slots are visible here; the real profile simply skips them.
    final slots = <(bool photo, int index)>[
      (true, 0),
      (false, 0),
      (true, 1),
      (false, 1),
      (false, 2),
      (true, 2),
      (true, 3),
      for (var i = 4; i < photos.length; i++) (true, i),
    ];
    // The same order Discover uses, so the editor never disagrees with the profile.
    assert(
      storyOrder(photos, answers).length <= slots.length,
      'the editor shows every slot the story can hold',
    );
    return Column(
      children: [
        for (final (isPhoto, i) in slots)
          Padding(
            padding: const EdgeInsets.only(bottom: Space.s2),
            child: isPhoto
                ? _PhotoSlot(
                    label: l10n.storyPhotoSlot(i + 1),
                    photo: i < photos.length ? photos[i] : null,
                  )
                : _AnswerSlot(
                    label: l10n.storyQuestionSlot(i + 1),
                    question: i < answers.length
                        ? questionText(answers[i].question)
                        : null,
                    answer: i < answers.length ? answers[i].answer : null,
                  ),
          ),
      ],
    );
  }
}

class _SlotFrame extends StatelessWidget {
  const _SlotFrame({
    required this.leading,
    required this.label,
    required this.body,
    this.note,
  });

  final Widget leading;
  final String label;
  final String body;
  final String? note;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    child: Container(
      padding: const EdgeInsets.all(Space.s2),
      decoration: BoxDecoration(
        color: BrandGold.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: BrandGold.cardEdge),
      ),
      child: Row(
        children: [
          leading,
          const SizedBox(width: Space.s3),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                BrandText(
                  label,
                  TypeScale.caption.copyWith(fontWeight: FontWeight.w600),
                  BrandGold.light,
                ),
                const SizedBox(height: 2),
                BrandText(
                  body,
                  TypeScale.body,
                  BrandGold.textPrimary,
                  maxLines: 2,
                ),
                if (note != null) ...[
                  const SizedBox(height: 2),
                  BrandText(note!, TypeScale.caption, BrandGold.textSecondary),
                ],
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class _PhotoSlot extends StatelessWidget {
  const _PhotoSlot({required this.label, required this.photo});

  final String label;
  final ProfilePhoto? photo;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final p = photo;
    return _SlotFrame(
      label: label,
      body: p == null
          ? l10n.storyEmptyPhotoSlot
          : (p.state == MediaState.approved
                ? l10n.photosStateApproved
                : l10n.myPhotosChipPending),
      note: p != null && p.state == MediaState.pendingReview
          ? l10n.photosOnlyYou
          : null,
      leading: ClipRRect(
        borderRadius: BorderRadius.circular(Radii.object / 2),
        child: SizedBox(
          width: 44,
          height: 58,
          child: p == null
              ? const ColoredBox(
                  color: BrandGold.black,
                  child: Icon(
                    Icons.add_photo_alternate_outlined,
                    size: 20,
                    color: BrandGold.textSecondary,
                  ),
                )
              : Image.network(
                  p.url,
                  fit: BoxFit.cover,
                  cacheWidth: 120,
                  excludeFromSemantics: true,
                  errorBuilder: (context, _, _) =>
                      const ColoredBox(color: BrandGold.black),
                ),
        ),
      ),
    );
  }
}

class _AnswerSlot extends StatelessWidget {
  const _AnswerSlot({
    required this.label,
    required this.question,
    required this.answer,
  });

  final String label;
  final String? question;
  final String? answer;

  @override
  Widget build(BuildContext context) => _SlotFrame(
    label: question == null ? label : '$label · $question',
    body: answer ?? L10n.of(context).storyEmptyQuestionSlot,
    leading: const SizedBox(
      width: 44,
      height: 58,
      child: Icon(Icons.format_quote_rounded, size: 24, color: BrandGold.mid),
    ),
  );
}

/// SECRET SPARK — visibly separate from the public story: its own frame, a lock, the rules, the state, the image (the
/// owner's own), who can see it with "Stop sharing", and the honest limits.
class _SecretSection extends StatelessWidget {
  const _SecretSection({
    required this.status,
    required this.held,
    required this.busy,
    required this.failed,
    required this.onAdd,
    required this.onRemove,
    required this.onUseHeld,
    required this.onChooseAnother,
    required this.onWithdraw,
  });

  final SecretSparkStatus status;
  final List<int>? held;
  final bool busy;
  final bool failed;
  final VoidCallback? onAdd;
  final VoidCallback? onRemove;
  final VoidCallback? onUseHeld;
  final VoidCallback? onChooseAnother;
  final void Function(String connectionId)? onWithdraw;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final has = status.state != SecretSparkState.none;
    final stateText = switch (status.state) {
      SecretSparkState.pendingReview => l10n.secretStatePending,
      SecretSparkState.approved => l10n.secretStateApproved,
      SecretSparkState.rejected => l10n.secretStateRejected,
      SecretSparkState.none => null,
    };
    final url = status.ownUrl;
    return Container(
      padding: const EdgeInsets.all(Space.s4),
      decoration: BoxDecoration(
        color: const Color(0xFF100C09),
        borderRadius: BorderRadius.circular(Radii.object),
        border: Border.all(color: BrandGold.ring),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const ExcludeSemantics(
                child: Icon(
                  Icons.lock_outline,
                  size: 22,
                  color: BrandGold.light,
                ),
              ),
              const SizedBox(width: Space.s2),
              Expanded(
                child: BrandText(
                  l10n.secretTitle,
                  TypeScale.title,
                  BrandGold.textPrimary,
                  header: true,
                ),
              ),
            ],
          ),
          const SizedBox(height: Space.s2),
          BrandText(l10n.secretIntro, TypeScale.body, BrandGold.textSecondary),
          const SizedBox(height: Space.s2),
          BrandText(
            l10n.secretRules,
            TypeScale.caption,
            BrandGold.textSecondary,
          ),
          const SizedBox(height: Space.s4),
          if (held != null) ...[
            HeldPhotoNote(
              bytes: held!,
              onChooseAnother: busy ? null : onChooseAnother,
              onUse: busy ? null : onUseHeld,
            ),
            const SizedBox(height: Space.s4),
          ] else if (has) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // The OWNER's own image (waiting or approved); a rejected one was deleted, so a lock stands there.
                ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: SizedBox(
                    width: 72,
                    height: 96,
                    child: url == null
                        ? const ColoredBox(
                            color: BrandGold.black,
                            child: Icon(
                              Icons.lock_outline,
                              size: 24,
                              color: BrandGold.textSecondary,
                            ),
                          )
                        : Image.network(
                            url,
                            fit: BoxFit.cover,
                            cacheWidth: 200,
                            excludeFromSemantics: true,
                            errorBuilder: (context, _, _) =>
                                const ColoredBox(color: BrandGold.black),
                          ),
                  ),
                ),
                const SizedBox(width: Space.s3),
                Expanded(
                  child: Semantics(
                    liveRegion: true,
                    child: BrandText(
                      stateText ?? '',
                      TypeScale.bodyL,
                      BrandGold.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: Space.s4),
          ],
          if (failed) ...[
            BrandText(
              l10n.secretShareFailed,
              TypeScale.body,
              BrandGold.textPrimary,
            ),
            const SizedBox(height: Space.s3),
          ],
          if (held == null)
            Row(
              children: [
                Expanded(
                  child: BrandButton(
                    label: has ? l10n.secretReplace : l10n.secretAdd,
                    kind: BrandButtonKind.outline,
                    leading: Icon(
                      has ? Icons.autorenew : Icons.add,
                      size: 20,
                      color: BrandGold.light,
                    ),
                    onPressed: busy ? null : onAdd,
                  ),
                ),
                if (has) ...[
                  const SizedBox(width: Space.s3),
                  Expanded(
                    child: BrandButton(
                      label: l10n.secretRemove,
                      kind: BrandButtonKind.outline,
                      leading: const Icon(
                        Icons.delete_outline,
                        size: 20,
                        color: BrandGold.light,
                      ),
                      onPressed: busy ? null : onRemove,
                    ),
                  ),
                ],
              ],
            ),
          if (has) ...[
            const SizedBox(height: Space.s5),
            _Heading(l10n.secretSharedWith),
            const SizedBox(height: Space.s2),
            if (status.shares.isEmpty)
              BrandText(
                l10n.secretNotShared,
                TypeScale.body,
                BrandGold.textSecondary,
              )
            else
              for (final s in status.shares)
                Padding(
                  padding: const EdgeInsets.only(bottom: Space.s2),
                  child: Row(
                    children: [
                      Expanded(
                        child: BrandText(
                          s.displayName,
                          TypeScale.bodyL,
                          BrandGold.textPrimary,
                        ),
                      ),
                      if (s.connectionId != null)
                        Semantics(
                          container: true,
                          button: true,
                          label: '${l10n.secretStopSharing}: ${s.displayName}',
                          excludeSemantics: true,
                          child: BrandTap(
                            radius: BorderRadius.circular(24),
                            onTap: busy || onWithdraw == null
                                ? null
                                : () => onWithdraw!(s.connectionId!),
                            child: Container(
                              constraints: const BoxConstraints(minHeight: 48),
                              alignment: Alignment.center,
                              padding: const EdgeInsets.symmetric(
                                horizontal: Space.s3,
                              ),
                              child: BrandText(
                                l10n.secretStopSharing,
                                TypeScale.label,
                                BrandGold.light,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
            const SizedBox(height: Space.s2),
            BrandText(
              status.state == SecretSparkState.approved
                  ? l10n.secretShareRowDetail
                  : l10n.secretShareNeedsApproval,
              TypeScale.caption,
              BrandGold.textSecondary,
            ),
          ],
          const SizedBox(height: Space.s3),
          BrandText(
            l10n.secretLimits,
            TypeScale.caption,
            BrandGold.textSecondary,
          ),
        ],
      ),
    );
  }
}

/// Bytes for a held pick, as the note expects them.
Uint8List heldBytes(List<int> bytes) => Uint8List.fromList(bytes);
