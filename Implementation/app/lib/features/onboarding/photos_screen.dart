/// PB — "Your photos".
///
/// The first thing in this product somebody uploads and **another person sees**.
/// Everything before it was answers and preferences, which are only ever shown
/// back as derived state.
///
/// **A photo waits for a human.** It arrives `pending_review`, and until a
/// reviewer approves it nobody else is served it — not a blurred version, not a
/// placeholder, nothing. This screen says that plainly to its owner, because a
/// photo that looks live but is not would be a lie about who can see them.
///
/// **It is not framed as a verification.** There is no Photo Verified in MVP
/// (CR-027 decision C, rule 64), so review is described as what it is: somebody
/// checking the photo before strangers see it. Calling it verification would
/// imply a concept that does not exist and that nothing here establishes.
///
/// **TWINNIN UI redesign §3.11 (2026-12-02).** The photos are a 3-column grid of portrait slots (six in all): a
/// filled slot shows the photo with its REAL review state as a chip over it (waiting / visible / not approved — the
/// existing copy, never inferred) and a 48 dp remove control; an empty slot is a gold "+" that opens the picker. The
/// "Add a photo" control stays beneath the grid, so adding never depends on finding an empty tile.
///
/// Signed URLs are short-lived and are never cached to disk (rule 47). The list
/// is re-fetched rather than remembered.
library;

import 'dart:typed_data';

import 'package:flutter/material.dart' show Icons;
import 'package:flutter/widgets.dart';

import '../../design/components/brand_gold.dart';
import '../../design/components/brand_step.dart';

import '../../design/components/pill.dart';
import '../../design/components/text.dart';
import '../../design/tokens/colours.dart';
import '../../design/tokens/shape.dart';
import '../../design/tokens/space.dart';
import '../../design/tokens/typography.dart';
import '../../domain/profile.dart';
import '../../l10n/app_localizations.dart';

class PhotosScreen extends StatelessWidget {
  const PhotosScreen({
    required this.photos,
    required this.onAdd,
    required this.onRemove,
    required this.onDone,
    this.notApproved = const [],
    this.featuredId,
    this.onFeature,
    this.onReplace,
    this.replaceFailed = false,
    this.onBack,
    this.busy = false,
    this.canAdd = true,
    this.failure,
    this.heldPhoto,
    this.onChooseAnother,
    this.onUseHeld,
    this.step,
    super.key,
  });

  /// ONBOARDING ONLY: (this step, all steps) from the profile flow — see `BrandStepScreen.step`. With it the action
  /// is Continue; without it (editing from You) it is Done.
  final (int, int)? step;

  /// CR-068: the bytes of a chosen photo the on-device check advised about, NOT yet uploaded. While set, the screen
  /// shows a neutral note in place of the featured photo: the person chooses another or uses it anyway (a human
  /// reviews it either way). Advisory only — see `domain/photo_screening.dart`.
  final List<int>? heldPhoto;
  final VoidCallback? onChooseAnother;
  final VoidCallback? onUseHeld;

  /// Live photos (waiting or approved), as the server serves them to their owner.
  final List<ProfilePhoto> photos;

  /// The owner's photos a reviewer did not approve — no image (it was deleted), a state only (owner, 2026-12-04).
  final List<NotApprovedPhoto> notApproved;

  /// The photo shown large. Null with no photos.
  final String? featuredId;
  final void Function(String mediaId)? onFeature;

  /// REPLACE a photo that is waiting for review or not approved (owner, 2026-12-04). Null where not offered.
  final void Function(String mediaId)? onReplace;

  /// The last replacement did not happen; the original is untouched.
  final bool replaceFailed;

  final VoidCallback onAdd;
  final void Function(String mediaId) onRemove;
  final VoidCallback onDone;
  final VoidCallback? onBack;
  final bool busy;

  /// False where this platform has no picker — desktop and web are review
  /// conveniences (rule 72), and an affordance that cannot work is not drawn.
  final bool canAdd;

  /// A failure this screen's own operation produced, said on this screen.
  final String? failure;

  bool get _hasApproved => photos.any((p) => p.state == MediaState.approved);

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final onboarding = step != null;
    final waiting = photos
        .where((p) => p.state == MediaState.pendingReview)
        .length;
    final held = heldPhoto;
    final adding = canAdd && !busy && held == null && photos.length < 6;

