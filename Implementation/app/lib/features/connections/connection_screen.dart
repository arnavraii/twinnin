/// CN — one connection (M8-A).
///
/// What this surface is, and what it deliberately is not:
///
/// * It is the connection itself — who it is, and the game it came from. The
///   context line is the SERVER's `carried_level` and originating game, not a
///   local guess (rule 6, FDD C3).
/// * **It is not a game surface** (rule 32). No stage, no light pool, no game
///   material, no score, no game chrome.
/// * **Chat arrived in M8-B**, as a named row that opens the persistent
///   conversation. Where it cannot be reached — no server, or no conversation
///   id — the row is ABSENT rather than disabled: a control that does nothing is
///   worse than a surface that does not claim it (AP-13's honesty, applied to a
///   capability).
///
/// **TWINNIN UI redesign §3.3 (2026-12-01).** The person leads (their approved photo, name, context line); the
/// CONVERSATION is the primary action — the screen's one gold fill — and voice, video and date planning are a compact
/// row of labelled round controls beneath it instead of three more full-width rows. Every control appears exactly
/// where it did before (absent, never inert, when its callback is null). Safety keeps its own titled section of rows
/// on this same surface.
///
/// **Safety sits on this surface, never behind a purchase and never behind a
/// menu of a menu.** Block and report are two ruled rows, plainly worded, in
/// reach of the person who needs them. Blocking asks once — through the
/// approved blocking-interstitial family at severity 2, because it ends a
/// relationship and that deserves an explicit acknowledgement, not a severity-3
/// treatment that would read as punishment of the person doing it (rules 18,
/// 24, D-UX-09).
library;

import 'package:flutter/material.dart' show Icons;
import 'package:flutter/widgets.dart';

import '../../design/components/brand_gold.dart';
import '../../design/tokens/colours.dart';
import '../../design/tokens/shape.dart';
import '../../design/tokens/typography.dart';
import '../shared/person_avatar.dart';

import '../../design/components/back.dart';
import '../../design/components/screen.dart';
import '../../design/components/text.dart';
import '../../design/surface.dart';
import '../../design/theme.dart';
import '../../design/tokens/space.dart';
import '../../domain/connections.dart';
import '../../l10n/app_localizations.dart';
import '../play/play_tab.dart' show gameName;
import '../shared/choice_row.dart';

class ConnectionScreen extends StatelessWidget {
  const ConnectionScreen({
    required this.connection,
    required this.onBack,
    required this.onBlock,
    required this.onReport,
    this.onOpenMessages,
    this.onVoiceCall,
    this.onVideoCall,
    this.onPlanDate,
    this.onSafetyResources,
    this.onUnmatch,
    this.secretSharedWithMe = false,
    this.onViewSecretSpark,
    this.mySecretApproved = false,
    this.mySecretSharedHere = false,
    this.onShareSecretSpark,
    this.onWithdrawSecretSpark,
    this.busy = false,
    super.key,
  });

  /// M9-D: crisis lines and emergency numbers where the person is (M0 C10). Never gated on
  /// `busy`: help is not something to wait for.
  final VoidCallback? onSafetyResources;

  /// CN-13. Null in a build with no server; the row is then absent, never inert.
  final VoidCallback? onUnmatch;

  /// SECRET SPARK (0127). This connection shared theirs with me (the server's answer).
  final bool secretSharedWithMe;
  final VoidCallback? onViewSecretSpark;

  /// My own Secret Spark is approved, and whether it is shared with THIS connection.
  final bool mySecretApproved;
  final bool mySecretSharedHere;
  final VoidCallback? onShareSecretSpark;
  final VoidCallback? onWithdrawSecretSpark;

  final ConnectionSummary connection;
  final VoidCallback onBack;
  final VoidCallback onBlock;
  final VoidCallback onReport;

  /// Null where the conversation cannot be opened. The row is then absent.
  final VoidCallback? onOpenMessages;

  /// M8-D. Null where calling cannot be reached — no server, or no conversation.
  /// The rows are then ABSENT rather than disabled, for the same reason the
  /// Messages row is: a control that does nothing is worse than a surface that
  /// does not claim the capability (AP-13).
  ///
  /// **These are not an eligibility check.** Whether a call may actually be
  /// placed is decided server-side on every attempt — active connection +
  /// persistent conversation + both participants interaction-eligible — and the
  /// presence of a row asserts none of it. A row that disappeared when a
  /// counterparty lost eligibility would be the client deciding, and would also
  /// be a disclosure.
  final VoidCallback? onVoiceCall;
  final VoidCallback? onVideoCall;

  /// M9-A. Null until the date-plan domain exists for this build — the row was
  /// deliberately ABSENT rather than present-and-dead through M8 (tracker:
  /// "Plan a date stays ABSENT until M9's date-plan domain exists"), because a
  /// control that goes nowhere is worse than one that is not there.
  final VoidCallback? onPlanDate;

