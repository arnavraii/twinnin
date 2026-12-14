/// CN-01 Connections — Class B Gallery.
///
/// **Device: a single continuous vertical rhythm.**
///
/// Rows are 72pt, separated by `space.3` **of ground, not by dividers**
/// (M2-Surface-Language §3.1). There is no `ListTile`, no `Divider` and no card:
/// the separation is air, which is the whole anti-boxes posture.
///
/// **CN-03 — matched, not connected.** A match grants play, not chat. Such a row
/// renders at 70% avatar opacity with a **"Play" pill in place of the message
/// preview** — because there is no conversation to preview. The visual
/// difference states the capability difference rather than hiding it behind a
/// disabled tap.
///
/// **M8-A.** Connections are real now, so the list carries both kinds of row:
/// connections first, at full weight, each opening its own surface; then the
/// matches that are not connections. A match whose pair has since connected is
/// not listed twice — the connection row is the one that can do more.
///
/// **TWINNIN UI redesign §3.3 (2026-12-01).** Each row is now a charcoal panel with a gold edge, the person's
/// approved photo as the avatar (initial where there is none), and the rows are grouped under CONNECTED and MATCHES.
/// There is still no message preview: `connections-list` carries none, and a preview is backend work, not a visual
/// change. The quiet context line stays (rule 32).
///
/// A list that FAILED to load is not an empty list. "Nothing here yet" after a
/// network failure tells someone their connections are gone, so the two states
/// are separate surfaces.
library;

import 'package:flutter/material.dart' show Icons;
import 'package:flutter/widgets.dart';

import '../../design/components/brand_gold.dart';
import '../../design/tokens/colours.dart';
import '../../design/tokens/shape.dart';
import '../../design/tokens/typography.dart';
import '../shared/person_avatar.dart';

import '../../design/components/pill.dart';
import '../../design/components/text.dart';
import '../../design/theme.dart';
import '../../design/tokens/space.dart';
import '../../domain/connections.dart';
import '../../domain/discovery.dart';
import '../../l10n/app_localizations.dart';
import '../../l10n/distance_band.dart';
import '../play/play_tab.dart' show gameName;

class ConnectionsScreen extends StatelessWidget {
  const ConnectionsScreen({
    required this.matches,
    required this.onPlay,
    required this.onOpen,
    this.connections = const [],
    this.loadFailed = false,
    this.onRetry,
    super.key,
  });

  final List<MatchSummary> matches;
  final List<ConnectionSummary> connections;

  /// The list could not be read. Distinct from empty, deliberately.
  final bool loadFailed;
  final VoidCallback? onRetry;

  final void Function(MatchSummary match) onPlay;
  final void Function(ConnectionSummary connection) onOpen;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);

    // A match whose pair is already connected appears once, as the connection.
    final connectedIds = {for (final c in connections) c.counterpartyId};
    final unconnected = matches
        .where((m) => !m.connected && !connectedIds.contains(m.counterpartyId))
        .toList();

    if (loadFailed && connections.isEmpty) {
      return _LoadFailed(onRetry: onRetry);
    }
    if (connections.isEmpty && unconnected.isEmpty) return const _Empty();

    final rows = <Widget>[
      Padding(
        padding: const EdgeInsets.only(bottom: Space.s2),
        child: TwinninText.displayL(l10n.connectionsTitle),
      ),
      if (connections.isNotEmpty) _Section(l10n.connectionsSectionConnected),
      for (final c in connections)
        _ConnectionRow(connection: c, onOpen: () => onOpen(c)),
      if (unconnected.isNotEmpty) _Section(l10n.connectionsSectionMatches),
      for (final m in unconnected)
        _Row(match: m, onPlay: () => onPlay(m), onOpen: () => onPlay(m)),
    ];

    return ListView.separated(
      padding: const EdgeInsets.symmetric(
        horizontal: Layout.gutter,
        vertical: Space.s4,
      ),
      itemCount: rows.length,
      separatorBuilder: (_, _) => const SizedBox(height: Space.s3),
      itemBuilder: (context, index) => rows[index],
    );
  }
}

class _Section extends StatelessWidget {
  const _Section(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: Space.s3),
    child: Semantics(
      header: true,
      child: BrandText(text, TypeScale.label, BrandGold.textSecondary),
    ),
  );
}

/// The panel every row sits in: charcoal, gold-edged, `radius.object`.
class _Panel extends StatelessWidget {
  const _Panel({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minHeight: 76),
    padding: const EdgeInsets.symmetric(
      horizontal: Space.s4,
      vertical: Space.s3,
    ),
    // CHEMISTRY FIELD (2026-12-06): a charcoal surface with a very subtle inner highlight at its top edge and the
    // low-opacity gold edge, so the constellation behind reads as continuing around it. OPAQUE, never translucent:
    // the row carries a name and a line of body text (rule 27 — translucency makes contrast depend on what is behind).
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        stops: [0, 0.35, 1],
        colors: [Color(0xFF1F1D1B), BrandGold.card, Color(0xFF141415)],
      ),
      borderRadius: BorderRadius.circular(Radii.object),
      border: Border.all(color: BrandGold.cardEdge),
    ),
    child: child,
  );
}

/// A connection: full weight, and it opens.
///
/// No Play pill, because the row itself is the affordance; and no message
/// preview, because chat is M8-B and a preview of nothing is a claim about a
/// capability that does not exist yet. The second line is the quiet context
/// line instead (rule 32).
class _ConnectionRow extends StatelessWidget {
  const _ConnectionRow({required this.connection, required this.onOpen});

