/// The top of the You tab — TWINNIN UI redesign §3.4 (2026-12-01).
///
/// The person, as they set themselves up: their own first photo (their OWN view, so a photo still waiting for review
/// shows to them — it is theirs to see, never anyone else's), their display name and Spark Line as the server holds
/// them. Nothing is computed here: no completion percentage, no metrics, no badge, no "verified" (photo and identity
/// verification are not offered — rule 64) — the name and line come from `account-settings`, the photo from
/// `media-list`, and while either is loading the space is simply quieter.
///
/// **Profile Dashboard (2026-12-10):** centred; a thin gold ring; the pencil on the photo opens EDIT STORY.
library;

import 'package:flutter/material.dart' show Icons;
import 'package:flutter/widgets.dart';

import '../../design/components/brand_gold.dart';
import '../../design/tokens/colours.dart';
import '../../design/tokens/space.dart';
import '../../design/tokens/typography.dart';
import '../../domain/account.dart';
import '../../domain/profile.dart';
import '../../domain/result.dart';
import '../../l10n/app_localizations.dart';

class YouProfileHeader extends StatefulWidget {
  const YouProfileHeader({
    required this.loadSettings,
    required this.loadPhotos,
    required this.onEdit,
    this.requirements,
    super.key,
  });

  /// CHEMISTRY THEATRE (page 21): the REAL story completion — the server's counts (CR-075). Null shows nothing.
  final ProfileRequirements? requirements;

  final Future<Result<AccountSettings>> Function() loadSettings;

  /// The person's OWN photos (pending and approved), slot order.
  final Future<Result<List<ProfilePhoto>>> Function() loadPhotos;

  /// EDIT STORY, from the pencil on the photo (and the Spark Line invitation). The header reads the name, line and
  /// photo again when it returns, so an edit shows at once. Null until the account is eligible (rule 63).
  final Future<void> Function()? onEdit;

  @override
  State<YouProfileHeader> createState() => _YouProfileHeaderState();
}

class _YouProfileHeaderState extends State<YouProfileHeader> {
  String? _name;
  String? _line;
  String? _photo;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final s = await widget.loadSettings();
    if (!mounted) return;
    if (s case Ok<AccountSettings>(:final value)) {
      setState(() {
        _name = value.profile?.displayName;
        // The person's own Spark Line exactly as stored — never generated, never reformatted.
        final bio = value.profile?.bio?.trim();
        _line = bio == null || bio.isEmpty ? null : bio;
      });
    }
    final p = await widget.loadPhotos();
    if (!mounted) return;
    if (p case Ok<List<ProfilePhoto>>(:final value)) {
      final sorted = [...value]..sort((a, b) => a.slot.compareTo(b.slot));
      setState(() => _photo = sorted.isEmpty ? null : sorted.first.url);
    }
  }

  Future<void> _edit() async {
    await widget.onEdit?.call();
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final name = _name ?? '';
    final initial = name.isEmpty ? '' : name.characters.first.toUpperCase();
    final photo = _photo;
    final edit = widget.onEdit == null ? null : _edit;
    final fallback = Center(
      child: initial.isEmpty
          ? const Icon(
              Icons.person_outline,
              size: 44,
              color: BrandGold.textSecondary,
            )
          : BrandText(initial, TypeScale.displayM, BrandGold.light),
    );
    return Column(
      children: [
        // THE PHOTO: a thin gold ring, no glow. The pencil overlaps its lower right and opens Edit Story.
        SizedBox(
          width: 132,
          height: 132,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              ExcludeSemantics(
                child: Container(
                  width: 132,
                  height: 132,
                  padding: const EdgeInsets.all(3),
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: BrandGold.sheen,
                  ),
                  child: Container(
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      color: BrandGold.card,
                    ),
                    child: ClipOval(
                      child: photo == null
                          ? fallback
                          : Image.network(
                              photo,
                              fit: BoxFit.cover,
                              excludeFromSemantics: true,
                              errorBuilder: (context, _, _) => fallback,
                            ),
                    ),
                  ),
                ),
              ),
              if (edit != null)
                Positioned(
                  right: -6,
                  bottom: -6,
                  child: Semantics(
                    button: true,
                    label: photo == null
                        ? '${l10n.profileHubEditStory}. ${l10n.profileHubPhotoMissing}'
                        : l10n.profileHubEditStory,
                    excludeSemantics: true,
                    child: BrandTap(
                      key: const ValueKey('hub-avatar-edit'),
                      radius: BorderRadius.circular(24),
                      onTap: edit,
                      child: SizedBox.square(
                        dimension: 48,
                        child: Center(
                          child: Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: BrandGold.black,
                              border: Border.all(
                                color: BrandGold.mid,
                                width: 1.5,
                              ),
                            ),
                            child: const Icon(
                              Icons.edit_outlined,
                              size: 20,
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
        ),
        const SizedBox(height: Space.s4),
        if (name.isNotEmpty)
          BrandText(
            name,
            TypeScale.displayM,
            BrandGold.textPrimary,
            align: TextAlign.center,
            isDisplay: true,
          ),
        const SizedBox(height: Space.s1),
        // THE SPARK LINE as stored, or a small invitation to add one (it opens Edit Story).
        if (_line case final line?)
          BrandText(
            line,
            TypeScale.bodyL,
            BrandGold.textSecondary,
            align: TextAlign.center,
            maxLines: 3,
          )
        else if (_name != null && edit != null)
          Semantics(
            button: true,
            child: BrandTap(
              key: const ValueKey('hub-spark-invite'),
              radius: BorderRadius.circular(24),
              onTap: edit,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: Space.s3),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const ExcludeSemantics(
                        child: Icon(
                          Icons.add,
                          size: 18,
                          color: BrandGold.light,
                        ),
                      ),
                      const SizedBox(width: Space.s1),
                      Flexible(
                        child: BrandText(
                          l10n.profileHubSparkInvite,
                          TypeScale.label,
                          BrandGold.light,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        if (widget.requirements case final r?) ...[
          const SizedBox(height: Space.s2),
          BrandText(
            '${l10n.requirementsPhotos(r.photosCounted, r.minPhotos)}  ·  '
            '${l10n.requirementsQuestions(r.answers, r.minAnswers)}',
            TypeScale.caption,
            BrandGold.champagneSolid,
            align: TextAlign.center,
          ),
        ],
      ],
    );
  }
}
