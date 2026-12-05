/// PL-22 — the four fixed reactions, after a reveal (product owner, 2026-11-26).
///
/// SHARED STAGE CHROME, like Leave and Safety (rule 79): the same four text controls under every renderer, because a
/// reaction is about the reveal, not about how a game is played — none of the four axes (composition, gesture,
/// material, reveal path) is touched. A renderer only says WHEN it has revealed; the stage decides nothing else.
///
/// * **Only after the reveal.** The server refuses a reaction to an unrevealed round, and the strip is not built
///   before it, so a reaction can never hint at an answer.
/// * **Text, never emoji** (rule 29), and none negative (rules 24, 36). No counts, no totals (rule 25).
/// * **No free text.** Free-text messaging is the persistent chat a mutual Keep Talking creates; before that outcome
///   the four fixed reactions are all there is.
/// * The other person's reaction arrives by polling the server while the reveal is on screen; it is announced
///   through a live region so a screen-reader user hears it without hunting for it.
library;

import 'dart:async';

import 'package:flutter/widgets.dart';

import '../../../design/components/pill.dart';
import '../../../design/components/text.dart';
import '../../../design/surface.dart';
import '../../../design/tokens/space.dart';
import '../../../domain/in_call.dart';
import '../../../domain/result.dart';
import '../../../l10n/app_localizations.dart';

/// Which round the strip belongs to, and how to reach the server. Provided by whatever surface hosts the stage (the
/// Play tab, or a call); absent in a build with no server, where no strip is shown.
class StageReactions extends InheritedWidget {
  const StageReactions({
    required this.client,
    required this.sessionId,
    required this.roundIndex,
    required this.counterpartyName,
    required super.child,
    super.key,
  });

  final ReactionsClient client;
  final String sessionId;
  final int roundIndex;
  final String counterpartyName;

  static StageReactions? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<StageReactions>();

  @override
  bool updateShouldNotify(StageReactions old) =>
      client != old.client ||
      sessionId != old.sessionId ||
      roundIndex != old.roundIndex;
}

String reactionText(L10n l10n, RoundReaction r) => switch (r) {
  RoundReaction.surprised => l10n.reactionSurprised,
  RoundReaction.seeYourPoint => l10n.reactionSeeYourPoint,
  RoundReaction.keepGoing => l10n.reactionKeepGoing,
  RoundReaction.wasFun => l10n.reactionWasFun,
};

class ReactionStrip extends StatefulWidget {
  const ReactionStrip({required this.scope, this.interval, super.key});

  final StageReactions scope;

  /// How often the other person's reaction is asked for. Injected by tests.
  final Duration? interval;

  @override
  State<ReactionStrip> createState() => _ReactionStripState();
}

class _ReactionStripState extends State<ReactionStrip> {
  RoundReaction? _mine;
  RoundReaction? _theirs;
  bool _sending = false;
  bool _failed = false;
  Timer? _poll;

  /// The four reactions are offered in a small panel that opens over the stage, anchored to the React control.
  final _panel = OverlayPortalController();
  final _anchor = GlobalKey();