  final ConnectionSummary connection;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final game = connection.originGameType;

    return Semantics(
      button: true,
      label: connection.displayName,
      child: BrandTap(
        radius: BorderRadius.circular(Radii.object),
        onTap: onOpen,
        child: _Panel(
          child: Row(
            children: [
              _Constellation(
                unlocked: true,
                avatar: PersonAvatar(
                  userId: connection.counterpartyId,
                  name: connection.displayName,
                ),
              ),
              const SizedBox(width: Space.s4),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TwinninText.title(connection.displayName),
                    const SizedBox(height: Space.s1),
                    TwinninText.body(
                      game == null
                          ? l10n.connectionContextPlain
                          : l10n.connectionContext(gameName(game)),
                      ink: InkLevel.mid,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: Space.s2),
              const Icon(Icons.chevron_right, color: BrandGold.light),
            ],
          ),
        ),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.match, required this.onPlay, required this.onOpen});

  final MatchSummary match;
  final VoidCallback onPlay;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final band = l10n.distanceBand(match.distanceBand);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onOpen,
      // The panel's height is a MINIMUM, not a height (M11-D bilingual QA): at
      // 200% text the name and the "play to unlock" line overflowed a fixed row
      // by 28px, in English and French alike. The row grows with its text.
      child: _Panel(
        child: Row(
          children: [
            // CN-03: 70% opacity on a matched-not-connected row. One of two
            // signals, the other being the Play pill — never opacity alone.
            _Constellation(
              unlocked: match.connected,
              avatar: PersonAvatar(
                userId: match.counterpartyId,
                name: match.displayName,
                dimmed: !match.connected,
              ),
            ),
            const SizedBox(width: Space.s4),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TwinninText.title(match.displayName),
                  const SizedBox(height: Space.s1),
                  TwinninText.body(
                    // A matched row has no message to preview, so it says what
                    // the row can actually do instead of showing an empty line.
                    match.connected ? band : l10n.connectionsPlayToUnlock,
                    ink: InkLevel.mid,
                    // No line limit (M11-D): the approved fr-CA "Jouez pour commencer
                    // à discuter" was cut off at 100% text, and the English at 200%
                    // even with two lines. It tells the person what to do, so it is
                    // never truncated; the row grows with its text.
                    maxLines: null,
                  ),
                ],
              ),
            ),
            const SizedBox(width: Space.s3),
            // Centred, so the pill keeps its own height rather than stretching
            // to the 72pt row. A stretched pill is still a stadium now, but a
            // 72pt-tall control next to a 48pt avatar reads as a panel.
            // The Play pill sits where a preview would be. Not accent-filled:
            // a list of rows each with an ember fill would breach rule 2 on
            // every screen that shows more than one match.
            Center(
              child: Pill(
                label: l10n.connectionsMatchedNotConnected,
                onPressed: onPlay,
                emphasis: PillEmphasis.outlined,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// CHEMISTRY THEATRE (2026-12-05, page 18): a connection as two points joined by a line — you, a small gold point,
/// and them. The LINE carries the real state: solid gold once chat is unlocked (a persistent connection), dashed
/// champagne while you are matched and still to play. Only the states the server reports; never an invented one.
/// Decorative — the row's words say the state, so the line is never the sole carrier of meaning.
class _Constellation extends StatelessWidget {
  const _Constellation({required this.unlocked, required this.avatar});

  final bool unlocked;
  final Widget avatar;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      ExcludeSemantics(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 12,
              height: 12,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: BrandGold.sheen,
              ),
            ),
            SizedBox(
              width: 22,
              height: 2,
              child: unlocked
                  ? const DecoratedBox(
                      decoration: BoxDecoration(gradient: BrandGold.sheen),
                    )
                  : Row(
                      children: [
                        // CHEMISTRY FIELD (2026-12-06): still to play is a DIM, INCOMPLETE line — it stops short.
                        for (var i = 0; i < 2; i++)
                          Container(
                            width: 4,
                            height: 1.4,
                            margin: const EdgeInsets.only(right: 3),
                            color: BrandGold.champagneSolid.withValues(
                              alpha: 0.38,
                            ),
                          ),
                      ],
                    ),
            ),
          ],
        ),
      ),
      avatar,
    ],
  );
}

class _Empty extends StatelessWidget {
  const _Empty();

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);

    return ContentColumn(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          TwinninText.displayL(
            l10n.connectionsEmptyHeadline,
            align: TextAlign.center,
          ),
          const SizedBox(height: Space.s4),
          TwinninText.bodyL(
            l10n.connectionsEmptyBody,
            ink: InkLevel.mid,
            align: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

/// The list could not be read.
///
/// Separate from [_Empty] on purpose: the two look alike to a tired person at a
/// bad moment, and only one of them means "try again".
class _LoadFailed extends StatelessWidget {
  const _LoadFailed({required this.onRetry});

  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final retry = onRetry;

    return ContentColumn(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          TwinninText.displayL(
            l10n.connectionsErrorHeadline,
            align: TextAlign.center,
          ),
          const SizedBox(height: Space.s4),
          TwinninText.bodyL(
            l10n.connectionsErrorBody,
            ink: InkLevel.mid,
            align: TextAlign.center,
          ),
          if (retry != null) ...[
            const SizedBox(height: Space.s5),
            Pill(
              label: l10n.connectionsErrorRetry,
              onPressed: retry,
              emphasis: PillEmphasis.outlined,
            ),
          ],
        ],
      ),
    );
  }
}
