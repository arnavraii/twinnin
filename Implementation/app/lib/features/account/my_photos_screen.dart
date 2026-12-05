/// AC-03 — My Photos (You tab), redesigned (owner, 2026-12-04).
///
/// A responsive grid, not one oversized photo: the MAIN photo is the first tile and says so; every photo can be
/// opened for its details and actions (Make main photo, Move earlier / later, Replace, Remove); a live photo can be
/// held and dragged to reorder. Review status is a SMALL indicator on the tile ("Pending review" / "Not approved") —
/// the full explanation appears only when that photo is opened. There is no review sentence on the page.
///
/// NOTHING HERE DECIDES ANYTHING (rule 6). The order is saved by `media-reorder` and is never approval; another person
/// is served APPROVED photos only, in that order (`app.servable_media`). Replace goes through the same server swap as
/// onboarding (0124) and inherits nothing; PhotoGuard still screens every pick on the device first (CR-068).
///
/// Onboarding's photo step is `PhotosScreen` and is deliberately untouched by this screen.
library;

import 'dart:async';

import 'package:flutter/material.dart'
    show Icons, Material, MaterialType, showModalBottomSheet;
import 'package:flutter/widgets.dart';

import '../../design/components/brand_gold.dart';
import '../../design/surface.dart';
import '../../design/tokens/colours.dart';
import '../../design/tokens/shape.dart';
import '../../design/tokens/space.dart';
import '../../design/tokens/typography.dart';
import '../../domain/profile.dart';
import '../../l10n/app_localizations.dart';

/// The server's limit on live public photos (`app.claim_media_slot`). Shown, never decided, here.
const maxPublicPhotos = 6;

class MyPhotosScreen extends StatelessWidget {
  const MyPhotosScreen({
    required this.photos,
    required this.onAdd,
    required this.onRemove,
    required this.onReplace,
    required this.onReorder,
    required this.onBack,
    this.notApproved = const [],
    this.busy = false,
    this.canAdd = true,
    this.replaceFailed = false,
    this.orderFailed = false,
    this.failure,
    super.key,
  });

  /// Live photos (waiting or approved) in their order; the first is the main photo.
  final List<ProfilePhoto> photos;

  /// Photos a reviewer did not approve: a state only, no image (it was deleted at rejection).
  final List<NotApprovedPhoto> notApproved;

  final VoidCallback onAdd;
  final void Function(String mediaId) onRemove;
  final void Function(String mediaId) onReplace;

  /// The full new order of the live photos.
  final void Function(List<String> order) onReorder;
  final VoidCallback onBack;

  final bool busy;
  final bool canAdd;
  final bool replaceFailed;
  final bool orderFailed;
  final String? failure;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final adding = canAdd && !busy && photos.length < maxPublicPhotos;

