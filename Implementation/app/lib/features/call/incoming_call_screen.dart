/// A call ringing here (M8-D).
///
/// **Class A Theatre, and dark regardless of the system appearance** (D-M2-38,
/// rule 22): a call is a theatre surface, and a ringing phone at noon is still
/// one. This is the composition rule a call shares with the game stage, and it
/// is the only thing it shares with it — there is no stage, no light pool
/// treatment borrowed from a renderer and no game material here.
///
/// **Two controls, and the asymmetry is deliberate.** Answer is the screen's
/// single accent-filled element (rule 22 permits exactly one); Decline is
/// outlined. Decline carries NO negative treatment — no red, no `state.danger`,
/// no failure sound, no shake (rules 24, 36). Refusing a call is a choice
/// somebody is entitled to make without the interface editorialising about it.
///
/// **No countdown, and no progress indicator.** The ring expires in 45 seconds
/// server-side, and the client knows when — but a ticking clock on a decision
/// about whether to speak to somebody is pressure the product has no reason to
/// apply, and rule 29 forbids a progress indicator while waiting on another
/// person. When it expires the surface simply goes away, because the poll stops
/// returning it.
library;

import 'package:flutter/widgets.dart';

import '../../design/components/pill.dart';
import '../../design/components/screen.dart';
import '../../design/components/text.dart';
import '../../design/surface.dart';
import '../../design/theme.dart';
import '../../design/tokens/space.dart';
import '../../domain/calls.dart';
import '../../l10n/app_localizations.dart';

class IncomingCallScreen extends StatelessWidget {
  const IncomingCallScreen({
    required this.call,
    required this.onAnswer,
    required this.onDecline,
    this.busy = false,
    super.key,
  });

  final IncomingCall call;
  final VoidCallback onAnswer;
  final VoidCallback onDecline;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);

    // A WHOLE SENTENCE PER MEDIUM, not "Incoming call" with a medium appended.
    // French orders this differently, and a surface is not complete until it is
    // complete in every required locale (rule 9).
    final line = call.medium == CallMedium.video
        ? l10n.callIncomingVideo(call.displayName)
        : l10n.callIncomingVoice(call.displayName);

    return TwinninScreen(
      surfaceClass: SurfaceClass.theatre,
      child: ContentColumn(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Spacer(),
            TwinninText.displayL(call.displayName),
            const SizedBox(height: Space.s2),
            TwinninText.body(line, ink: InkLevel.mid),
            const Spacer(),
            // The single accent fill on this screen.
            Pill(
              label: l10n.callAnswer,
              emphasis: PillEmphasis.filled,
              expand: true,
              onPressed: busy ? null : onAnswer,
            ),
            const SizedBox(height: Space.s3),
            Pill(
              label: l10n.callDecline,
              expand: true,
              onPressed: busy ? null : onDecline,
            ),
            const SizedBox(height: Space.s8),
          ],
        ),
      ),
    );
  }
}
