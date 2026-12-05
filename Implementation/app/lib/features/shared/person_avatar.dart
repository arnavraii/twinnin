/// A person's avatar: their first APPROVED photo in a gold-edged circle, or their initial (TWINNIN UI redesign §3.3).
///
/// The photo comes through the existing `media-list` endpoint via `AccountScope.photosOf`; the SERVER decides which
/// photos this viewer may see (`app.servable_media`: approved only, to an eligible viewer). The link is short-lived
/// and is held only by this widget (rule 47). Where there is no server, no approved photo, or the link fails, the
/// initial shows — never a stand-in face and never a broken-image glyph. Decorative to assistive technology: the name
/// beside it is what is read.
library;

import 'package:flutter/widgets.dart';

import '../../app/account_scope.dart';
import '../../design/components/brand_gold.dart';
import '../../design/tokens/colours.dart';
import '../../design/tokens/typography.dart';
import '../../domain/profile.dart';
import '../../domain/result.dart';

class PersonAvatar extends StatefulWidget {
  const PersonAvatar({
    required this.userId,
    required this.name,
    this.size = 52,
    this.dimmed = false,
    super.key,
  });

  final String userId;
  final String name;
  final double size;

  /// CN-03: a match that is not yet a connection renders at 70% — always alongside a second signal, never alone.
  final bool dimmed;

  @override
  State<PersonAvatar> createState() => _PersonAvatarState();
}

class _PersonAvatarState extends State<PersonAvatar> {
  String? _url;
  String? _loadedFor;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _load();
  }

  @override
  void didUpdateWidget(PersonAvatar old) {
    super.didUpdateWidget(old);
    if (old.userId != widget.userId) _load();
  }

  Future<void> _load() async {
    if (_loadedFor == widget.userId) return;
    _loadedFor = widget.userId;
    _url = null;
    final source = AccountScope.maybeOf(context)?.photosOf;
    if (source == null || widget.userId.isEmpty) return;
    final id = widget.userId;
    final result = await source(id);
    if (!mounted || _loadedFor != id) return;
    if (result case Ok<List<ProfilePhoto>>(
      :final value,
    ) when value.isNotEmpty) {
      final first = ([
        ...value,
      ]..sort((a, b) => a.slot.compareTo(b.slot))).first;
      setState(() => _url = first.url);
    }
  }

  @override
  Widget build(BuildContext context) {
    final initial = widget.name.isEmpty
        ? ''
        : widget.name.characters.first.toUpperCase();
    final fallback = Center(
      child: BrandText(initial, TypeScale.title, BrandGold.light),
    );
    final url = _url;
    return ExcludeSemantics(
      child: Opacity(
        opacity: widget.dimmed ? 0.7 : 1,
        child: Container(
          width: widget.size,
          height: widget.size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: BrandGold.card,
            border: Border.all(color: BrandGold.ring, width: 1.2),
          ),
          child: ClipOval(
            child: url == null
                ? fallback
                : Image.network(
                    url,
                    fit: BoxFit.cover,
                    excludeFromSemantics: true,
                    errorBuilder: (context, _, _) => fallback,
                  ),
          ),
        ),
      ),
    );
  }
}