    // Every screen declares its surface class (M3-Surface-Luminance-Strategy §2): shared design-system pieces read it.
    // Same as BrandStepScreen: Workshop, dark.
    return SurfaceScope(
      surface: Surface.resolve(
        surfaceClass: SurfaceClass.workshop,
        systemBrightness: Brightness.dark,
      ),
      child: Material(
        type: MaterialType.transparency,
        child: BrandFrame(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // HEADER: back, the two-tone title and the count, inside the gutter — nothing reaches the screen edge.
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  Space.s2,
                  Space.s2,
                  Layout.gutter,
                  0,
                ),
                child: Row(
                  children: [
                    BrandBack(onBack: onBack),
                    const SizedBox(width: Space.s2),
                    Expanded(
                      child: BrandTwoToneTitle(
                        l10n.myPhotosTitle,
                        goldWords: 1,
                        align: TextAlign.start,
                      ),
                    ),
                    BrandText(
                      l10n.myPhotosCount(photos.length, maxPublicPhotos),
                      TypeScale.label,
                      BrandGold.textSecondary,
                    ),
                  ],
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(
                    Layout.gutter,
                    Space.s5,
                    Layout.gutter,
                    Space.s5,
                  ),
                  child: PhotoGridEditor(
                    photos: photos,
                    notApproved: notApproved,
                    busy: busy,
                    canAdd: canAdd,
                    replaceFailed: replaceFailed,
                    orderFailed: orderFailed,
                    failure: failure,
                    onAdd: onAdd,
                    onRemove: onRemove,
                    onReplace: onReplace,
                    onReorder: onReorder,
                  ),
                ),
              ),
              // BOTTOM: one action, inside the gutter and above the gesture bar (BrandFrame's SafeArea).
              if (canAdd && photos.length < maxPublicPhotos)
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    Layout.gutter,
                    Space.s2,
                    Layout.gutter,
                    Space.s4,
                  ),
                  child: BrandButton(
                    label: l10n.photosAdd,
                    leading: const Icon(
                      Icons.add,
                      size: 24,
                      color: BrandGold.onGold,
                    ),
                    onPressed: adding ? onAdd : null,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// THE PUBLIC-PHOTO EDITOR, shared by My Photos and the unified Edit Your Story screen (owner, 2026-12-05) — one
/// implementation of add / replace / remove / reorder / main photo, never two. Tapping a photo opens its actions (View,
/// Set as main, Move earlier / later, Replace, Remove); Remove asks "Update your photo?" first. Drag-and-drop reorders;
/// the Move actions are the same reorder without a gesture (rule 79's principle). Nothing here decides anything: the
/// server saves the order (`media-reorder`) and serves APPROVED photos only, in that order.
class PhotoGridEditor extends StatelessWidget {
  const PhotoGridEditor({
    required this.photos,
    required this.onAdd,
    required this.onRemove,
    required this.onReplace,
    required this.onReorder,
    this.notApproved = const [],
    this.busy = false,
    this.canAdd = true,
    this.replaceFailed = false,
    this.orderFailed = false,
    this.failure,
    this.minPhotos,
    super.key,
  });

  final List<ProfilePhoto> photos;
  final List<NotApprovedPhoto> notApproved;
  final VoidCallback onAdd;

  /// CR-075: the server's minimum. Removing a photo that would take the person below it explains that a replacement
  /// is needed to stay in Discover. Null where the server did not say.
  final int? minPhotos;
  final void Function(String mediaId) onRemove;
  final void Function(String mediaId) onReplace;
  final void Function(List<String> order) onReorder;
  final bool busy;
  final bool canAdd;
  final bool replaceFailed;
  final bool orderFailed;
  final String? failure;

  List<String> get _order => [for (final p in photos) p.id];

  void _move(String id, int by) {
    final ids = _order;
    final from = ids.indexOf(id);
    final to = from + by;
    if (from < 0 || to < 0 || to >= ids.length) return;
    ids
      ..removeAt(from)
      ..insert(to, id);
    onReorder(ids);
  }

  void _makeMain(String id) => onReorder([
    id,
    for (final x in _order)
      if (x != id) x,
  ]);

  void _dropOn(String dragged, String target) {
    if (dragged == target) return;
    final ids = _order..remove(dragged);
    ids.insert(_order.indexOf(target), dragged);
    onReorder(ids);
  }

  /// Replace is offered where the server allows it: a photo waiting for review or not approved (0124).
  bool _canReplace(ProfilePhoto? photo, NotApprovedPhoto? rejected) =>
      canAdd && (rejected != null || photo?.state == MediaState.pendingReview);

  /// "Update your photo?" — Replace (where allowed), Remove, Cancel. Removing the ONLY approved photo says what it
  /// means: readiness needs one approved photo, so the profile leaves Discover until another is approved.
  Future<void> _confirmRemove(
    BuildContext context, {
    ProfilePhoto? photo,
    NotApprovedPhoto? rejected,
  }) {
    final id = photo?.id ?? rejected!.id;
    final lastApproved =
        photo?.state == MediaState.approved &&
        photos.where((p) => p.state == MediaState.approved).length == 1;
    // A live photo removed when the person has no more than the minimum: they would fall below it (CR-075).
    final min = minPhotos;
    final required = photo != null && min != null && photos.length <= min;
    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0x00000000),
      barrierColor: BrandGold.veil,
      builder: (sheetContext) {
        void then(VoidCallback act) {
          Navigator.of(sheetContext).pop();
          act();
        }

        return PhotoUpdateDialog(
          lastApproved: lastApproved,
          requiredMinimum: required ? min : null,
          onReplace: _canReplace(photo, rejected)
              ? () => then(() => onReplace(id))
              : null,
          onRemove: () => then(() => onRemove(id)),
          onCancel: () => Navigator.of(sheetContext).pop(),
        );
      },
    );
  }