  final bool busy;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);

    return TwinninScreen(
      surfaceClass: SurfaceClass.gallery,
      chrome: BackChrome(onBack: onBack),
      child: ContentColumn(
        child: Column(
          // STRETCH, not start. On the device the two ruled rows ended at the
          // width of their own text, so the hairlines were different lengths
          // and read as decoration rather than as the edges between list items
          // (AP-2 permits a hairline only where a real edge exists; a ragged
          // one is not that edge).
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                PersonAvatar(
                  userId: connection.counterpartyId,
                  name: connection.displayName,
                  size: 72,
                ),
                const SizedBox(width: Space.s4),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TwinninText.displayM(connection.displayName),
                      const SizedBox(height: Space.s1),
                      // The quiet context line: the game this came from, at the
                      // level it was played. One line, in body copy — never a
                      // badge, never a score, never game material on a surface
                      // that is not a game.
                      TwinninText.body(
                        _context(l10n, connection),
                        ink: InkLevel.mid,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: Space.s6),
            // M8-B. The conversation is what someone came here for: the primary
            // action, and the only gold fill on the screen.
            if (onOpenMessages != null) ...[
              SizedBox(
                width: double.infinity,
                child: BrandButton(
                  label: l10n.chatTitle,
                  onPressed: busy ? null : onOpenMessages,
                ),
              ),
              const SizedBox(height: Space.s2),
              TwinninText.caption(
                l10n.connectionMessagesDetail,
                align: TextAlign.center,
              ),
            ],
            // M8-D / M9-A. Voice and video stay SEPARATE controls — answering
            // with video is a decision, not a setting to find mid-ring — and
            // planning a date sits beside them, because it is planned by two
            // people who are already talking.
            if (onVoiceCall != null ||
                onVideoCall != null ||
                onPlanDate != null) ...[
              const SizedBox(height: Space.s6),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (onVoiceCall != null)
                    Expanded(
                      child: _QuickAction(
                        icon: Icons.call_outlined,
                        label: l10n.connectionVoiceCallRow,
                        hint: l10n.connectionVoiceCallDetail,
                        onTap: busy ? null : onVoiceCall,
                      ),
                    ),
                  if (onVideoCall != null)
                    Expanded(
                      child: _QuickAction(
                        icon: Icons.videocam_outlined,
                        label: l10n.connectionVideoCallRow,
                        hint: l10n.connectionVideoCallDetail,
                        onTap: busy ? null : onVideoCall,
                      ),
                    ),
                  if (onPlanDate != null)
                    Expanded(
                      child: _QuickAction(
                        icon: Icons.event_outlined,
                        label: l10n.connectionPlanDateRow,
                        hint: l10n.connectionPlanDateDetail,
                        onTap: busy ? null : onPlanDate,
                      ),
                    ),
                ],
              ),
            ],
            // SECRET SPARK: only where chat is unlocked (this screen offers messages), shared ONLY on an explicit tap.
            if (onOpenMessages != null &&
                ((secretSharedWithMe && onViewSecretSpark != null) ||
                    mySecretApproved)) ...[
              const SizedBox(height: Space.s6),
              if (secretSharedWithMe && onViewSecretSpark != null)
                ChoiceRow(
                  title: l10n.secretViewRow,
                  detail: l10n.secretViewRowDetail,
                  onTap: onViewSecretSpark,
                ),
              if (mySecretApproved && !mySecretSharedHere)
                ChoiceRow(
                  title: l10n.secretShareRow,
                  detail: l10n.secretShareRowDetail,
                  onTap: busy ? null : onShareSecretSpark,
                ),
              if (mySecretSharedHere)
                ChoiceRow(
                  title: l10n.secretUnshareRow,
                  detail: l10n.secretLimits,
                  onTap: busy ? null : onWithdrawSecretSpark,
                ),
            ],
            const SizedBox(height: Space.s8),
            TwinninText.title(l10n.connectionSafetyTitle),
            const SizedBox(height: Space.s2),
            if (onUnmatch != null)
              ChoiceRow(
                title: l10n.unmatchRow(connection.displayName),
                detail: l10n.unmatchRowDetail,
                onTap: busy ? null : onUnmatch,
              ),
            ChoiceRow(
              title: l10n.connectionBlockTitle(connection.displayName),
              detail: l10n.connectionBlockDetail,
              onTap: busy ? null : onBlock,
            ),
            ChoiceRow(
              title: l10n.connectionReportTitle(connection.displayName),
              detail: l10n.connectionReportDetail,
              onTap: busy ? null : onReport,
            ),
            if (onSafetyResources != null)
              ChoiceRow(
                title: l10n.connectionSafetyResources,
                detail: l10n.connectionSafetyResourcesDetail,
                onTap: onSafetyResources,
              ),
          ],
        ),
      ),
    );
  }

  static String _context(L10n l10n, ConnectionSummary c) {
    final wire = c.originGameType;
    // The game NAMES are proper nouns and are not translated, the same as in
    // the lobby. The sentence around them is.
    //
    // No game recorded is not an error and not an empty line: the connection
    // exists either way, and the surface says the true shorter thing.
    return wire == null
        ? l10n.connectionContextPlain
        : l10n.connectionContext(gameName(wire));
  }
}

/// One compact control: a gold-edged circle with a glyph and its name beneath. The detail line the old row carried
/// is still read by assistive technology as the hint.
class _QuickAction extends StatelessWidget {
  const _QuickAction({
    required this.icon,
    required this.label,
    required this.hint,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String hint;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    enabled: onTap != null,
    label: label,
    hint: hint,
    excludeSemantics: true,
    child: BrandTap(
      radius: BorderRadius.circular(Radii.object),
      onTap: onTap,
      child: Opacity(
        opacity: onTap == null ? 0.5 : 1,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: Space.s2),
          child: Column(
            children: [
              Container(
                width: 56,
                height: 56,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: BrandGold.card,
                  border: Border.all(color: BrandGold.ring),
                ),
                child: Icon(icon, color: BrandGold.light, size: 26),
              ),
              const SizedBox(height: Space.s2),
              BrandText(
                label,
                TypeScale.label,
                BrandGold.textPrimary,
                align: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
