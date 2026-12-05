/// PL-23 / PL-24 — the escalation question (FDD 5.9, M1 §5.2, M4 §4 and §5).
///
/// One private question between rounds: "go up one level?". Its rules, all binding:
///
/// * **Both options are equally weighted** (M4 §5): two identical outlined pills, neither accent-filled, neither
///   first by size. Staying is not the "secondary" choice.
/// * **No indication that the other person is waiting or has answered** (M4 §5, rule 29). There is no waiting
///   state after an answer and no outcome screen: the next round simply arrives, at whichever level the server
///   holds, and both people learn of a raise together.
/// * **A decline is never attributed and never penalised** (P2, rule 24): the copy says so before the choice.
/// * Theatre class (D-M2-38): the question belongs to the stage, which stays dark.
/// * The prompt is read in full by a screen reader, both options announced equally (M4 §5's escalation row).
library;

import 'package:flutter/widgets.dart';

import '../../design/components/pill.dart';
import '../../design/components/screen.dart';
import '../../design/components/text.dart';
import '../../design/surface.dart';
import '../../design/theme.dart';
import '../../design/tokens/space.dart';
import '../../domain/game.dart';
import '../../l10n/app_localizations.dart';

class EscalationOfferScreen extends StatefulWidget {
  const EscalationOfferScreen({
    required this.offer,
    required this.levelName,
    required this.onDecide,
    super.key,
  });

  final EscalationOffer offer;
  final String Function(IntensityLevel level) levelName;

  /// The answer. The surface does not wait for anything after it.
  final void Function(bool raise) onDecide;

  @override
  State<EscalationOfferScreen> createState() => _EscalationOfferScreenState();
}

class _EscalationOfferScreenState extends State<EscalationOfferScreen> {
  bool _answered = false;

  void _decide(bool raise) {
    if (_answered) return;
    setState(() => _answered = true);
    widget.onDecide(raise);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final to = widget.levelName(widget.offer.to);
    final from = widget.levelName(widget.offer.from);
    return TwinninScreen(
      surfaceClass: SurfaceClass.theatre,
      child: ContentColumn(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              header: true,
              child: TwinninText.displayM(
                l10n.escalationQuestion(to),
                align: TextAlign.center,
              ),
            ),
            const SizedBox(height: Space.s4),
            TwinninText.body(
              l10n.escalationExplainer(from),
              ink: InkLevel.mid,
              align: TextAlign.center,
            ),
            const SizedBox(height: Space.s10),
            // EQUAL WEIGHT: same component, same emphasis, same width. Order is reading order only.
            Pill(
              label: l10n.escalationYes(to),
              expand: true,
              onPressed: _answered ? null : () => _decide(true),
            ),
            const SizedBox(height: Space.s4),
            Pill(
              label: l10n.escalationStay(from),
              expand: true,
              onPressed: _answered ? null : () => _decide(false),
            ),
          ],
        ),
      ),
    );
  }
}
