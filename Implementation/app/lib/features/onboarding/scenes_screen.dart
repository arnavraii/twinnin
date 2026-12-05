/// CHEMISTRY THEATRE onboarding (owner's design spec, 2026-12-05, pages 7 and 8).
///
///   * [StoryOverviewScreen] — "Build your story.": a gold trail with three stops (First Impression, Beyond the Photo,
///     Let's Connect) and the three parts (Your Scenes, Your Moments, Your Preview), with the SERVER's real progress
///     (CR-075). Shown once, at the start of the photo step; it is not a new step in the sequence.
///   * [ScenesScreen] — "Your Scenes": the six portrait slots (the shared [PhotoGridEditor]: view, replace, remove, set
///     as opening scene, reorder), "Photos: X/6" from the server, and one action — add a scene until the server counts
///     six, then continue building.
library;

import 'package:flutter/material.dart' show Icons;
import 'package:flutter/widgets.dart';

import '../../design/components/brand_gold.dart';
import '../../design/components/brand_step.dart';
import '../../design/components/theatre.dart';
import '../../design/tokens/colours.dart';
import '../../design/tokens/space.dart';
import '../../design/tokens/typography.dart';
import '../../domain/profile.dart';
import '../../l10n/app_localizations.dart';
import '../account/my_photos_screen.dart';

class StoryOverviewScreen extends StatelessWidget {
  const StoryOverviewScreen({
    required this.onStart,
    this.requirements,
    this.step,
    this.onBack,
    super.key,
  });

  final VoidCallback onStart;
  final ProfileRequirements? requirements;
  final (int, int)? step;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final r = requirements;
    final parts = [
      (l10n.storyChapterFirst, l10n.storyOverviewScenes, l10n.storyOverviewScenesBody, Icons.photo_library_outlined),
      (l10n.storyChapterBeyond, l10n.storyOverviewMoments, l10n.storyOverviewMomentsBody, Icons.format_quote),
      (l10n.storyChapterConnect, l10n.storyOverviewPreview, l10n.storyOverviewPreviewBody, Icons.auto_stories_outlined),
    ];
    return BrandStepScreen(
      title: l10n.storyOverviewTitle,
      goldWords: 1,
      intro: l10n.storyOverviewBody,
      step: step,
      onBack: onBack,
      scene: TheatreScene.trail,
      action: BrandButton(label: l10n.storyOverviewStart, onPressed: onStart),
      children: [
        for (final (i, (chapter, title, body, icon)) in parts.indexed) ...[
          _Stop(index: i + 1, chapter: chapter, title: title, body: body, icon: icon),
          const SizedBox(height: Space.s5),
        ],
        if (r != null) ...[
          const SizedBox(height: Space.s2),
          // REAL progress, the server's counts — never an invented percentage.
          BrandText(
            '${l10n.requirementsPhotos(r.photosCounted, r.minPhotos)}  ·  '
            '${l10n.requirementsQuestions(r.answers, r.minAnswers)}',
            TypeScale.label,
            BrandGold.champagneSolid,
          ),
        ],
      ],
    );
  }
}

/// One stop on the trail: the chapter marker, the part's name and one line. Editorial, not a card.
class _Stop extends StatelessWidget {
  const _Stop({
    required this.index,
    required this.chapter,
    required this.title,
    required this.body,
    required this.icon,
  });

  final int index;
  final String chapter;
  final String title;
  final String body;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Padding(
        padding: const EdgeInsets.only(top: Space.s1),
        child: Icon(icon, size: 22, color: BrandGold.mid),
      ),
      const SizedBox(width: Space.s4),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TheatreChapterMarker(index: index, total: 3, label: chapter),
            const SizedBox(height: Space.s1),
            BrandText(title, TypeScale.displayM, BrandGold.headlineIvory, isDisplay: true, header: true),
            const SizedBox(height: Space.s1),
            BrandText(body, TypeScale.body, BrandGold.textSecondary),
          ],
        ),
      ),
    ],
  );
}

class ScenesScreen extends StatelessWidget {
  const ScenesScreen({
    required this.photos,
    required this.onAdd,
    required this.onRemove,
    required this.onReplace,
    required this.onReorder,
    required this.onContinue,
    this.notApproved = const [],
    this.requirements,
    this.busy = false,
    this.failure,
    this.replaceFailed = false,
    this.orderFailed = false,
    this.step,
    this.onBack,
    super.key,
  });

  final List<ProfilePhoto> photos;
  final List<NotApprovedPhoto> notApproved;
  final VoidCallback onAdd;
  final void Function(String mediaId) onRemove;
  final void Function(String mediaId) onReplace;
  final void Function(List<String> order) onReorder;
  final VoidCallback onContinue;
  final ProfileRequirements? requirements;
  final bool busy;
  final String? failure;
  final bool replaceFailed;
  final bool orderFailed;
  final (int, int)? step;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final r = requirements;
    final met = r?.photosMet ?? false;
    return BrandStepScreen(
      title: l10n.scenesTitle,
      goldWords: 1,
      intro: l10n.scenesIntro,
      step: step,
      onBack: onBack,
      scene: TheatreScene.filmstrip,
      // ONE action: add a scene until the server counts six (waiting photos count), then continue building.
      action: met
          ? BrandButton(
              label: l10n.scenesContinue,
              trailing: const Icon(Icons.arrow_forward, size: 24, color: BrandGold.onGold),
              onPressed: busy ? null : onContinue,
            )
          : BrandButton(
              label: l10n.scenesAdd,
              leading: const Icon(Icons.add, size: 24, color: BrandGold.onGold),
              onPressed: busy || photos.length >= 6 ? null : onAdd,
            ),
      children: [
        if (r != null) ...[
          Semantics(
            liveRegion: true,
            child: Row(
              children: [
                BrandText(
                  l10n.requirementsPhotos(r.photosCounted, r.minPhotos),
                  TypeScale.label,
                  BrandGold.textPrimary,
                ),
                const SizedBox(width: Space.s3),
                Expanded(child: TheatreGoldLine(value: r.minPhotos == 0 ? 1 : r.photosCounted / r.minPhotos)),
              ],
            ),
          ),
          const SizedBox(height: Space.s5),
        ],
        PhotoGridEditor(
          photos: photos,
          notApproved: notApproved,
          busy: busy,
          failure: failure,
          replaceFailed: replaceFailed,
          orderFailed: orderFailed,
          onAdd: onAdd,
          onRemove: onRemove,
          onReplace: onReplace,
          onReorder: onReorder,
          minPhotos: r?.minPhotos,
        ),
      ],
    );
  }
}
