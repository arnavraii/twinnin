/// Ended conversations (the blocked-history decision, 2026-11-14).
///
/// *"A blocker may continue to access historical conversation content for
/// safety/evidence purposes. ... Do not delete history merely because a block
/// occurred."* A block ends the connection, so the conversation leaves the
/// Connections list — this is the route back to it.
///
/// **A separate surface, never a flag on the live list.** An ended relationship
/// sitting among current connections is the interaction resurrection the
/// decision forbids, and somebody scanning one list should not have to read a
/// label to know which relationships still exist.
///
/// **It names the ending, never its cause.** The server serves no end reason
/// here, so the list cannot tell a block from any other ending — and it serves
/// the same rows to both participants, so which of them acted is not inferable
/// from who can see what.
///
/// **Read-only, and the surface says so before it is opened.** The conversation
/// itself refuses a send from the server's own answer; this is the honest label
/// in front of it, not the control.
library;

import 'package:flutter/widgets.dart';

import '../../design/components/back.dart';
import '../../design/components/screen.dart';
import '../../design/components/text.dart';
import '../../design/surface.dart';
import '../../design/theme.dart';
import '../../design/tokens/space.dart';
import '../../domain/chat.dart';
import '../../l10n/app_localizations.dart';
import '../shared/choice_row.dart';

class ArchiveScreen extends StatelessWidget {
  const ArchiveScreen({
    required this.conversations,
    required this.onBack,
    required this.onOpen,
    super.key,
  });

  final List<ArchivedConversation> conversations;
  final VoidCallback onBack;
  final void Function(ArchivedConversation conversation) onOpen;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);

    return TwinninScreen(
      surfaceClass: SurfaceClass.gallery,
      chrome: BackChrome(onBack: onBack),
      child: ContentColumn(
        child: ListView(
          children: [
            const SizedBox(height: Space.s4),
            TwinninText.displayL(l10n.archiveTitle),
            const SizedBox(height: Space.s2),
            TwinninText.body(l10n.archiveIntro, ink: InkLevel.mid),
            const SizedBox(height: Space.s6),

            if (conversations.isEmpty)
              TwinninText.body(l10n.archiveEmpty, ink: InkLevel.mid)
            else
              for (final c in conversations)
                ChoiceRow(
                  title: c.displayName,
                  detail: l10n.archiveRowDetail(c.messageCount),
                  onTap: () => onOpen(c),
                ),

            const SizedBox(height: Space.s10),
          ],
        ),
      ),
    );
  }
}