    // THE FEATURED PHOTO: the one just uploaded, or the one the person tapped. Its state is the SERVER's (never
    // inferred): waiting, approved, or not approved.
    // Without a choice (or with a stale one) it falls back to a photo that needs something: not approved, then
    // waiting, then the first.
    ProfilePhoto? featuredLive;
    NotApprovedPhoto? featuredRejected;
    for (final p in photos) {
      if (p.id == featuredId) featuredLive = p;
    }
    for (final r in notApproved) {
      if (r.id == featuredId) featuredRejected = r;
    }
    if (featuredLive == null && featuredRejected == null) {
      if (notApproved.isNotEmpty) {
        featuredRejected = notApproved.first;
      } else if (photos.isNotEmpty) {
        featuredLive = photos.firstWhere(
          (p) => p.state == MediaState.pendingReview,
          orElse: () => photos.first,
        );
      }
    }
    final shownId = featuredLive?.id ?? featuredRejected?.id;

    // ONE primary action. With nothing live there is nothing to continue with: the action adds a photo. With a photo
    // waiting, continuing is immediate — the wait is ours, not theirs (owner, 2026-12-04) — and the label says the
    // review carries on without them. Discover still needs an APPROVED photo; the server decides that, not this.
    final Widget primary;
    if (onboarding && photos.isEmpty) {
      primary = BrandButton(
        label: l10n.photosAdd,
        leading: const Icon(Icons.add, size: 24, color: BrandGold.onGold),
        onPressed: adding ? onAdd : null,
      );
    } else if (onboarding) {
      primary = BrandButton(
        // Owner, 2026-12-04 ("remove photo review friction"): a plain Continue. Registration never waits for a
        // moderator; review status lives in My Photos (from You), not here.
        label: l10n.profileContinue,
        trailing: const Icon(
          Icons.arrow_forward,
          size: 24,
          color: BrandGold.onGold,
        ),
        onPressed: busy ? null : onDone,
      );
    } else {
      primary = BrandButton(
        label: l10n.photosDone,
        onPressed: busy ? null : onDone,
      );
    }

    return BrandStepScreen(
      title: l10n.photosTitle,
      intro: l10n.photosWhy,
      step: step,
      onBack: onBack,
      action: SizedBox(width: double.infinity, child: primary),
      children: [
        if (failure != null) ...[
          TwinninText.body(failure!),
          const SizedBox(height: Space.s6),
        ],
        if (replaceFailed) ...[
          // Not a failure treatment of the person: a fact, and the reassurance that matters.
          Semantics(
            liveRegion: true,
            child: TwinninText.body(l10n.photosReplaceFailed),
          ),
          const SizedBox(height: Space.s6),
        ],

        if (held != null)
          HeldPhotoNote(
            bytes: held,
            onChooseAnother: busy ? null : onChooseAnother,
            onUse: busy ? null : onUseHeld,
          )
        else if (featuredLive != null || featuredRejected != null)
          _Featured(
            photo: featuredLive,
            notApproved: featuredRejected,
            onboarding: onboarding,
            onReplace:
                onReplace == null ||
                    busy ||
                    !canAdd ||
                    featuredLive?.state == MediaState.approved
                ? null
                : () => onReplace!(featuredLive?.id ?? featuredRejected!.id),
          )
        else
          // Onboarding's primary action already says "Add a photo"; editing from You has no such action, so the
          // hero carries its own visible button there.
          _EmptyHero(onAdd: adding ? onAdd : null, withButton: !onboarding),

        if (photos.isNotEmpty || notApproved.isNotEmpty) ...[
          const SizedBox(height: Space.s8),
          _PhotoGrid(
            photos: photos,
            notApproved: notApproved,
            selected: shownId,
            // In onboarding a live photo carries no review chip (owner, 2026-12-04); a NOT-APPROVED one still says so.
            showLiveState: !onboarding,
            onSelect: busy ? null : onFeature,
            onRemove: busy ? null : onRemove,
            onAdd: adding ? onAdd : null,
          ),
        ],

        // ADDING NEVER DEPENDS ON FINDING AN EMPTY TILE: the visible control stays beneath the grid.
        if (adding &&
            (photos.isNotEmpty || notApproved.isNotEmpty) &&
            held == null) ...[
          const SizedBox(height: Space.s5),
          Pill(
            label: l10n.photosAdd,
            emphasis: PillEmphasis.outlined,
            onPressed: onAdd,
          ),
        ],

        // MY PHOTOS ONLY (editing from You). In onboarding the review is not an interruption (owner, 2026-12-04);
        // the intro above already says, truthfully, that someone checks every photo before anyone else sees it.
        if (!onboarding && waiting > 0) ...[
          const SizedBox(height: Space.s6),
          TwinninText.caption(l10n.photosWaitingCount(waiting)),
        ],

        if (!onboarding && photos.isNotEmpty && !_hasApproved) ...[
          const SizedBox(height: Space.s3),
          // THE HONEST SENTENCE. Somebody who uploaded a photo and moved on
          // should know they are not discoverable yet, and why.
          TwinninText.caption(l10n.photosNoneApprovedYet),
        ],
      ],
    );
  }
}

