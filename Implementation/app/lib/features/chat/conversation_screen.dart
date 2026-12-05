/// The persistent conversation (M8-B), built to M3 §2.10 and rule 32.
///
/// **Chat is not a game surface.** No stage, no light pool, no game material, no
/// score, no game chrome, and no gamification of any kind. It is a Class B
/// Gallery surface — a messaging surface that knows where it came from.
///
/// What it carries, and nothing more:
///
/// * a header subtitle of the originating game and the carried level, from the
///   server (FDD C3);
/// * one quiet, centred, non-interactive opening line, stated once where the
///   thread's history begins;
/// * the thread — position and tail carry the speaker, never colour;
/// * **one** restrained contextual action above the composer, as a hairline
///   pill in ink, never accented;
/// * the composer, enabled or not by the SERVER's `can_send`.
///
/// **Plan a date is deliberately absent.** M3 §2.10 names it alongside Play
/// again, and it is not here because the date-plan domain layer does not exist:
/// `app.date_plans` has tables and no functions, no endpoints and no surface. A
/// control that does nothing is worse than a surface that does not claim it, so
/// the action is absent rather than dead, and the gap is recorded rather than
/// decorated over.
library;

import 'package:flutter/widgets.dart';

import '../../design/components/theatre_backdrop.dart';

import '../../app/chat_controller.dart';
import '../../design/components/back.dart';
import '../../design/components/pill.dart';
import '../../design/components/screen.dart';
import '../../design/components/text.dart';
import '../../design/surface.dart';
import '../../design/theme.dart';
import '../../design/tokens/space.dart';
import '../../domain/chat.dart';
import '../../domain/result.dart';
import '../../l10n/app_localizations.dart';
import '../play/play_tab.dart' show gameName;
import 'composer.dart';
import 'message_bubble.dart';

class ConversationScreen extends StatefulWidget {
  const ConversationScreen({
    required this.controller,
    required this.onBack,
    this.onPlayAgain,
    super.key,
  });

  final ChatController controller;
  final VoidCallback onBack;

  /// Null where no live match remains. The server answers that with a null
  /// `match_id`, and the action is then absent rather than broken.
  final void Function(String matchId)? onPlayAgain;

  @override
  State<ConversationScreen> createState() => _ConversationScreenState();
}

class _ConversationScreenState extends State<ConversationScreen> {
  final ScrollController _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    widget.controller.open();
    _scroll.addListener(_maybeLoadOlder);
  }

  @override
  void dispose() {
    // The screen started the polling in initState, so the screen stops it.
    // Ownership of the controller stays with the caller — the route disposes it
    // — but a timer must never outlive the surface that asked for it.
    widget.controller.pause();
    _scroll.dispose();
    super.dispose();
  }

  /// Paging backward happens at the top of a bottom-anchored list, which is
  /// `maxScrollExtent` because the list is reversed.
  void _maybeLoadOlder() {
    if (!_scroll.hasClients) return;
    final p = _scroll.position;
    if (p.pixels >= p.maxScrollExtent - Space.s18) {
      widget.controller.loadOlder();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final c = widget.controller;

    return ListenableBuilder(
      listenable: c,
      builder: (context, _) => TwinninScreen(
        // Class B Gallery. A game stage is Class A and stays dark regardless of
        // system appearance (D-M2-38); a conversation is not a stage, so it
        // takes the daylight system first.
        surfaceClass: SurfaceClass.gallery,
        chrome: BackChrome(onBack: widget.onBack),
        child: switch (c.header) {
          AsyncLoading<ConversationHeader>() => const SizedBox.shrink(),
          AsyncError<ConversationHeader>() => _Failed(onRetry: c.open),
          // CHEMISTRY THEATRE (2026-12-05, page 19): the story continues in conversation — extremely faint
          // intertwined lines across the top only, never behind a message.
          AsyncData<ConversationHeader>(:final value) => Stack(
            children: [
              const Positioned(
                left: 0,
                right: 0,
                top: 0,
                height: 140,
                child: TheatreBackdrop(TheatreScene.intertwined),
              ),
              _Thread(
                controller: c,
                header: value,
                scroll: _scroll,
                onPlayAgain: widget.onPlayAgain,
                l10n: l10n,
              ),
            ],
          ),
        },
      ),
    );
  }
}

