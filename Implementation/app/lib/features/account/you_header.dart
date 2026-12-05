/// The top of the You tab — TWINNIN UI redesign §3.4 (2026-12-01).
///
/// The person, as they set themselves up: their own first photo (their OWN view, so a photo still waiting for review
/// shows to them — it is theirs to see, never anyone else's), their display name as the server holds it, and **Edit
/// profile**. Nothing is computed here: no completion percentage, no badge, no "verified" — the name comes from
/// `account-settings`, the photo from `media-list`, and while either is loading the space is simply quieter.
library;

import 'package:flutter/widgets.dart';

import '../../design/components/brand_gold.dart';
import '../../design/components/pill.dart';
import '../../design/components/text.dart';
import '../../design/tokens/colours.dart';
import '../../design/tokens/shape.dart';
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
    this.onPreview,
    super.key,
  });

  /// CHEMISTRY THEATRE (page 21): the REAL story completion — the server's counts (CR-075). Null shows nothing.
  final ProfileRequirements? requirements;

  /// Opens the story on its Preview tab.
  final VoidCallback? onPreview;

  final Future<Result<AccountSettings>> Function() loadSettings;

  /// The person's OWN photos (pending and approved), slot order.
  final Future<Result<List<ProfilePhoto>>> Function() loadPhotos;

  /// Null until the account is eligible: there is no profile to edit before then (rule 63).
  final VoidCallback? onEdit;

  @override
  State<YouProfileHeader> createState() => _YouProfileHeaderState();
}

class _YouProfileHeaderState extends State<YouProfileHeader> {
  String? _name;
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
      setState(() => _name = value.profile?.displayName);
    }
    final p = await widget.loadPhotos();
    if (!mounted) return;
    if (p case Ok<List<ProfilePhoto>>(:final value) when value.isNotEmpty) {
      final first = ([
        ...value,
      ]..sort((a, b) => a.slot.compareTo(b.slot))).first;
      setState(() => _photo = first.url);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final name = _name ?? '';
    final initial = name.isEmpty ? '' : name.characters.first.toUpperCase();
    final photo = _photo;
    final fallback = Center(
      child: BrandText(initial, TypeScale.displayM, BrandGold.light),
    );
    return Container(
      padding: const EdgeInsets.all(Space.s5),
      decoration: BoxDecoration(
        gradient: BrandGold.heroPanel,
        borderRadius: BorderRadius.circular(Radii.object),
        border: Border.all(color: BrandGold.ring),
      ),
      child: Row(
        children: [
          ExcludeSemantics(
            child: Container(
              width: 76,
              height: 76,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: BrandGold.card,
                border: Border.all(color: BrandGold.mid, width: 1.5),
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
          const SizedBox(width: Space.s4),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (name.isNotEmpty) ...[
                  Semantics(header: true, child: TwinninText.displayM(name)),
                  const SizedBox(height: Space.s3),
                ],
                if (widget.requirements case final r?) ...[
                  BrandText(
                    '${l10n.requirementsPhotos(r.photosCounted, r.minPhotos)}  ·  '
                    '${l10n.requirementsQuestions(r.answers, r.minAnswers)}',
                    TypeScale.caption,
                    BrandGold.champagneSolid,
                  ),
                  const SizedBox(height: Space.s3),
                ],
                Wrap(
                  spacing: Space.s2,
                  runSpacing: Space.s2,
                  children: [
                    if (widget.onEdit != null)
                      Pill(
                        label: l10n.youEditProfileRow,
                        emphasis: PillEmphasis.outlined,
                        onPressed: widget.onEdit,
                      ),
                    if (widget.onPreview != null)
                      Pill(
                        label: l10n.youPreviewStory,
                        emphasis: PillEmphasis.outlined,
                        onPressed: widget.onPreview,
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
