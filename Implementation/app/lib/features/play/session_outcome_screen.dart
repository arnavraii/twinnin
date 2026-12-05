/// The end of a session: the Keep Talking decision, and its outcome (M8-B).
///
/// This is the screen rule 75 was holding the branded copy for, and the
/// conditions it was gated under are the whole design of this file.
///
/// **1. The decision is PRIVATE and mutual-consent** (PL-27, PL-30, rule 78).
/// `app.record_keep_talking` returns `mutual` only on an authoritative
/// both-said-yes, and one indistinguishable `closed` for every other state —
/// they declined, both declined, the caller declined, **or they have not decided
/// yet.** There is no `pending`, no counterparty field and no timestamp, so:
///
/// * there is **no "waiting for them to accept" state** and **no progress
///   indicator** while the other person decides — on a private consent decision
///   the length of a wait is the answer (rule 29);
/// * the non-mutual surface is **identical regardless of who declined or
///   whether both did**, so no UI difference becomes a side channel.
///
/// **2. `twinninMutualOutcome` renders ONLY on the server's `mutual`.** Never
/// because two local states look positive (rule 6). The only thing this screen
/// switches on is [KeepTalkingOutcome], which is parsed from the server's one
/// word and has exactly two values.
///
/// **3. `buzzedOffDisclosedOutcome` is NOT in this file and must never be.**
/// Rendering it on `closed` would announce that the other person declined — on
/// a decision whose entire design is that nobody learns that.
/// `test/keep_talking_privacy_test.dart` fails if the string reaches this
/// feature.
///
/// **4. The non-mutual ending is playful, never punitive** (rules 24, 25, 36).
/// No red, no `state.danger`, no failure sound, no warning haptic, no shake, no
/// negative score, no humiliation animation. And the positive outcome gets no
/// casino or confetti treatment, because there is no gamification layer to
/// reward.
library;

import 'package:flutter/widgets.dart';

import '../../design/components/brand_gold.dart';
import '../../design/components/brand_mark.dart';
import '../../design/components/pill.dart';
import '../../design/components/text.dart';
import '../../design/surface.dart';
import '../../design/theme.dart';
import '../../design/tokens/space.dart';
import '../../domain/game.dart';
import '../../l10n/app_localizations.dart';

class SessionOutcomeScreen extends StatelessWidget {
  const SessionOutcomeScreen({
    required this.counterpartyName,
    required this.outcome,
    required this.onDecide,
    required this.onOpenConnections,
    required this.onBackToPlay,
    this.busy = false,
    super.key,
  });

  final String counterpartyName;

  /// Null until the server has answered. **Not a third outcome**: it is "this
  /// person has not decided yet", which is the caller's own state and is theirs
  /// to know.
  final KeepTalkingOutcome? outcome;

  final Future<void> Function({required bool keep}) onDecide;
  final VoidCallback onOpenConnections;
  final VoidCallback onBackToPlay;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    // Class A Theatre. The session's last beat belongs to the stage it was played on, and a game surface stays dark
    // regardless of system appearance (D-M2-38). CHEMISTRY THEATRE (2026-12-05, page 17): the decision and the mutual
    // outcome stand on the two ribbons meeting in gold; the closed ending on the quiet stage. The DECISION and every
    // closed reality share ONE treatment, so nothing here can time or tell who declined (PL-30).
    return SurfaceScope(
      surface: Surface.resolve(
        surfaceClass: SurfaceClass.theatre,
        systemBrightness: Brightness.dark,
      ),
      child: BrandFrame(
        scene: outcome == KeepTalkingOutcome.closed
            ? TheatreScene.stage
            : TheatreScene.meet,
        child: ContentColumn(
          child: switch (outcome) {
            null => _Decision(
              counterpartyName: counterpartyName,
              onDecide: onDecide,
              busy: busy,
            ),
            KeepTalkingOutcome.mutual => _Mutual(onOpen: onOpenConnections),
            KeepTalkingOutcome.closed => _Closed(onBack: onBackToPlay),
          },
        ),
      ),
    );
  }
}