  Future<void> _view(BuildContext context, ProfilePhoto photo) =>
      Navigator.of(context).push(
        PageRouteBuilder<void>(
          opaque: false,
          barrierColor: BrandGold.veil,
          pageBuilder: (routeContext, _, _) => _PhotoViewer(
            url: photo.url,
            onClose: () => Navigator.of(routeContext).maybePop(),
          ),
        ),
      );

  Future<void> _open(
    BuildContext context, {
    ProfilePhoto? photo,
    NotApprovedPhoto? rejected,
  }) => showModalBottomSheet<void>(
    context: context,
    backgroundColor: const Color(0x00000000),
    barrierColor: BrandGold.veil,
    isScrollControlled: true,
    builder: (sheetContext) {
      void then(VoidCallback act) {
        Navigator.of(sheetContext).pop();
        act();
      }

      final index = photo == null ? -1 : _order.indexOf(photo.id);
      return _PhotoSheet(
        photo: photo,
        rejected: rejected,
        isMain: index == 0,
        canMoveEarlier: index > 0,
        canMoveLater: index >= 0 && index < photos.length - 1,
        canReplace: _canReplace(photo, rejected),
        onView: photo == null ? null : () => then(() => _view(context, photo)),
        onMakeMain: () => then(() => _makeMain(photo!.id)),
        onMoveEarlier: () => then(() => _move(photo!.id, -1)),
        onMoveLater: () => then(() => _move(photo!.id, 1)),
        onReplace: () => then(() => onReplace(photo?.id ?? rejected!.id)),
        onRemove: () => then(
          () => _confirmRemove(context, photo: photo, rejected: rejected),
        ),
      );
    },
  );

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final adding = canAdd && !busy && photos.length < maxPublicPhotos;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final line in [
          ?failure,
          if (replaceFailed) l10n.photosReplaceFailed,
          if (orderFailed) l10n.myPhotosOrderFailed,
        ]) ...[
          Semantics(
            liveRegion: true,
            child: BrandText(line, TypeScale.body, BrandGold.textPrimary),
          ),
          const SizedBox(height: Space.s4),
        ],
        _Grid(
          photos: photos,
          notApproved: notApproved,
          busy: busy,
          onOpenPhoto: (p) => _open(context, photo: p),
          onOpenRejected: (r) => _open(context, rejected: r),
          onDrop: busy ? null : _dropOn,
          onAdd: adding ? onAdd : null,
        ),
        if (photos.length > 1) ...[
          const SizedBox(height: Space.s4),
          BrandText(
            l10n.myPhotosHint,
            TypeScale.caption,
            BrandGold.textSecondary,
            align: TextAlign.center,
          ),
        ],
      ],
    );
  }
}

/// "Update your photo?" (owner copy, 2026-12-05): Replace where the server allows it, Remove, Cancel.
class PhotoUpdateDialog extends StatelessWidget {
  const PhotoUpdateDialog({
    required this.onRemove,
    required this.onCancel,
    this.onReplace,
    this.lastApproved = false,
    this.requiredMinimum,
    super.key,
  });

  final VoidCallback? onReplace;
  final VoidCallback onRemove;
  final VoidCallback onCancel;

  /// The photo is the person's only approved one: say what removing it means.
  final bool lastApproved;

