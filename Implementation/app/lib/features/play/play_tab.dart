/// PL-01 Play — the lobby, and the way into a game.
///
/// It is deliberately plain. The lobby is a Class B utility surface, not a
/// stage: the theatre begins when the session does, and a lobby dressed as a
/// stage would spend the stage's impact before the game starts.
///
/// **TWINNIN UI redesign §3.2 (2026-12-01).** The lobby now leads with a Game Now hero (the screen's one gold fill,
/// "Find someone to play with" — the existing Game Now entry, unchanged behind it), then CONTINUE PLAYING for a real
/// session, then invitations, then each match with the games as distinct tiles (one glyph per game; the titles are the
/// existing English names — game copy is the owner's, and no description is invented). The panels are the app-wide
/// charcoal-and-gold treatment (CR-065); behaviour, polling and every server call are unchanged.
///
/// Everything here is **server state**. The matches come from `matches-list`, the
/// invitation and session come from `games-state`, and the intensity level is the
/// one the server stored when the session was created — the client never picks a
/// level, because comfort is a ceiling and every new pairing starts at Icebreaker
/// (rule 15).
library;

import '../account/you_routes.dart' show openProfileDetails;
import '../../app/account_scope.dart';
import 'game_now.dart';
import 'dart:async';

import 'package:flutter/material.dart' show Icons;
import 'package:flutter/widgets.dart';

import '../../design/components/brand_gold.dart';
import '../../design/components/theatre.dart';
import '../../design/tokens/shape.dart';

import '../../design/components/text.dart';
import '../../design/tokens/colours.dart';
import '../../design/tokens/space.dart';
import '../../design/tokens/typography.dart';
import '../../domain/discovery.dart' show MatchSummary;
import '../../domain/game.dart';
import '../../l10n/app_localizations.dart';
import '../../domain/result.dart';
import 'play_controller.dart';
import 'session_stage.dart';

/// The display name of a game, from its wire value.
///
/// One place, so a surface cannot name a game the session is not playing — which
/// the lobby did, by holding 'Chemistry Cards' as a literal.
///
/// The three unbuilt renderers are named honestly rather than hidden: they exist
/// in the catalogue, and a name is not a claim that the renderer is finished.
String gameName(String wire) => switch (wire) {
  'chemistry_cards' => 'Chemistry Cards',
  'would_you_rather' => 'Would You Rather',
  'who_is_more_likely' => 'Who Is More Likely',
  'guess_me' => 'Guess Me',
  'red_green_flag' => 'Red Flag, Green Flag',
  _ => 'Game',
};

class PlayTab extends StatefulWidget {
  const PlayTab({
    required this.controller,
    required this.matches,
    this.onSafety,
    this.openGameNow = false,
    this.onGameNowOpened,
    super.key,
  });

  final PlayController controller;

  /// A tapped Game Now push: open the Game Now screen once, which reads the card from the server.
  final bool openGameNow;
  final VoidCallback? onGameNowOpened;

  /// The live matches this participant may invite. A match grants PLAY, not chat
  /// or date plans (CN-03).
  final Future<Result<List<MatchSummary>>> Function() matches;

  /// FDD 5.8: Report and Block from the game room, for the person being played with. Null in a build with no
  /// server, where the stage's Safety control then does nothing it cannot do.
  final void Function(String counterpartyId, String name, String sessionId)?
  onSafety;

  @override
  State<PlayTab> createState() => _PlayTabState();
}