  @override
  void initState() {
    super.initState();
    _read();
    _poll = Timer.periodic(
      widget.interval ?? const Duration(seconds: 3),
      (_) => _read(),
    );
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  Future<void> _read() async {
    final s = widget.scope;
    final r = await s.client.list(
      sessionId: s.sessionId,
      roundIndex: s.roundIndex,
    );
    if (!mounted) return;
    // A failed read is silence, not "no reaction": the next tick asks again.
    if (r case Ok<RoundReactions>(:final value)) {
      setState(() {
        _mine = value.mine ?? _mine;
        _theirs = value.theirs;
      });
    }
  }

  Future<void> _send(RoundReaction reaction) async {
    if (_sending) return;
    final s = widget.scope;
    if (_panel.isShowing) _panel.hide();
    setState(() {
      _sending = true;
      _failed = false;
    });
    final r = await s.client.send(
      sessionId: s.sessionId,
      roundIndex: s.roundIndex,
      reaction: reaction,
    );
    if (!mounted) return;
    setState(() {
      _sending = false;
      if (r.isOk) {
        _mine = reaction;
      } else {
        _failed = true;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final theirs = _theirs;
    // THE STAGE IS NOT A TwinninScreen: it paints its own Class A Theatre ground and text. The strip's components
    // resolve their ink from a surface, so it declares the stage's — Theatre, dark regardless of the system
    // (D-M2-38) — rather than inheriting whatever happens to be above the stage (found by test: none is).
    return SurfaceScope(
      surface: Surface.resolve(
        surfaceClass: SurfaceClass.theatre,
        systemBrightness: Brightness.dark,
      ),
      child: _strip(l10n, theirs),
    );
  }

  // ONE ROW OF HEIGHT, AND EVERY REACTION ONE TAP AWAY (emulator + test/reaction_layout_test.dart, 2026-11-26).
  // The strip sits between a renderer's composition and its footer, and Red Flag, Green Flag reserves fixed air for its
  // flags: a wrapped strip (~275 dp, then ~110 dp) overflowed it, and a single sideways-scrolling row fitted but hid
  // two of the four reactions off-screen. So the strip is ONE control-height row — the other person's reaction (or a
  // failure) and a React control — and the four reactions open in a small SOLID panel over the stage (never
  // translucent, rule 27), closing as soon as one is chosen. The React control shows the person's own choice once made.
  Widget _strip(L10n l10n, RoundReaction? theirs) {
    final line = _failed
        ? l10n.reactionFailed
        : theirs != null
        ? l10n.reactionTheirs(
            widget.scope.counterpartyName,
            reactionText(l10n, theirs),
          )
        : null;
    final mine = _mine;
    return Padding(
      padding: const EdgeInsets.only(bottom: Space.s1),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (line != null)
            Flexible(
              child: Padding(
                padding: const EdgeInsets.only(right: Space.s3),
                // Their reaction and a failure are announced, not only shown.
                child: Semantics(
                  liveRegion: true,
                  child: TwinninText.body(line),
                ),
              ),
            ),
          KeyedSubtree(
            key: _anchor,
            child: OverlayPortal(
              controller: _panel,
              overlayChildBuilder: (context) => _Panel(
                anchor: _anchor,
                mine: mine,
                sending: _sending,
                onChoose: _send,
                onDismiss: _panel.hide,
              ),
              child: Semantics(
                selected: mine != null,
                child: Pill(
                  label: mine == null
                      ? l10n.reactionsCaption
                      : reactionText(l10n, mine),
                  onPressed: _sending ? null : _panel.toggle,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The four reactions, in a solid Theatre panel anchored above the React control. A tap anywhere else closes it.
class _Panel extends StatelessWidget {
  const _Panel({
    required this.anchor,
    required this.mine,
    required this.sending,
    required this.onChoose,
    required this.onDismiss,
  });

  final GlobalKey anchor;
  final RoundReaction? mine;
  final bool sending;
  final ValueChanged<RoundReaction> onChoose;
  final VoidCallback onDismiss;

  /// Distance from the bottom of the overlay to just above the React control.
  double _bottomOffset(BuildContext context) {
    final target = anchor.currentContext?.findRenderObject() as RenderBox?;
    final overlay =
        Overlay.of(context).context.findRenderObject() as RenderBox?;
    if (target == null || overlay == null || !target.hasSize) {
      return Space.s18 * 2;
    }
    final top = target.localToGlobal(Offset.zero, ancestor: overlay).dy;
    return overlay.size.height - top + Space.s2;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final surface = Surface.resolve(
      surfaceClass: SurfaceClass.theatre,
      systemBrightness: Brightness.dark,
    );
    return Stack(
      children: [
        // The dismiss area catches taps and paints nothing: the stage stays exactly as readable as it was.
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onDismiss,
            excludeFromSemantics: true,
          ),
        ),
        // Placed from the React control's measured position, ABOVE it, centred on the screen. (A transform follower
        // was tried first and reported the panel off the top of the screen in a test probe.)
        Positioned(
          left: Space.s4,
          right: Space.s4,
          bottom: _bottomOffset(context),
          child: Center(
            child: SurfaceScope(
              surface: surface,
              child: Semantics(
                container: true,
                label: l10n.reactionsCaption,
                explicitChildNodes: true,
                child: ColoredBox(
                  color: surface.floating,
                  child: Padding(
                    padding: const EdgeInsets.all(Space.s3),
                    child: IntrinsicWidth(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final r in RoundReaction.values)
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                vertical: Space.s1,
                              ),
                              child: Semantics(
                                selected: mine == r,
                                child: Pill(
                                  label: reactionText(l10n, r),
                                  // Chosen: the hairline stays; the rest drop to ink only. Shape carries the state.
                                  emphasis: mine == null || mine == r
                                      ? PillEmphasis.outlined
                                      : PillEmphasis.quiet,
                                  onPressed: sending ? null : () => onChoose(r),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