/// The photo shown large, with its REAL review state and what that means for who can see it (owner, 2026-12-04).
class _Featured extends StatelessWidget {
  const _Featured({
    required this.photo,
    required this.notApproved,
    required this.onReplace,
    this.onboarding = false,
  });

  final ProfilePhoto? photo;
  final NotApprovedPhoto? notApproved;
  final VoidCallback? onReplace;

  /// Onboarding says only "Photo added" for a live photo (owner, 2026-12-04): a fact about the upload that implies
  /// nothing about who can see it. The review state is in My Photos. A NOT-APPROVED photo is never called "added".
  final bool onboarding;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final photo = this.photo;
    final (
      String status,
      String? note,
      IconData glyph,
    ) = switch (photo?.state) {
      MediaState.pendingReview || MediaState.approved when onboarding => (
        l10n.photosAdded,
        null,
        Icons.check_circle_outline,
      ),
      MediaState.approved => (
        l10n.photosStateApproved,
        l10n.photosApprovedNote,
        Icons.check_circle_outline,
      ),
      null when notApproved != null => (
        l10n.photosStateRejected,
        l10n.photosRejectedNote,
        Icons.info_outline,
      ),
      _ => (l10n.photosStateWaiting, l10n.photosOnlyYou, Icons.schedule),
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: LayoutBuilder(
            builder: (context, box) {
              final w = (box.maxWidth * 0.62).clamp(160.0, 260.0);
              return Container(
                width: w,
                height: w * 4 / 3,
                padding: const EdgeInsets.all(1.6),
                // The gold metal edge of the brand, around a photo — one of the four contents that may carry
                // `radius.object` (rule 22).
                decoration: BoxDecoration(
                  gradient: BrandGold.providerRing,
                  borderRadius: BorderRadius.circular(Radii.object + 1.6),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(Radii.object),
                  child: photo != null
                      ? Semantics(
                          image: true,
                          label: l10n.photosA11yItem(photo.slot + 1, status),
                          child: Image.network(
                            photo.url,
                            fit: BoxFit.cover,
                            excludeFromSemantics: true,
                            errorBuilder: (context, _, _) =>
                                const ColoredBox(color: BrandGold.card),
                          ),
                        )
                      // Not approved: the image was deleted at rejection, so there is nothing to show — a quiet
                      // frame, never red (rules 24, 36 in spirit: a review outcome is a fact, not a failure).
                      : const ColoredBox(
                          color: BrandGold.card,
                          child: Center(
                            child: Icon(
                              Icons.hide_image_outlined,
                              size: 44,
                              color: BrandGold.light,
                            ),
                          ),
                        ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: Space.s5),
        Semantics(
          liveRegion: true,
          container: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  ExcludeSemantics(
                    child: Icon(glyph, size: 22, color: BrandGold.light),
                  ),
                  const SizedBox(width: Space.s2),
                  Flexible(
                    child: BrandText(
                      status,
                      TypeScale.bodyL.copyWith(fontWeight: FontWeight.w600),
                      BrandGold.textPrimary,
                    ),
                  ),
                ],
              ),
              if (note != null) ...[
                const SizedBox(height: Space.s2),
                BrandText(
                  note,
                  TypeScale.body,
                  BrandGold.textSecondary,
                  align: TextAlign.center,
                ),
              ],
            ],
          ),
        ),
        if (onReplace != null) ...[
          const SizedBox(height: Space.s5),
          BrandButton(
            label: l10n.photosReplace,
            kind: BrandButtonKind.outline,
            leading: const Icon(
              Icons.autorenew,
              size: 22,
              color: BrandGold.light,
            ),
            onPressed: onReplace,
          ),
        ],
      ],
    );
  }
}

/// No photo yet: one large gold "+" frame that opens the picker.
class _EmptyHero extends StatelessWidget {
  const _EmptyHero({required this.onAdd, required this.withButton});

