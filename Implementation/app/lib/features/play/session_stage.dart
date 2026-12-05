/// The surface a session in play deserves: the private escalation question between rounds, or the session's own
/// renderer on the stage. One builder, used by the Play tab and by a call (in-call games, 2026-11-26), so a game in a
/// call is the SAME game — same renderer, same server lifecycle, same reveal — and never a second implementation.
library;

import 'package:flutter/widgets.dart';

import '../../app/account_scope.dart';
import '../../domain/game.dart';
import '../../l10n/app_localizations.dart';
import 'chemistry_cards/chemistry_cards_stage.dart';
import 'escalation_offer.dart';
import 'guess_me/guess_me_stage.dart';
import 'play_controller.dart';
import 'red_green_flag/red_green_flag_stage.dart';
import 'stage/game_stage.dart' show DuoStage;
import 'stage/reactions.dart';
import 'who_is_more_likely/who_is_more_likely_stage.dart';
import 'would_you_rather/would_you_rather_stage.dart';

/// The level's name. Kept in English in every locale, like the game titles (product owner, 2026-11-26).
String levelName(IntensityLevel level) => switch (level) {
  IntensityLevel.icebreaker => 'Icebreaker',
  IntensityLevel.romantic => 'Romantic',
  IntensityLevel.flirty => 'Flirty',
  IntensityLevel.chemistry => 'Chemistry',
  IntensityLevel.spicy => 'Spicy',
};

class SessionStage extends StatelessWidget {
  const SessionStage({
    required this.controller,
    required this.onSafety,
    this.onLeave,
    super.key,
  });

  final PlayController controller;
  final VoidCallback onSafety;

  /// Where Leave goes. The Play tab leaves the session surface; a call goes back to the call — leaving a game never
  /// ends a call.
  final VoidCallback? onLeave;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    // PL-23/24, between rounds: the private escalation question, on the stage's own Theatre class. Nothing waits
    // after it is answered; the next round arrives at whichever level the server holds.
    final offer = c.escalation;
    if (offer != null) {
      return EscalationOfferScreen(
        offer: offer,
        levelName: levelName,
        onDecide: (raise) => c.decideEscalation(raise: raise),
      );
    }

    // In a session with a prompt in hand: the stage takes the whole surface and
    // the tab bar is suppressed (M1-UX-Architecture §3.2).
    if (c.phase == PlayPhase.playing && c.prompt != null) {
      // The renderer is chosen by the SESSION's game type. Each of the five has
      // its own composition, gesture, material and reveal; what they share is
      // the stage they are played on, never how they are played.
      final key = ValueKey('round-${c.prompt!.roundIndex}');
      final stage = switch (c.game) {
        GameType.wouldYouRather => WouldYouRatherStage(
          key: key,
          level: c.level,
          prompt: c.prompt!,
          roundLabel: L10n.of(context).gameRound(c.prompt!.roundIndex + 1),
          levelLabel: levelName(c.level),
          counterpartyName: c.counterpartyName,
          onAnswer: c.answer,
          reveal: c.pollReveal,
          onNextRound: c.nextRound,
          onLeave: onLeave ?? c.leave,
          onSafety: onSafety,
        ),
        GameType.whoIsMoreLikely => WhoIsMoreLikelyStage(
          key: key,
          level: c.level,
          prompt: c.prompt!,
          roundLabel: L10n.of(context).gameRound(c.prompt!.roundIndex + 1),
          levelLabel: levelName(c.level),
          counterpartyName: c.counterpartyName,
          onAnswer: c.answer,
          reveal: c.pollReveal,
          onNextRound: c.nextRound,
          onLeave: onLeave ?? c.leave,
          onSafety: onSafety,
        ),
        GameType.redGreenFlag => RedGreenFlagStage(
          key: key,
          level: c.level,
          prompt: c.prompt!,
          roundLabel: L10n.of(context).gameRound(c.prompt!.roundIndex + 1),
          levelLabel: levelName(c.level),
          counterpartyName: c.counterpartyName,
          onAnswer: c.answer,
          reveal: c.pollReveal,
          onNextRound: c.nextRound,
          onLeave: onLeave ?? c.leave,
          onSafety: onSafety,
        ),
        GameType.guessMe => GuessMeStage(
          key: key,
          level: c.level,
          prompt: c.prompt!,
          roundLabel: L10n.of(context).gameRound(c.prompt!.roundIndex + 1),
          levelLabel: levelName(c.level),
          counterpartyName: c.counterpartyName,
          onAnswer: c.answer,
          reveal: c.pollReveal,
          onNextRound: c.nextRound,
          onLeave: onLeave ?? c.leave,
          onSafety: onSafety,
        ),
        _ => ChemistryCardsStage(
          key: key,
          level: c.level,
          prompt: c.prompt!,
          roundLabel: L10n.of(context).gameRound(c.prompt!.roundIndex + 1),
          levelLabel: levelName(c.level),
          counterpartyName: c.counterpartyName,
          remainingInDeck: c.remainingInDeck,
          onAnswer: c.answer,
          reveal: c.pollReveal,
          onNextRound: c.nextRound,
          onLeave: onLeave ?? c.leave,
          onSafety: onSafety,
        ),
      };
      // PL-22: the reaction strip, for the stage to show after the reveal. Absent in a build with no server.
      final reactions = AccountScope.maybeOf(context)?.reactions;
      final session = c.sessionId;
      // CHEMISTRY THEATRE: the duo stage — who is playing, names only.
      final duo = DuoStage(youLabel: L10n.of(context).duoYou, themName: c.counterpartyName, child: stage);
      if (reactions == null || session == null) return duo;
      return StageReactions(
        client: reactions,
        sessionId: session,
        roundIndex: c.prompt!.roundIndex,
        counterpartyName: c.counterpartyName,
        child: duo,
      );
    }

    return const SizedBox.shrink();
  }
}