class _Decision extends StatelessWidget {
  const _Decision({
    required this.counterpartyName,
    required this.onDecide,
    required this.busy,
  });

  final String counterpartyName;
  final Future<void> Function({required bool keep}) onDecide;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        TwinninText.displayL(l10n.keepTalkingHeadline(counterpartyName)),
        const SizedBox(height: Space.s3),
        // Stated before the choice, because fear of the other person being told
        // is what makes a private decision feel unsafe to make honestly.
        TwinninText.body(l10n.keepTalkingPrivate, ink: InkLevel.mid),
        const SizedBox(height: Space.s8),

        // Two real controls. Declining is a route, not a text link, and not a
        // lesser treatment: a decline rendered as a dismissal teaches people to
        // answer strategically, which is what rules 24 and 25 exist to prevent.
        Pill(
          label: l10n.keepTalkingYes,
          emphasis: PillEmphasis.filled,
          expand: true,
          onPressed: busy ? null : () => onDecide(keep: true),
        ),
        const SizedBox(height: Space.s3),
        Pill(
          label: l10n.keepTalkingNo,
          emphasis: PillEmphasis.outlined,
          expand: true,
          onPressed: busy ? null : () => onDecide(keep: false),
        ),

        // The request only, and deliberately not a wait on the other person.
        // There is no state here that could time how long they took.
        if (busy) ...[
          const SizedBox(height: Space.s4),
          TwinninText.caption(l10n.keepTalkingDeciding, ink: InkLevel.mid),
        ],
      ],
    );
  }
}

/// The authoritative mutual outcome, and the only place the branded string may
/// render (rule 75).
class _Mutual extends StatelessWidget {
  const _Mutual({required this.onOpen});

  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        // The approved brand artwork, beside the sentence and never inside it
        // (CR-034). It is drawn, so there is no emoji codepoint to leak into a
        // string, a label or a notification; it is `ExcludeSemantics`, so a
        // screen reader hears the sentence; and the sentence below reads
        // correctly with the mark absent, because the mark is never the sole
        // carrier of meaning.
        //
        // No burst, no confetti, no casino treatment: there is no gamification
        // layer here to reward (rule 25).
        const Align(alignment: Alignment.centerLeft, child: SparkleMark()),
        const SizedBox(height: Space.s4),
        // RENDERED ONLY HERE, reached only from the server's `mutual`.
        TwinninText.displayL(l10n.twinninMutualOutcome),
        const SizedBox(height: Space.s3),
        TwinninText.body(l10n.twinninMutualBody, ink: InkLevel.mid),
        const SizedBox(height: Space.s8),
        Pill(
          label: l10n.twinninMutualAction,
          // Outlined, not filled: the sparkle is already this screen's single
          // accent-carrying element (rule 22).
          emphasis: PillEmphasis.outlined,
          expand: true,
          onPressed: onOpen,
        ),
      ],
    );
  }
}

/// The private non-mutual ending.
///
/// **One surface for four realities** — they declined, both declined, the caller
/// declined, or nobody has decided yet. Identical copy, identical treatment,
/// identical timing, because any difference between them would be a side channel
/// that discloses what PL-30 refuses to disclose.
///
/// `buzzedOffDisclosedOutcome` deliberately does not appear here.
class _Closed extends StatelessWidget {
  const _Closed({required this.onBack});

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        // No glyph, no mark, no colour event. Playful in wording and plain in
        // treatment: no red, no `state.danger`, no downward arrow, nothing that
        // reads as a loss (rules 24, 36).
        TwinninText.displayL(l10n.keepTalkingClosedHeadline),
        const SizedBox(height: Space.s3),
        TwinninText.body(l10n.keepTalkingClosedBody, ink: InkLevel.mid),
        const SizedBox(height: Space.s8),
        Pill(
          label: l10n.keepTalkingClosedAction,
          emphasis: PillEmphasis.outlined,
          expand: true,
          onPressed: onBack,
        ),
      ],
    );
  }
}