class _Thread extends StatelessWidget {
  const _Thread({
    required this.controller,
    required this.header,
    required this.scroll,
    required this.onPlayAgain,
    required this.l10n,
  });

  final ChatController controller;
  final ConversationHeader header;
  final ScrollController scroll;
  final void Function(String matchId)? onPlayAgain;
  final L10n l10n;

  @override
  Widget build(BuildContext context) {
    final name = header.displayName ?? '';
    final matchId = header.matchId;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ContentColumn(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TwinninText.displayM(name),
              const SizedBox(height: Space.s1),
              // The game that produced the connection and the level it carries
              // forward, always on screen (M3 §2.10). Both come from the
              // server; neither is a local guess (rule 6).
              if (header.originGameType != null)
                TwinninText.caption(
                  l10n.chatContextGame(
                    gameName(header.originGameType!),
                    _levelLabel(header.carriedLevel),
                  ),
                  ink: InkLevel.mid,
                ),
            ],
          ),
        ),
        const SizedBox(height: Space.s4),

        Expanded(
          child: _Messages(controller: controller, scroll: scroll, l10n: l10n),
        ),

        // A notice, never an error treatment. The conversation is still here
        // and still readable; what has changed is whether it can be added to.
        if (controller.historyFailure != null)
          _Notice(_staleText(controller.historyFailure!, l10n)),
        if (!controller.canSend)
          _Notice(_refusalText(controller.refusal, l10n)),

        // ONE restrained contextual action, as a hairline pill in ink and never
        // accented (M3 §2.10). It is an entry point to another surface, not a
        // game control living inside a conversation (rule 32).
        if (matchId != null && onPlayAgain != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              Layout.gutter,
              Space.s2,
              Layout.gutter,
              Space.s2,
            ),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Pill(
                label: l10n.chatPlayAgain,
                emphasis: PillEmphasis.outlined,
                onPressed: () => onPlayAgain!(matchId),
              ),
            ),
          ),

        Composer(
          enabled: controller.canSend,
          label: l10n.chatComposerLabel,
          sendLabel: l10n.chatSend,
          onSend: controller.send,
        ),
      ],
    );
  }

  static String _levelLabel(String? wire) => switch (wire) {
    'icebreaker' => 'Icebreaker',
    'romantic' => 'Romantic',
    'flirty' => 'Flirty',
    'chemistry' => 'Chemistry',
    // Spicy is unauthored and unservable at launch (M0 D-c). If it ever
    // arrives, the name is not invented here.
    _ => '',
  };

  static String _staleText(DomainFailure f, L10n l10n) =>
      f.kind == FailureKind.offline
      ? l10n.chatOfflineNotice
      : l10n.chatStaleNotice;

  /// The server's reason, rendered without widening it.
  ///
  /// `unavailable` covers several realities on purpose — the other person is not
  /// interaction-eligible, or the pair is blocked — and this switch must never
  /// try to tell them apart. A person who learned which would learn that they
  /// had been blocked, which is the one thing a block must not tell them.
  static String _refusalText(SendRefusal? r, L10n l10n) => switch (r) {
    SendRefusal.conversationClosed => l10n.chatClosedNotice,
    SendRefusal.senderNotInteractive => l10n.chatSenderIneligibleNotice,
    SendRefusal.accountRestricted => l10n.chatSenderRestrictedNotice,
    _ => l10n.chatUnavailableNotice,
  };
}

class _Messages extends StatelessWidget {
  const _Messages({
    required this.controller,
    required this.scroll,
    required this.l10n,
  });

  final ChatController controller;
  final ScrollController scroll;
  final L10n l10n;

