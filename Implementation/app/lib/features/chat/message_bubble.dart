/// A message bubble (M8-B).
///
/// A message bubble is one of exactly four content types permitted
/// `radius.object` (rule 22, M2 §4) — so this is a bubble, and nothing else in
/// this feature borrows the radius.
///
/// **Position and the tail carry the speaker, never colour.** M3 §2.10:
/// `ground.2` for theirs, `ground.3` for yours, with asymmetric tail corners.
/// Colour-coding the speaker would make the thread unreadable for anyone who
/// cannot distinguish the two grounds, and would spend the one accent a screen
/// is allowed (rule 22) on something alignment already says.
///
/// **No depth, no border.** Grouping is light and proximity; a drop shadow on a
/// UI surface in dark mode is a defect, and a border is not an edge (rules 22,
/// AP-2).
library;

import 'package:flutter/widgets.dart';

import '../../design/tokens/colours.dart';
import '../../design/components/text.dart';
import '../../design/surface.dart';
import '../../design/tokens/shape.dart';
import '../../design/tokens/space.dart';
import '../../l10n/app_localizations.dart';

class MessageBubble extends StatelessWidget {
  const MessageBubble({
    required this.body,
    required this.isMine,
    required this.senderName,
    this.pending = false,
    super.key,
  });

  final String body;
  final bool isMine;

  /// Only used for the screen-reader sentence. The visible thread does not
  /// repeat a name on every bubble — alignment says who is speaking.
  final String senderName;

  /// Written, sent, not yet acknowledged. Rendered the same shape at reduced
  /// ink, so it is visibly in flight without becoming a second kind of bubble.
  final bool pending;

  @override
  Widget build(BuildContext context) {
    final surface = SurfaceScope.of(context);
    final l10n = L10n.of(context);

    return Semantics(
      // ONE sentence with a placeholder, not a concatenation: who is speaking
      // changes the grammar of the sentence in French, and gluing a name to a
      // body would produce something no translator could fix.
      label: isMine
          ? l10n.chatMessageFromYou(body)
          : l10n.chatMessageFrom(senderName, body),
      excludeSemantics: true,
      child: Align(
        alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
        child: Container(
          // A thread of full-width bubbles has no shape left to carry the
          // speaker, so a bubble stops short of the opposite margin.
          constraints: BoxConstraints(
            maxWidth: MediaQuery.sizeOf(context).width * 0.78,
          ),
          margin: const EdgeInsets.only(bottom: Space.s2),
          padding: const EdgeInsets.symmetric(
            horizontal: Space.s4,
            vertical: Space.s3,
          ),
          decoration: BoxDecoration(
            // CR-065 app-wide: on dark, MY bubble is a warm gold-tinted charcoal with a faint gold edge; theirs stays
            // charcoal. Side and shape still carry who said it — the tint is not the only signal.
            // CHEMISTRY THEATRE: MY bubble is a RESTRAINED metallic-gold gradient — deep bronze into the warm
            // charcoal — so cream text keeps its contrast; theirs is charcoal.
            color: isMine && surface.isDark
                ? null
                : (isMine ? surface.floating : surface.raised),
            gradient: isMine && surface.isDark
                ? const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFF3D3013), BrandGold.mineBubble],
                  )
                : null,
            border: isMine && surface.isDark
                ? Border.all(color: BrandGold.cardEdge)
                : null,
            borderRadius: Shapes.bubble(isMine: isMine),
          ),
          child: TwinninText.body(
            body,
            // `ink.lo` is never permitted on `ground.3` (rule 26), so a pending
            // bubble of mine steps to `mid` rather than down to `lo`.
            ink: pending ? InkLevel.mid : InkLevel.hi,
          ),
        ),
      ),
    );
  }
}