  final VoidCallback? onAdd;
  final bool withButton;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    return Column(
      children: [
        LayoutBuilder(
          builder: (context, box) {
            final w = (box.maxWidth * 0.62).clamp(160.0, 260.0);
            return SizedBox(
              width: w,
              height: w * 4 / 3,
              child: _EmptyTile(onAdd: onAdd, large: true),
            );
          },
        ),
        const SizedBox(height: Space.s4),
        TwinninText.caption(l10n.photosEmpty),
        if (withButton && onAdd != null) ...[
          const SizedBox(height: Space.s5),
          BrandButton(
            label: l10n.photosAdd,
            kind: BrandButtonKind.outline,
            onPressed: onAdd,
          ),
        ],
      ],
    );
  }
}

/// All the person's photos, three to a row: live ones with their state, not-approved ones as a quiet frame, and gold
/// "+" slots for the places left. Tapping a photo shows it large.
class _PhotoGrid extends StatelessWidget {
  const _PhotoGrid({
    required this.photos,
    required this.notApproved,
    required this.selected,
    required this.onSelect,
    required this.onRemove,
    required this.onAdd,
    this.showLiveState = true,
  });

  final List<ProfilePhoto> photos;
  final List<NotApprovedPhoto> notApproved;
  final String? selected;
  final bool showLiveState;
  final void Function(String mediaId)? onSelect;
  final void Function(String mediaId)? onRemove;
  final VoidCallback? onAdd;

  static const _slots = 6;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      const gap = Space.s3;
      final w = (box.maxWidth - gap * 2) / 3;
      final empty = (_slots - photos.length).clamp(0, _slots);
      Widget sized(Widget child) =>
          SizedBox(width: w, height: w * 4 / 3, child: child);
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [
          for (final p in photos)
            sized(
              _PhotoTile(
                photo: p,
                showState: showLiveState,
                selected: p.id == selected,
                onSelect: onSelect == null ? null : () => onSelect!(p.id),
                onRemove: onRemove == null ? null : () => onRemove!(p.id),
              ),
            ),
          for (final r in notApproved)
            sized(
              _PhotoTile(
                notApproved: r,
                selected: r.id == selected,
                onSelect: onSelect == null ? null : () => onSelect!(r.id),
                onRemove: onRemove == null ? null : () => onRemove!(r.id),
              ),
            ),
          for (var i = 0; i < empty; i++) sized(_EmptyTile(onAdd: onAdd)),
        ],
      );
    },
  );
}

class _PhotoTile extends StatelessWidget {
  const _PhotoTile({
    required this.selected,
    required this.onSelect,
    required this.onRemove,
    this.photo,
    this.notApproved,
    this.showState = true,
  });

  final ProfilePhoto? photo;
  final NotApprovedPhoto? notApproved;
  final bool showState;
  final bool selected;
  final VoidCallback? onSelect;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final photo = this.photo;
    final (status, glyph) = switch (photo?.state) {
      MediaState.approved => (l10n.photosStateApproved, Icons.check_circle),
      MediaState.removed => (l10n.photosStateRemoved, Icons.info_outline),
      null when notApproved != null => (
        l10n.photosStateRejected,
        Icons.info_outline,
      ),
      MediaState.rejected => (l10n.photosStateRejected, Icons.info_outline),
      _ => (l10n.photosStateWaiting, Icons.schedule),
    };
    final slot = photo?.slot ?? notApproved!.slot;