  /// CR-075: removing this photo takes the person below the server's minimum — say a replacement is needed to stay in
  /// Discover. Takes the place of [lastApproved]'s line, which says less.
  final int? requiredMinimum;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    return Container(
      decoration: const BoxDecoration(
        color: BrandGold.black,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        border: Border(top: BorderSide(color: BrandGold.ring)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            Layout.gutter,
            Space.s6,
            Layout.gutter,
            Space.s4,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              BrandText(
                l10n.photoUpdateTitle,
                TypeScale.title,
                BrandGold.textPrimary,
                header: true,
                align: TextAlign.center,
              ),
              const SizedBox(height: Space.s2),
              BrandText(
                l10n.photoUpdateBody,
                TypeScale.body,
                BrandGold.textSecondary,
                align: TextAlign.center,
              ),
              if (requiredMinimum != null || lastApproved) ...[
                const SizedBox(height: Space.s3),
                Semantics(
                  liveRegion: true,
                  child: BrandText(
                    requiredMinimum != null
                        ? l10n.photoUpdateRequired(requiredMinimum!)
                        : l10n.photoUpdateLastApproved,
                    TypeScale.body,
                    BrandGold.textPrimary,
                    align: TextAlign.center,
                  ),
                ),
              ],
              const SizedBox(height: Space.s5),
              if (onReplace != null) ...[
                BrandButton(
                  label: l10n.photosReplace,
                  leading: const Icon(
                    Icons.autorenew,
                    size: 22,
                    color: BrandGold.onGold,
                  ),
                  onPressed: onReplace,
                ),
                const SizedBox(height: Space.s3),
              ],
              BrandButton(
                label: l10n.photosRemove,
                kind: BrandButtonKind.outline,
                leading: const Icon(
                  Icons.delete_outline,
                  size: 22,
                  color: BrandGold.light,
                ),
                onPressed: onRemove,
              ),
              const SizedBox(height: Space.s2),
              Semantics(
                button: true,
                child: BrandTap(
                  radius: BorderRadius.circular(24),
                  onTap: onCancel,
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 48),
                    alignment: Alignment.center,
                    child: BrandText(
                      l10n.photoUpdateCancel,
                      TypeScale.label,
                      BrandGold.light,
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
}

/// One photo, large, over a veil — tap or Back to close. The owner's own photo only.
class _PhotoViewer extends StatelessWidget {
  const _PhotoViewer({required this.url, required this.onClose});

  final String url;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onClose,
    child: SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(Layout.gutter),
        child: Center(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(Radii.object),
            child: Image.network(
              url,
              fit: BoxFit.contain,
              excludeFromSemantics: true,
              errorBuilder: (context, _, _) => const SizedBox(
                width: 240,
                height: 320,
                child: ColoredBox(color: BrandGold.card),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// Three portrait tiles to a row, sized from the width actually available: live photos in order (the first marked
/// Main photo), then not-approved ones, then "+" places.
class _Grid extends StatelessWidget {
  const _Grid({
    required this.photos,
    required this.notApproved,
    required this.busy,
    required this.onOpenPhoto,
    required this.onOpenRejected,
    required this.onDrop,
    required this.onAdd,
  });

  final List<ProfilePhoto> photos;
  final List<NotApprovedPhoto> notApproved;
  final bool busy;
  final void Function(ProfilePhoto) onOpenPhoto;
  final void Function(NotApprovedPhoto) onOpenRejected;
  final void Function(String dragged, String target)? onDrop;
  final VoidCallback? onAdd;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      const gap = Space.s3;
      final w = (box.maxWidth - gap * 2) / 3;
      final h = w * 4 / 3;
      // SIX PLACES IN ALL on screen: a not-approved photo shows in one until it is replaced or removed.
      final empty = (maxPublicPhotos - photos.length - notApproved.length)
          .clamp(0, maxPublicPhotos);
      Widget sized(Widget child) => SizedBox(width: w, height: h, child: child);
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [
          for (var i = 0; i < photos.length; i++)
            sized(
              _Draggable(
                id: photos[i].id,
                size: Size(w, h),
                onDrop: onDrop,
                child: _Tile(
                  position: i + 1,
                  url: photos[i].url,
                  isMain: i == 0,
                  state: photos[i].state,
                  onOpen: busy ? null : () => onOpenPhoto(photos[i]),
                ),
              ),
            ),
          for (final r in notApproved)
            sized(
              _Tile(
                position: r.slot + 1,
                url: null,
                isMain: false,
                state: MediaState.rejected,
                onOpen: busy ? null : () => onOpenRejected(r),
              ),
            ),
          for (var i = 0; i < empty; i++) sized(_AddTile(onAdd: onAdd)),
        ],
      );
    },
  );
}

/// Hold and drag a live photo onto another to put it there. The sheet's Move / Make main are the same reorder without
/// a gesture (rule 79's principle: every gesture has a non-gesture equivalent on the same path).
class _Draggable extends StatelessWidget {
  const _Draggable({
    required this.id,
    required this.size,
    required this.onDrop,
    required this.child,
  });

  final String id;
  final Size size;
  final void Function(String dragged, String target)? onDrop;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (onDrop == null) return child;
    return DragTarget<String>(
      onWillAcceptWithDetails: (d) => d.data != id,
      onAcceptWithDetails: (d) => onDrop!(d.data, id),
      builder: (context, candidates, _) => LongPressDraggable<String>(
        data: id,
        feedback: SizedBox.fromSize(
          size: size,
          child: Opacity(opacity: 0.9, child: child),
        ),
        childWhenDragging: Opacity(opacity: 0.3, child: child),
        // The drop highlight is drawn OVER the tile, never as a border that would shrink it out of line.
        child: Container(
          foregroundDecoration: candidates.isEmpty
              ? null
              : BoxDecoration(
                  borderRadius: BorderRadius.circular(Radii.object + 2),
                  border: Border.all(color: BrandGold.light, width: 2),
                ),
          child: child,
        ),
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.position,
    required this.url,
    required this.isMain,
    required this.state,
    required this.onOpen,
  });

  final int position;
  final String? url;
  final bool isMain;
  final MediaState? state;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final url = this.url;
    // SMALL indicators only (owner, 2026-12-04): approved needs none; waiting and not approved say so in a chip.
    final String? chip = switch (state) {
      MediaState.pendingReview => l10n.myPhotosChipPending,
      MediaState.rejected => l10n.myPhotosChipRejected,
      _ => null,
    };
    final spoken = [
      if (isMain) l10n.myPhotosMain,
      chip ?? l10n.photosStateApproved,
    ].join(', ');

    return Semantics(
      label: l10n.photosA11yItem(position, spoken),
      hint: l10n.myPhotosOpen(position),
      button: onOpen != null,
      container: true,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onOpen,
        child: Container(
          // The main photo carries the bright gold metal edge; the others a quiet one.
          padding: EdgeInsets.all(isMain ? 2 : 1),
          decoration: BoxDecoration(
            gradient: isMain ? BrandGold.providerRing : null,
            color: isMain ? null : BrandGold.cardEdge,
            borderRadius: BorderRadius.circular(Radii.object + 2),
          ),
          child: ClipRRect(
            // `radius.object` — a photo is one of the four contents that may carry it (rule 22).
            borderRadius: BorderRadius.circular(Radii.object),
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (url != null)
                  Image.network(
                    url,
                    fit: BoxFit.cover,
                    excludeFromSemantics: true,
                    // Decode at tile size, not at the photo's full resolution.
                    cacheWidth: 360,
                    errorBuilder: (context, _, _) =>
                        const ColoredBox(color: BrandGold.card),
                  )
                else
                  // Not approved: the image was deleted at rejection — a quiet frame, never red (rules 24, 36).
                  const ColoredBox(
                    color: BrandGold.card,
                    child: Center(
                      child: Icon(
                        Icons.hide_image_outlined,
                        size: 28,
                        color: BrandGold.light,
                      ),
                    ),
                  ),
                if (isMain)
                  Positioned(
                    left: Space.s1,
                    right: Space.s1,
                    top: Space.s1,
                    // Never clipped by its tile: it scales down to fit ("Opening scene" is longer than the old label).
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: _Chip(
                          text: l10n.myPhotosMain,
                          glyph: Icons.star_rounded,
                          gold: true,
                        ),
                      ),
                    ),
                  ),
                if (chip != null)
                  Positioned(
                    left: Space.s1,
                    right: Space.s1,
                    bottom: Space.s1,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: _Chip(text: chip),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A small label over a photo, always on a dark veil (rule 26: text over media sits on a scrim).
class _Chip extends StatelessWidget {
  const _Chip({required this.text, this.glyph, this.gold = false});

  final String text;
  final IconData? glyph;
  final bool gold;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: Space.s2, vertical: 3),
    decoration: ShapeDecoration(
      color: gold ? null : BrandGold.veil,
      gradient: gold ? BrandGold.sheen : null,
      shape: const StadiumBorder(),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (glyph != null) ...[
          Icon(
            glyph,
            size: 12,
            color: gold ? BrandGold.onGold : BrandGold.light,
          ),
          const SizedBox(width: 3),
        ],
        Flexible(
          child: BrandText(
            text,
            TypeScale.caption.copyWith(fontWeight: FontWeight.w600),
            gold ? BrandGold.onGold : BrandGold.textPrimary,
          ),
        ),
      ],
    ),
  );
}

class _AddTile extends StatelessWidget {
  const _AddTile({required this.onAdd});

  final VoidCallback? onAdd;

  @override
  Widget build(BuildContext context) {
    final frame = Container(
      decoration: BoxDecoration(
        color: BrandGold.card,
        borderRadius: BorderRadius.circular(Radii.object),
        border: Border.all(
          color: onAdd == null ? BrandGold.cardEdge : BrandGold.ring,
        ),
      ),
      child: onAdd == null
          ? null
          : const Center(
              child: Icon(Icons.add, size: 30, color: BrandGold.light),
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

/// One photo opened: the larger image, its full review detail (only here — never on the page), and its actions.
class _PhotoSheet extends StatelessWidget {
  const _PhotoSheet({
    required this.photo,
    required this.rejected,
    required this.isMain,
    required this.canMoveEarlier,
    required this.canMoveLater,
    required this.canReplace,
    required this.onView,
    required this.onMakeMain,
    required this.onMoveEarlier,
    required this.onMoveLater,
    required this.onReplace,
    required this.onRemove,
  });

  final ProfilePhoto? photo;
  final NotApprovedPhoto? rejected;
  final bool isMain;
  final bool canMoveEarlier;
  final bool canMoveLater;
  final bool canReplace;
  final VoidCallback? onView;
  final VoidCallback onMakeMain;
  final VoidCallback onMoveEarlier;
  final VoidCallback onMoveLater;
  final VoidCallback onReplace;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final photo = this.photo;
    final state = photo?.state ?? MediaState.rejected;
    final (String status, String note, IconData glyph) = switch (state) {
      MediaState.approved => (
        l10n.photosStateApproved,
        l10n.photosApprovedNote,
        Icons.check_circle_outline,
      ),
      MediaState.rejected => (
        l10n.myPhotosChipRejected,
        l10n.photosRejectedNote,
        Icons.info_outline,
      ),
      _ => (
        l10n.myPhotosChipPending,
        isMain
            ? '${l10n.photosOnlyYou} ${l10n.myPhotosMainPendingNote}'
            : l10n.photosOnlyYou,
        Icons.schedule,
      ),
    };

    Widget action(String label, IconData icon, VoidCallback onTap) => Padding(
      padding: const EdgeInsets.only(top: Space.s3),
      child: BrandButton(
        label: label,
        kind: BrandButtonKind.outline,
        leading: Icon(icon, size: 22, color: BrandGold.light),
        onPressed: onTap,
      ),
    );

    return Container(
      decoration: const BoxDecoration(
        color: BrandGold.black,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        border: Border(top: BorderSide(color: BrandGold.ring)),
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            Layout.gutter,
            Space.s5,
            Layout.gutter,
            Space.s4,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: SizedBox(
                  width: 150,
                  height: 200,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(Radii.object),
                    child: photo != null
                        ? Image.network(
                            photo.url,
                            fit: BoxFit.cover,
                            excludeFromSemantics: true,
                            errorBuilder: (context, _, _) =>
                                const ColoredBox(color: BrandGold.card),
                          )
                        : const ColoredBox(
                            color: BrandGold.card,
                            child: Center(
                              child: Icon(
                                Icons.hide_image_outlined,
                                size: 40,
                                color: BrandGold.light,
                              ),
                            ),
                          ),
                  ),
                ),
              ),
              const SizedBox(height: Space.s4),
              Semantics(
                container: true,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        ExcludeSemantics(
                          child: Icon(glyph, size: 20, color: BrandGold.light),
                        ),
                        const SizedBox(width: Space.s2),
                        Flexible(
                          child: BrandText(
                            isMain ? '${l10n.myPhotosMain} · $status' : status,
                            TypeScale.bodyL.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                            BrandGold.textPrimary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: Space.s2),
                    BrandText(
                      note,
                      TypeScale.body,
                      BrandGold.textSecondary,
                      align: TextAlign.center,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: Space.s3),
              if (onView != null)
                action(l10n.photoActionView, Icons.zoom_out_map, onView!),
              if (photo != null && !isMain)
                action(
                  l10n.myPhotosMakeMain,
                  Icons.star_outline_rounded,
                  onMakeMain,
                ),
              if (canMoveEarlier)
                action(
                  l10n.myPhotosMoveEarlier,
                  Icons.arrow_back,
                  onMoveEarlier,
                ),
              if (canMoveLater)
                action(
                  l10n.myPhotosMoveLater,
                  Icons.arrow_forward,
                  onMoveLater,
                ),
              if (canReplace)
                action(l10n.photosReplace, Icons.autorenew, onReplace),
              action(l10n.photosRemove, Icons.delete_outline, onRemove),
            ],
          ),
        ),
      ),
    );
  }
}