class _PlayTabState extends State<PlayTab> {
  List<MatchSummary> _matches = const [];
  bool _loading = true;
  String? _error;
  Timer? _poll;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onController);
    _load();
    _maybeOpenGameNow();
    // The lobby polls while it is open.
    //
    // Without it an invitee never learns they were invited, and a participant
    // who invited someone never learns they joined — both would sit on a screen
    // that is quietly out of date. It is a POLL rather than a subscription
    // because realtime is a transport for server-authored changes and belongs
    // to the milestone that adds it (TDD E2); and it stops the moment a round is
    // in hand, because the stage has its own authoritative reveal poll and two
    // clocks on one surface is one too many.
    _poll = Timer.periodic(const Duration(seconds: 3), (_) {
      if (widget.controller.phase != PlayPhase.playing) {
        widget.controller.refresh();
      }
    });
  }

  @override
  void dispose() {
    _poll?.cancel();
    widget.controller.removeListener(_onController);
    super.dispose();
  }

  void _onController() => setState(() {});

  void _maybeOpenGameNow() {
    if (!widget.openGameNow) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final client = AccountScope.maybeOf(context)?.gameNow;
      widget.onGameNowOpened?.call();
      if (client != null && widget.controller.session == null) {
        _openGameNow(context, client);
      }
    });
  }

  @override
  void didUpdateWidget(PlayTab old) {
    super.didUpdateWidget(old);
    if (widget.openGameNow && !old.openGameNow) _maybeOpenGameNow();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final res = await widget.matches();
    if (!mounted) return;
    switch (res) {
      case Ok(:final value):
        setState(() {
          _matches = value;
          _loading = false;
        });
      case Failure(:final failure):
        setState(() {
          _error = failure.code;
          _loading = false;
        });
    }
    await widget.controller.refresh();
  }

  void _safety() {
    final c = widget.controller;
    final id = c.counterpartyId;
    final session = c.sessionId;
    if (id != null && session != null) {
      widget.onSafety?.call(id, c.counterpartyName, session);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final l10n = L10n.of(context);

    // The escalation question and the stage take the whole surface; the same builder serves a call (in-call games).
    if (c.escalation != null ||
        (c.phase == PlayPhase.playing && c.prompt != null)) {
      return SessionStage(controller: c, onSafety: _safety);
    }

    final gameNow = c.session == null
        ? AccountScope.maybeOf(context)?.gameNow
        : null;

    // TOP-ALIGNED. The shell's AnimatedSwitcher centres its child, and a scroll view shorter than the screen
    // shrinks to its content — so a lobby with little in it floated to the middle of the screen (seen on the
    // emulator, 2026-12-02). The lobby reads from the top, whatever it holds.
    // CHEMISTRY THEATRE (2026-12-05, page 15): the Stage — rose light from one side, teal from the other.
    return Stack(
      children: [
        // CHEMISTRY FIELD (2026-12-06): the Duo Stage. Its central gold glow is a little stronger while a game the
        // server knows about is in hand — a state the lobby already holds, never an invented one.
        Positioned.fill(
          child: TwinninChemistryBackground(
            variant: ChemistryVariant.play,
            link: c.session == null
                ? ChemistryLink.apart
                : ChemistryLink.playing,
          ),
        ),
        Align(
          alignment: Alignment.topCenter,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              Layout.gutter,
              Space.s6,
              Layout.gutter,
              Space.s10,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Never "Five games" — the catalogue size is not in consumer copy
                // (rule 34, FDD C4).
                TwinninText.displayL(l10n.playTitle),
                const SizedBox(height: Space.s2),
                TwinninText.body(l10n.playIntro),
                const SizedBox(height: Space.s6),

                // PL-01 -> PL-04: Game Now, when there is no session in hand. Absent in a build with no server.
                if (gameNow != null) ...[
                  _GameNowHero(onFind: () => _openGameNow(context, gameNow)),
                  const SizedBox(height: Space.s6),
                ],

                if (c.phase == PlayPhase.resuming || c.session != null)
                  _SessionRow(controller: c),

                for (final invite in c.invitations)
                  _InvitationRow(invitation: invite, controller: c),

                if (_loading)
                  Padding(
                    padding: const EdgeInsets.only(top: Space.s4),
                    child: TwinninText.caption(l10n.playLoadingMatches),
                  )
                else if (_error != null)
                  _Retry(onRetry: _load)
                else if (_matches.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: Space.s4),
                    child: TwinninText.caption(l10n.playNoMatches),
                  )
                else ...[
                  const SizedBox(height: Space.s4),
                  TheatreSectionLabel(l10n.playSectionChoose),
                  const SizedBox(height: Space.s1),
                  _SectionLabel(l10n.playYourMatches),
                  // One group per match: who, then the games as tiles. Never a count
                  // of the games (rule 34) — the names are shown, the catalogue size
                  // is not stated anywhere a user can read it.
                  for (final m in _matches) ...[
                    const SizedBox(height: Space.s4),
                    _MatchGames(
                      match: m,
                      busy: c.busy,
                      onInvite: (g) => c.invite(m, g),
                    ),
                  ],
                ],

                if (c.notice != null)
                  Padding(
                    padding: const EdgeInsets.only(top: Space.s6),
                    child: TwinninText.caption(playNoticeText(l10n, c.notice!)),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  void _openGameNow(BuildContext context, GameNowClient client) {
    final navigator = Navigator.of(context);
    final gn = GameNowController(
      client: client,
      // The session exists: back to the Play tab, which reads it from the server and runs the ordinary lobby.
      onStarted: () {
        navigator.maybePop();
        widget.controller.refresh();
      },
    );
    navigator
        .push(
          PageRouteBuilder<void>(
            pageBuilder: (routeContext, _, _) => GameNowScreen(
              controller: gn,
              gameName: gameName,
              onBack: () => Navigator.of(routeContext).maybePop(),
              onCompleteProfile: () {
                final scope = AccountScope.maybeOf(context);
                final account = scope?.client;
                final profile = scope?.profile;
                if (account == null || profile == null) return;
                unawaited(
                  // The refusal is for profile ESSENTIALS (0137): they are on Profile Details.
                  openProfileDetails(routeContext, account, profile).then((_) {
                    profile.refresh();
                    gn.reset();
                  }),
                );
              },
            ),
          ),
        )
        .whenComplete(() {
          // Leaving the screen while searching leaves the pool: availability is presence, not a background job.
          // detach() does that once, whichever comes first — this, or the screen being torn down without its route
          // completing.
          gn.detach();
          gn.dispose();
        });
  }
}

class _SessionRow extends StatelessWidget {
  const _SessionRow({required this.controller});

  final PlayController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final s = controller.session;
    if (s == null) {
      return Padding(
        padding: const EdgeInsets.only(bottom: Space.s6),
        child: TwinninText.caption(l10n.playStarting),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: Space.s6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TheatreSectionLabel(l10n.playInProgress),
          const SizedBox(height: Space.s2),
          _PanelRow(
            glyph: gameGlyph(s.game),
            // The SESSION's game, not the last one this client invited — the
            // invitation may have been the other participant's, and a hardcoded
            // name here said "Chemistry Cards" over a Would You Rather session.
            title: l10n.playSessionWith(gameName(s.game), s.counterpartyName),
            // No "waiting for them to be ready" duration, and no timestamp.
            detail: s.bothReady ? l10n.playBothReady : l10n.playTapWhenReady,
            onTap: controller.busy ? null : controller.enter,
          ),
        ],
      ),
    );
  }
}

class _InvitationRow extends StatelessWidget {
  const _InvitationRow({required this.invitation, required this.controller});

  final PendingInvitation invitation;
  final PlayController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    // The INVITATION's game (M11-F): this row said "Chemistry Cards — accept"
    // for every game, in English only.
    final game = gameName(invitation.game);
    return Padding(
      padding: const EdgeInsets.only(bottom: Space.s6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _SectionLabel(l10n.playInvitationCaption),
          if (invitation.isInvitee)
            _PanelRow(
              glyph: gameGlyph(invitation.game),
              title: l10n.playInvitationReceived(invitation.counterpartyName),
              detail: l10n.playInvitationAccept(game),
              onTap: controller.busy
                  ? null
                  : () => controller.accept(invitation),
            )
          else
            _PanelRow(
              glyph: gameGlyph(invitation.game),
              title: l10n.playInvitationSent(invitation.counterpartyName),
              // Factual, no urgency language and no elapsed time.
              detail: l10n.playInvitationSentDetail(game),
              onTap: null,
            ),
        ],
      ),
    );
  }
}