    return Semantics(
      label: l10n.photosA11yItem(slot + 1, status),
      button: onSelect != null,
      selected: selected,
      container: true,
      child: Stack(
        fit: StackFit.expand,
        children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onSelect,
            child: Container(
              // The shown-large photo carries the bright gold edge; the others a quiet one.
              padding: EdgeInsets.all(selected ? 2 : 1),
              decoration: BoxDecoration(
                color: selected ? BrandGold.light : BrandGold.cardEdge,
                borderRadius: BorderRadius.circular(Radii.object + 2),
              ),
              child: ClipRRect(
                // `radius.object` — permitted here because a photo is one of the
                // four content types that may carry it (rule 22).
                borderRadius: BorderRadius.circular(Radii.object),
                child: photo != null
                    ? Image.network(
                        photo.url,
                        fit: BoxFit.cover,
                        excludeFromSemantics: true,
                        // A signed URL expires. A photo that will not load is shown as an
                        // empty frame rather than a broken-image glyph, and the list is
                        // re-fetched on the next visit.
                        errorBuilder: (context, _, _) =>
                            const ColoredBox(color: BrandGold.card),
                      )
                    : const ColoredBox(
                        color: BrandGold.card,
                        child: Center(
                          child: Icon(
                            Icons.hide_image_outlined,
                            size: 28,
                            color: BrandGold.light,
                          ),
                        ),
                      ),
              ),
            ),
          ),
          // The review state, on a dark veil so it reads over any photo. Never red: a review outcome is a fact,
          // not a failure of the person.
          if (showState)
            Positioned(
              left: Space.s1,
              right: Space.s1,
              bottom: Space.s1,
              child: IgnorePointer(
                child: ExcludeSemantics(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: Space.s2,
                      vertical: Space.s1,
                    ),
                    decoration: BoxDecoration(
                      color: BrandGold.veil,
                      borderRadius: BorderRadius.circular(Radii.object),
                    ),
                    child: Row(
                      children: [
                        Icon(glyph, size: 14, color: BrandGold.light),
                        const SizedBox(width: Space.s1),
                        Expanded(
                          child: BrandText(
                            status,
                            TypeScale.caption,
                            BrandGold.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          if (onRemove != null)
            Positioned(
              top: 0,
              right: 0,
              child: Semantics(
                button: true,
                label: l10n.photosRemove,
                excludeSemantics: true,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onRemove,
                  // 48 dp to touch, a 30 dp circle to see.
                  child: SizedBox(
                    width: 48,
                    height: 48,
                    child: Center(
                      child: Container(
                        width: 30,
                        height: 30,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: BrandGold.veil,
                          border: Border.all(color: BrandGold.ring),
                        ),
                        child: const Icon(
                          Icons.close,
                          size: 16,
                          color: BrandGold.light,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// An empty slot: a gold "+" that opens the picker, or a quiet frame where adding is not possible right now.
class _EmptyTile extends StatelessWidget {
  const _EmptyTile({required this.onAdd, this.large = false});

  final VoidCallback? onAdd;
  final bool large;

  @override
  Widget build(BuildContext context) {
    final frame = Container(
      decoration: BoxDecoration(
        color: BrandGold.card,
        borderRadius: BorderRadius.circular(Radii.object),
        border: Border.all(
          color: onAdd == null ? BrandGold.cardEdge : BrandGold.ring,
          width: large ? 1.6 : 1,
        ),
      ),
      child: onAdd == null
          ? null
          : Center(
              child: Icon(
                Icons.add,
                size: large ? 48 : 30,
                color: BrandGold.light,
              ),
            ),
    );
    if (onAdd == null) return ExcludeSemantics(child: frame);
    return Semantics(
      button: true,
      label: L10n.of(context).photosAdd,
      excludeSemantics: true,
      child: BrandTap(
        radius: BorderRadius.circular(Radii.object),
        onTap: onAdd,
        child: frame,
      ),
    );
  }
}

/// CR-068 — the neutral note about a photo the on-device check advised about. NEVER a failure treatment (rules 24, 36
/// in spirit): no red, no warning glyph, no shake — the check can be wrong, and the person decides. The photo is shown so
/// they know which one is meant; it has not been uploaded.
class HeldPhotoNote extends StatelessWidget {
  const HeldPhotoNote({
    required this.bytes,
    required this.onChooseAnother,
    required this.onUse,
    super.key,
  });

  final List<int> bytes;
  final VoidCallback? onChooseAnother;
  final VoidCallback? onUse;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              image: true,
              label: l10n.photoCheckPreview,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(Radii.object),
                child: SizedBox(
                  width: 72,
                  height: 96,
                  child: Image.memory(
                    Uint8List.fromList(bytes),
                    fit: BoxFit.cover,
                    excludeFromSemantics: true,
                    errorBuilder: (context, _, _) => const SizedBox.shrink(),
                  ),
                ),
              ),
            ),
            const SizedBox(width: Space.s4),
            Expanded(
              child: Semantics(
                liveRegion: true,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TwinninText.body(l10n.photoCheckTitle),
                    const SizedBox(height: Space.s2),
                    TwinninText.caption(l10n.photoCheckBody),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: Space.s5),
        Pill(
          label: l10n.photoCheckChooseAnother,
          emphasis: PillEmphasis.outlined,
          onPressed: onChooseAnother,
        ),
        const SizedBox(height: Space.s3),
        Pill(
          label: l10n.photoCheckUseAnyway,
          emphasis: PillEmphasis.quiet,
          onPressed: onUse,
        ),
      ],
    );
  }
}