  @override
  Widget build(BuildContext context) {
    final messages = controller.messages;
    final outbox = controller.outbox;
    final name = switch (controller.header) {
      AsyncData<ConversationHeader>(:final value) => value.displayName ?? '',
      _ => '',
    };

    if (messages.isEmpty && outbox.isEmpty) {
      // The EMPTY state. Reached only on a successful load — a failure is a
      // different surface, because "nothing here" after a network failure reads
      // as an emptied conversation.
      return Center(child: TwinninText.body(l10n.chatEmpty, ink: InkLevel.mid));
    }

    // Newest at the bottom, which `reverse: true` makes the natural resting
    // position without an animated jump after every frame.
    final items = <Widget>[
      for (final entry in outbox.reversed)
        _OutboxRow(entry: entry, controller: controller, l10n: l10n),
      for (final m in messages.reversed)
        MessageBubble(
          key: ValueKey(m.id),
          body: m.body,
          isMine: controller.isMine(m),
          senderName: name,
        ),
      if (controller.hasOlder)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: Space.s4),
          child: Center(
            child: TwinninText.caption(
              controller.loadingOlder
                  ? l10n.chatLoadingEarlier
                  : l10n.chatEarlier,
              ink: InkLevel.mid,
            ),
          ),
        ),
      // The quiet opening line, centred and non-interactive, where the thread's
      // history begins — so it sits last in a reversed list.
      if (!controller.hasOlder)
        _OpeningLine(controller: controller, l10n: l10n),
    ];

    return ListView.builder(
      controller: scroll,
      reverse: true,
      padding: const EdgeInsets.symmetric(horizontal: Layout.gutter),
      itemCount: items.length,
      itemBuilder: (_, i) => items[i],
    );
  }
}

class _OpeningLine extends StatelessWidget {
  const _OpeningLine({required this.controller, required this.l10n});

  final ChatController controller;
  final L10n l10n;

  @override
  Widget build(BuildContext context) {
    final game = switch (controller.header) {
      AsyncData<ConversationHeader>(:final value) => value.originGameType,
      _ => null,
    };
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: Space.s6),
      child: Center(
        child: TwinninText.caption(
          // No game recorded is not an error and not a blank line: the shorter
          // true sentence.
          game == null
              ? l10n.chatOpeningLinePlain
              : l10n.chatOpeningLine(gameName(game)),
          ink: InkLevel.mid,
        ),
      ),
    );
  }
}

/// A message this device is still trying to send.
///
/// Shown as the bubble it will become, at reduced ink, with its own retry. The
/// text is HERE and is not lost — not on a timeout, not on an offline send, and
/// not on an auth refresh.
class _OutboxRow extends StatelessWidget {
  const _OutboxRow({
    required this.entry,
    required this.controller,
    required this.l10n,
  });

  final OutboxMessage entry;
  final ChatController controller;
  final L10n l10n;

  @override
  Widget build(BuildContext context) {
    final failed = entry.state == OutboxState.failed;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        MessageBubble(
          body: entry.body,
          isMine: true,
          senderName: '',
          pending: true,
        ),
        Padding(
          padding: const EdgeInsets.only(bottom: Space.s3),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TwinninText.caption(
                // CR-051: a throttled send says so — the server's code, never a guess.
                !failed
                    ? l10n.chatSending
                    : entry.failure?.code == 'rate_limited'
                    ? l10n.chatSendThrottled
                    : l10n.chatNotSent,
                // NOT `state.danger`. A send that did not get through is a
                // condition to resolve, not a mistake to flag (rules 24, 36).
                ink: InkLevel.mid,
              ),
              if (failed) ...[
                const SizedBox(width: Space.s3),
                Pill(
                  label: l10n.chatRetrySend,
                  emphasis: PillEmphasis.quiet,
                  onPressed: () => controller.retry(entry),
                ),
                const SizedBox(width: Space.s2),
                Pill(
                  label: l10n.chatDiscardMessage,
                  emphasis: PillEmphasis.quiet,
                  onPressed: () => controller.discard(entry),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final surface = SurfaceScope.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: Layout.gutter,
        vertical: Space.s3,
      ),
      // A hairline where a REAL edge exists: this strip sits against the
      // composer and the two are different planes (AP-2).
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: surface.hairline)),
      ),
      child: TwinninText.caption(text, ink: InkLevel.mid),
    );
  }
}

class _Failed extends StatelessWidget {
  const _Failed({required this.onRetry});

  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    return ContentColumn(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          TwinninText.title(l10n.chatErrorHeadline),
          const SizedBox(height: Space.s2),
          TwinninText.body(l10n.chatErrorBody, ink: InkLevel.mid),
          const SizedBox(height: Space.s6),
          Align(
            alignment: Alignment.centerLeft,
            child: Pill(label: l10n.chatErrorRetry, onPressed: () => onRetry()),
          ),
        ],
      ),
    );
  }
}