/// The Game Now hero: the lobby's primary action and its one gold fill.
class _GameNowHero extends StatelessWidget {
  const _GameNowHero({required this.onFind});

  final VoidCallback onFind;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    return Container(
      padding: const EdgeInsets.all(Space.s5),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(Radii.object),
        gradient: BrandGold.heroPanel,
        border: Border.all(color: BrandGold.ring),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const _Glyph(icon: Icons.bolt, size: 44),
              const SizedBox(width: Space.s4),
              Expanded(
                child: Semantics(
                  header: true,
                  child: BrandText(
                    l10n.gameNowRow,
                    TypeScale.title,
                    BrandGold.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: Space.s3),
          BrandText(
            l10n.gameNowRowDetail,
            TypeScale.body,
            BrandGold.textSecondary,
          ),
          const SizedBox(height: Space.s5),
          SizedBox(
            width: double.infinity,
            child: BrandButton(label: l10n.gameNowChoose, onPressed: onFind),
          ),
        ],
      ),
    );
  }
}

/// One match and the games that can be played with them, as tiles in a row that scrolls sideways.
class _MatchGames extends StatelessWidget {
  const _MatchGames({
    required this.match,
    required this.busy,
    required this.onInvite,
  });

  final MatchSummary match;
  final bool busy;
  final void Function(GameType game) onInvite;

