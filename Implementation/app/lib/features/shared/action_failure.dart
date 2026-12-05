/// A screen's bottom action, with the failure of its last attempt stated above it (rule 5: every surface carries its
/// own error state). Added 2026-11-26 after the states audit found three approved screens — edit profile, interests,
/// dating preferences — whose save could fail with nothing on screen: the action simply stayed where it was.
///
/// The line is announced (live region) and sits next to the control it concerns, never on another screen. It is a
/// sentence in the reader's language passed in by the caller; never server prose (rule 50's sibling: refusals stay
/// indistinguishable, so their wording is the client's).
library;

import 'package:flutter/widgets.dart';

import '../../design/components/text.dart';
import '../../design/tokens/space.dart';

class ActionWithFailure extends StatelessWidget {
  const ActionWithFailure({required this.action, this.failure, super.key});

  final Widget action;
  final String? failure;

  @override
  Widget build(BuildContext context) {
    final f = failure;
    if (f == null) return action;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          liveRegion: true,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: Space.s6,
              vertical: Space.s2,
            ),
            child: TwinninText.caption(f, align: TextAlign.center),
          ),
        ),
        action,
      ],
    );
  }
}