  // All five now that the fifth renderer exists. The list is explicit rather
  // than `GameType.values` so that adding a game to the enum never puts an
  // unbuilt renderer in front of a player.
  static const _games = [
    GameType.chemistryCards,
    GameType.wouldYouRather,
    GameType.whoIsMoreLikely,
    GameType.guessMe,
    GameType.redGreenFlag,
  ];

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            _Initial(name: match.displayName),
            const SizedBox(width: Space.s3),
            Expanded(
              child: BrandText(
                match.displayName,
                TypeScale.bodyL,
                BrandGold.textPrimary,
              ),
            ),
          ],
        ),
        const SizedBox(height: Space.s3),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final g in _games) ...[
                _GameTile(
                  glyph: gameGlyph(g.wire),
                  title: gameName(g.wire),
                  action: busy ? l10n.playInviting : l10n.playInvite,
                  onTap: busy ? null : () => onInvite(g),
                ),
                const SizedBox(width: Space.s3),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// A game, as a tile: its glyph, its name, and the action. 148 dp wide, so a long French action still wraps inside.
class _GameTile extends StatelessWidget {
  const _GameTile({
    required this.glyph,
    required this.title,
    required this.action,
    required this.onTap,
  });

  final IconData glyph;
  final String title;
  final String action;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: onTap != null,
    enabled: onTap != null,
    label: '$title. $action',
    excludeSemantics: true,
    child: BrandTap(
      radius: BorderRadius.circular(16),
      onTap: onTap,
      child: Opacity(
        opacity: onTap == null ? 0.55 : 1,
        // CHEMISTRY THEATRE: a game as a THEATRE TICKET (page 15) — notched sides, a perforated stub with the action.
        child: Container(
          width: 156,
          decoration: const ShapeDecoration(
            shape: TicketBorder(side: BorderSide(color: BrandGold.ring)),
            gradient: BrandGold.heroPanel,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  Space.s4,
                  Space.s4,
                  Space.s4,
                  Space.s3,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _Glyph(icon: glyph, size: 36),
                    const SizedBox(height: Space.s3),
                    BrandText(
                      title,
                      TypeScale.label.copyWith(fontWeight: FontWeight.w600),
                      BrandGold.textPrimary,
                    ),
                  ],
                ),
              ),
              const _Perforation(),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  Space.s4,
                  Space.s2,
                  Space.s4,
                  Space.s3,
                ),
                child: BrandText(action, TypeScale.caption, BrandGold.light),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// The dashed line between a ticket's face and its stub.
class _Perforation extends StatelessWidget {
  const _Perforation();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: Space.s3),
    child: LayoutBuilder(
      builder: (context, box) => Row(
        children: [
          for (var i = 0; i < (box.maxWidth / 8).floor(); i++)
            Container(
              width: 4,
              height: 1,
              margin: const EdgeInsets.only(right: 4),
              color: BrandGold.cardEdge,
            ),
        ],
      ),
    ),
  );
}

/// A ticket's outline: rounded corners and a semicircular notch on each side, level with the perforation.
class TicketBorder extends ShapeBorder {
  const TicketBorder({
    this.side = BorderSide.none,
    this.radius = 16,
    this.notch = 8,
    this.notchAt = 0.66,
  });

  final BorderSide side;
  final double radius;
  final double notch;

  /// Where the notches sit, as a fraction of the height.
  final double notchAt;

  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.all(side.width);

  Path _path(Rect r) {
    final y = r.top + r.height * notchAt;
    return Path()
      ..moveTo(r.left + radius, r.top)
      ..lineTo(r.right - radius, r.top)
      ..arcToPoint(
        Offset(r.right, r.top + radius),
        radius: Radius.circular(radius),
      )
      ..lineTo(r.right, y - notch)
      ..arcToPoint(
        Offset(r.right, y + notch),
        radius: Radius.circular(notch),
        clockwise: false,
      )
      ..lineTo(r.right, r.bottom - radius)
      ..arcToPoint(
        Offset(r.right - radius, r.bottom),
        radius: Radius.circular(radius),
      )
      ..lineTo(r.left + radius, r.bottom)
      ..arcToPoint(
        Offset(r.left, r.bottom - radius),
        radius: Radius.circular(radius),
      )
      ..lineTo(r.left, y + notch)
      ..arcToPoint(
        Offset(r.left, y - notch),
        radius: Radius.circular(notch),
        clockwise: false,
      )
      ..lineTo(r.left, r.top + radius)
      ..arcToPoint(
        Offset(r.left + radius, r.top),
        radius: Radius.circular(radius),
      )
      ..close();
  }

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) =>
      _path(rect.deflate(side.width));

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) => _path(rect);

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    if (side.style == BorderStyle.none) return;
    canvas.drawPath(_path(rect.deflate(side.width / 2)), side.toPaint());
  }

  @override
  ShapeBorder scale(double t) => TicketBorder(
    side: side.scale(t),
    radius: radius * t,
    notch: notch * t,
    notchAt: notchAt,
  );
}

/// A tappable panel row: glyph, title, detail, chevron. Used for a session in progress and for invitations.
class _PanelRow extends StatelessWidget {
  const _PanelRow({
    required this.glyph,
    required this.title,
    required this.detail,
    required this.onTap,
  });

  final IconData glyph;
  final String title;
  final String detail;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: onTap != null,
    label: '$title. $detail',
    excludeSemantics: true,
    child: BrandTap(
      radius: BorderRadius.circular(Radii.object),
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 72),
        padding: const EdgeInsets.symmetric(
          horizontal: Space.s4,
          vertical: Space.s3,
        ),
        decoration: BoxDecoration(
          color: BrandGold.card,
          borderRadius: BorderRadius.circular(Radii.object),
          border: Border.all(
            color: onTap == null ? BrandGold.cardEdge : BrandGold.ring,
          ),
        ),
        child: Row(
          children: [
            _Glyph(icon: glyph, size: 40),
            const SizedBox(width: Space.s4),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  BrandText(title, TypeScale.bodyL, BrandGold.textPrimary),
                  const SizedBox(height: 2),
                  BrandText(
                    detail,
                    TypeScale.caption,
                    onTap == null ? BrandGold.textSecondary : BrandGold.light,
                  ),
                ],
              ),
            ),
            if (onTap != null) ...[
              const SizedBox(width: Space.s2),
              const Icon(Icons.chevron_right, color: BrandGold.light),
            ],
          ],
        ),
      ),
    ),
  );
}

/// A gold glyph in a dark circle with a gold edge.
class _Glyph extends StatelessWidget {
  const _Glyph({required this.icon, required this.size});

  final IconData icon;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: BrandGold.black,
      border: Border.all(color: BrandGold.cardEdge),
    ),
    child: Icon(icon, size: size * 0.5, color: BrandGold.light),
  );
}

/// A person's initial in a gold-edged circle — the client has no photo for a match in this list.
class _Initial extends StatelessWidget {
  const _Initial({required this.name});

  final String name;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Container(
      width: 36,
      height: 36,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: BrandGold.card,
        border: Border.all(color: BrandGold.cardEdge),
      ),
      child: BrandText(
        name.isEmpty ? '' : name.characters.first.toUpperCase(),
        TypeScale.label,
        BrandGold.light,
      ),
    ),
  );
}

/// A small caps section label above a group.
class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: Space.s3),
    child: Semantics(
      header: true,
      child: BrandText(text, TypeScale.label, BrandGold.textSecondary),
    ),
  );
}

/// One glyph per game, so the five read differently at a glance. A lobby affordance only — never a renderer axis.
IconData gameGlyph(String wire) => switch (wire) {
  'chemistry_cards' => Icons.style_outlined,
  'would_you_rather' => Icons.call_split,
  'who_is_more_likely' => Icons.people_outline,
  'guess_me' => Icons.psychology_outlined,
  'red_green_flag' => Icons.flag_outlined,
  _ => Icons.sports_esports_outlined,
};

class _Retry extends StatelessWidget {
  const _Retry({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final brightness = MediaQuery.platformBrightnessOf(context);
    return Padding(
      padding: const EdgeInsets.only(top: Space.s6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TwinninText.body(l10n.playLoadFailed),
          const SizedBox(height: Space.s3),
          Semantics(
            button: true,
            child: GestureDetector(
              onTap: onRetry,
              behavior: HitTestBehavior.opaque,
              child: SizedBox(
                height: 48,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    l10n.playRetry,
                    style: TypeScale.label.copyWith(
                      color: Accents.text(brightness),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A lobby notice in the reader's language (M11-D). Every kind comes from the catalogue; none is a literal.
String playNoticeText(L10n l10n, PlayNotice n) => switch (n.kind) {
  PlayNoticeKind.waitingReady => l10n.playWaitingReady(n.name ?? ''),
  PlayNoticeKind.noMoreCards => l10n.playNoMoreCards,
  PlayNoticeKind.offline => l10n.playOffline,
  PlayNoticeKind.signInAgain => l10n.playSignInAgain,
  PlayNoticeKind.alreadyInProgress => l10n.playAlreadyInProgress,
  PlayNoticeKind.cannotStart => l10n.playCannotStart,
  PlayNoticeKind.sessionNotPermitted => l10n.playSessionNotPermitted,
  PlayNoticeKind.answerLocked => l10n.playAnswerLocked,
  PlayNoticeKind.notAvailable => l10n.playNotAvailable,
  PlayNoticeKind.didNotWork => l10n.playDidNotWork,
};
