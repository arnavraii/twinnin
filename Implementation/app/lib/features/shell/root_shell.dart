/// The four root tabs — D-UX-01. **Discover · Play · Connections · You.**
///
/// Dates live inside a Connection; there is no Dates tab. Chrome is `ground.2`
/// with a hairline top edge, **never `ground.0`** (D-M3-08, reaffirmed by
/// CR-029) — `Surface.chrome` holds that.
///
/// **Back behaviour.** A root tab is the top of its stack, so it carries no back
/// control: pressing system back from Discover should leave the app, not walk
/// sideways through tabs. Screens pushed *above* a tab — preferences, the
/// profile story — each carry a [BackChrome], and the system back gesture does
/// the same thing as the control.
///
/// Play is Game Now, which is M7 and therefore prohibited; it renders an honest
/// placeholder rather than a plausible stand-in.
library;

import 'dart:async';

import 'package:flutter/material.dart' show Icons;
import 'package:flutter/rendering.dart' show ScrollDirection;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../app/call_controller.dart';
import '../../app/connections_controller.dart';
import '../../app/notifications_controller.dart';
import '../../domain/notifications.dart';
import '../../app/push_controller.dart';
import '../../domain/chat.dart';
import '../../domain/date_safety.dart';
import '../../domain/safety_resources.dart';
import '../../domain/support.dart';
import '../../domain/restriction.dart';
import '../safety/region_unavailable_screen.dart';
import '../safety/restriction_screen.dart';
import '../safety/safety_centre_screen.dart';
import '../../domain/resource_store.dart';
import '../../domain/url_launcher_links.dart';
import '../../app/safety_resources_controller.dart';
import '../../app/support_controller.dart';
import '../safety/safety_resources_screen.dart';
import '../verification/video_verification_screen.dart';
import '../account/about_you.dart' show essentialLabel;
import '../../domain/profile_details.dart' show Essential, OwnDetails;
import '../account/help_screen.dart';
import '../account/account_screens.dart';
import '../account/you_routes.dart';
import '../../app/account_scope.dart';
import '../../domain/dates.dart';
import '../../app/discovery_controller.dart';
import '../../design/components/interstitial.dart';
import '../../design/components/pill.dart';
import '../../design/components/screen.dart';
import '../../design/components/text.dart';
import '../../design/surface.dart';
import '../../design/tokens/colours.dart';
import '../../design/components/brand_gold.dart';
import '../../design/tokens/typography.dart';
import '../../design/theme.dart';
import '../../design/tokens/motion.dart';
import '../../design/tokens/shape.dart';
import '../../design/tokens/space.dart';
import '../../domain/discovery.dart';
import '../../domain/profile.dart';
import '../../domain/eligibility.dart';
import '../../domain/result.dart';
import '../../l10n/app_localizations.dart';
import '../account/notification_settings_screen.dart';
import '../account/membership_screen.dart';
import '../account/verification_status_screen.dart';
import '../account/you_header.dart';
import '../call/call_screen.dart';
import '../call/in_call_game.dart';
import '../call/incoming_call_screen.dart';
import '../connections/connections_tab.dart';
import '../play/play_controller.dart';
import '../play/game_safety.dart';
import '../play/play_tab.dart';
import '../play/session_outcome_screen.dart';
import '../discovery/discover_screen.dart';
import '../discovery/match_screen.dart';
import '../discovery/preferences_screen.dart';

enum RootTab { discover, play, connections, you }

class RootShell extends StatefulWidget {
  const RootShell({
    required this.play,
    required this.status,
    required this.discovery,
    required this.onContinueSetup,
    this.connections,
    this.chat,
    this.dates,
    this.dateSafety,
    this.safetyResources,
    this.support,
    this.restriction,
    this.regionUnavailable,
    this.notifications,
    this.push,
    this.calls,
    super.key,
  });

  final EligibilityStatus status;
  final DiscoveryController discovery;
  final PlayController play;
  final VoidCallback onContinueSetup;

  /// M8-A. Null where there is no server to ask: a fixture build has no
  /// connections, and inventing some would make a surface that cannot be wrong
  /// — which is the opposite of what a checkpoint is for.
  final ConnectionsController? connections;

  /// M8-B. Null in a fixture build, for the same reason [connections] is: there
  /// is no server to ask, and a conversation invented locally would be a surface
  /// that cannot be wrong.
  final ChatClient? chat;

  /// M9-A. Null where there is no server.
  final DatesClient? dates;

  /// M9-C after-care; null where it is not offered.
  final DateSafetyClient? dateSafety;

  /// M9-D: safety resources; null where none is wired.
  final SafetyResourcesClient? safetyResources;

  /// M10-D: Help & support (AC-13). Null in a fixture build.
  final SupportClient? support;

  /// M11-A: the restriction notice (SF-09) and appeal. Null in a fixture build.
  final RestrictionClient? restriction;

  /// CR-055: fires when the server refuses the person's own request as `jurisdiction_unavailable`.
  /// Shows SY-12, never SF-09. Null in a fixture build.
  final Listenable? regionUnavailable;

  /// M8-C. Null in a fixture build.
  final NotificationsController? notifications;

  /// M8-C. Holds a tapped notification until this shell exists to
  /// honour it — a cold-start tap arrives before any navigator does.
  final PushController? push;

  /// M8-D. Null in a fixture build: there is no server to ask whether
  /// anybody is calling, and a ring invented locally would be a surface
  /// that cannot be wrong.
  final CallController? calls;

  @override
  State<RootShell> createState() => _RootShellState();
}

class _RootShellState extends State<RootShell> {
  RootTab _tab = RootTab.discover;

  /// M11-A. The server's answer; null when there is no restriction (or no client).
  Restriction? _restriction;
  bool _restrictionPresented = false;

  /// Whether the server has ANSWERED the restriction question this launch (M11-F: the notifications
  /// offer waits for it — see [_onDiscoveryChanged]).
  bool _restrictionKnown = false;

  /// SF-09, read from the server at start and after an appeal. Presented ONCE per launch:
  /// after that it is a row on the You tab — a notice, not a nag.
  Future<void> _loadRestriction() async {
    final client = widget.restriction;
    if (client == null) {
      _restrictionKnown = true;
      return;
    }
    final r = await client.status();
    if (!mounted) return;
    if (r case Ok<Restriction?>(:final value)) {
      setState(() {
        _restriction = value;
        _restrictionKnown = true;
      });
      _onDiscoveryChanged();
      if (value != null && !_restrictionPresented) {
        _restrictionPresented = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _openRestriction(context);
        });
      }
    }
  }

  void _openRestriction(BuildContext context) {
    final client = widget.restriction;
    final restriction = _restriction;
    if (client == null || restriction == null) return;
    final navigator = Navigator.of(context);
    navigator.push(
      PageRouteBuilder<void>(
        pageBuilder: (routeContext, _, _) => RestrictionScreen(
          restriction: restriction,
          onContinue: () => Navigator.of(routeContext).pop(),
          onAppeal: () => Navigator.of(routeContext).push(
            PageRouteBuilder<void>(
              pageBuilder: (appealContext, _, _) => RestrictionAppealScreen(
                client: client,
                onBack: () => Navigator.of(appealContext).maybePop(),
                onSent: () {
                  Navigator.of(appealContext).pop();
                  Navigator.of(routeContext).pop();
                  unawaited(_loadRestriction());
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// M11-A follow-up. A refused action shows SF-09 — but never over a protected surface (Help,
  /// the notice or appeal, safety resources), and never twice at once.
  Future<void> _onRestrictedRefusal() async {
    await _loadRestriction();
    if (!mounted || _restriction == null || ProtectedSurface.isActive) return;
    _openRestriction(context);
  }

  /// CR-055. SY-12 on a `jurisdiction_unavailable` refusal — once at a time, and never over a
  /// protected surface (Help, safety resources, the notice and appeal, or SY-12 itself).
  bool _regionOpen = false;

  void _onRegionUnavailable() {
    if (!mounted || _regionOpen || ProtectedSurface.isActive) return;
    _regionOpen = true;
    final support = widget.support;
    final resources = widget.safetyResources;
    Navigator.of(context)
        .push(
          PageRouteBuilder<void>(
            pageBuilder: (routeContext, _, _) => RegionUnavailableScreen(
              onContinue: () => Navigator.of(routeContext).maybePop(),
              onHelp: support == null
                  ? null
                  : () => _openHelp(routeContext, support, resources),
              onSafetyResources: resources == null
                  ? null
                  : () =>
                        _openSafetyResources(routeContext, resources, 'region'),
            ),
          ),
        )
        .whenComplete(() => _regionOpen = false);
  }

  @override
  void dispose() {
    widget.regionUnavailable?.removeListener(_onRegionUnavailable);
    widget.restriction?.refusals.removeListener(_onRestrictedRefusal);
    widget.discovery.removeListener(_onDiscoveryChanged);
    widget.calls?.removeListener(_syncInCallGames);
    _inCallGames?.dispose();
    super.dispose();
  }

  /// In-call games (2026-11-26): one controller per CONNECTED call, created when the call connects and disposed when
  /// it ends. Absent in a build with no server.
  InCallGameController? _inCallGames;

  /// A tapped Game Now push asks the Play tab to open the Game Now screen once.
  bool _openGameNow = false;

  void _syncInCallGames() {
    final calls = widget.calls;
    final id = calls?.callId;
    final connected =
        calls != null && calls.phase == CallPhase.connected && id != null;
    if (connected && _inCallGames?.callId == id) return;
    if (!connected && _inCallGames == null) return;
    final old = _inCallGames;
    _inCallGames = null;
    if (connected) {
      final client = context
          .getInheritedWidgetOfExactType<AccountScope>()
          ?.callGames;
      if (client != null) {
        _inCallGames = InCallGameController(
          client: client,
          games: widget.play.client,
          callId: id,
        )..start();
      }
    }
    // Disposed after the frame that stops showing it, never during a build that may still read it.
    if (old != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
    }
    if (mounted) setState(() {});
  }

  void _gameSafety(String id, String name, String session) {
    final connections = widget.connections;
    if (connections == null) return;
    openGameSafety(
      context,
      controller: connections,
      counterpartyId: id,
      counterpartyName: name,
      sessionId: session,
      onBlocked: widget.play.leave,
      onSafetyResources: widget.safetyResources == null
          ? null
          : () =>
                _openSafetyResources(context, widget.safetyResources!, 'game'),
    );
  }

  @override
  void initState() {
    super.initState();
    // M11-A. Read for EVERY account — a restriction is not an eligibility question.
    unawaited(_loadRestriction());
    widget.restriction?.refusals.addListener(_onRestrictedRefusal);
    widget.regionUnavailable?.addListener(_onRegionUnavailable);
    widget.discovery.addListener(_onDiscoveryChanged);
    widget.calls?.addListener(_syncInCallGames);
    // THE RING POLL STARTS WITH THE SHELL and only for an account that may
    // interact. An inert account cannot be called (rule 14), so polling for
    // one would be a request that can only ever answer `null`.
    if (widget.status.canInteract) {
      widget.calls?.watchForCalls();
      widget.discovery.load();
      widget.discovery.refreshMatches();
      widget.play.refresh();
    }
  }

  /// Closes the match moment, then lets the push controller decide whether the one-time
  /// notifications offer is due. Push switched off in settings is respected; an unknown preference
  /// is the server default (on).
  void _closeMatch() {
    widget.discovery.dismissMatch();
    if (!_restrictionKnown || _restriction != null) return;
    _offerChecked = true;
    widget.push?.noteMatch(pushPreferred: _pushPreferred());
  }

  bool _pushPreferred() {
    final prefs = widget.notifications?.preferences;
    return prefs is AsyncData<NotificationPreferences>
        ? prefs.value.pushEnabled
        : true;
  }

  /// A MATCH THE OTHER PERSON COMPLETED never shows this person a match moment (theirs was the
  /// second like), so the offer is ALSO checked once their match list first holds a mutual match —
  /// whichever side completed it, the first match is when notifications start to mean something.
  /// Checked once per shell; the controller itself offers once per install.
  bool _offerChecked = false;

  void _onDiscoveryChanged() {
    if (_offerChecked || widget.discovery.justMatched != null) return;
    // NOT WHILE RESTRICTED, and not before we know. "Hear when a match messages you" is untrue for a
    // person who cannot message, play or call, and the offer must never stack on SF-09 (found by
    // M11-F device QA: the offer covered the tabs straight after "Continue (read only)").
    if (!_restrictionKnown || _restriction != null) return;
    if (widget.discovery.matches.isEmpty) return;
    _offerChecked = true;
    widget.push?.noteMatch(pushPreferred: _pushPreferred());
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([
      widget.discovery,
      widget.play,
      ?widget.calls,
      ?widget.push,
    ]),
    builder: (context, _) {
      // A CALL OUTRANKS EVERYTHING, including the game stage. It is what a
      // phone does, and it has to: the ring expires in 45 seconds, so a
      // surface that waited its turn behind a game would be a call the
      // person never had the chance to answer.
      //
      // A game session is untouched by this. Nothing about the call changes
      // game state server-side, and the stage is still there afterwards —
      // which is deliberate rather than lucky. Whether an active game SHOULD
      // suppress a ring is a real product question and is not settled here;
      // it is recorded in the checkpoint rather than decided in a widget.
      // A TAPPED NOTIFICATION, honoured once the shell exists.
      //
      // It cannot be honoured where it arrives: a cold-start tap is delivered
      // before there is a navigator, an account or a tab. So the controller
      // HOLDS it and this is the first place that can act on it.
      //
      // IT OPENS THE TAB, NOT THE CONVERSATION. The notification's ids grant
      // nothing (rule 6) — the connection is found by reading the list from
      // the server, which is the same path a tap on the tab takes, so a push
      // for a conversation this account may no longer see lands on a list that
      // does not contain it rather than on a screen it should not have.
      final pending = widget.push?.pendingOpen;
      if (pending != null) {
        widget.push?.takePendingOpen();
        // A Game Now "player found" push opens the Play tab and the Game Now screen, which reads the card from the
        // server — the push itself names nobody and carries no pairing (FDD 5.14, rule 29).
        final gameNow = pending.notificationClass == 'game_now.found';
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          setState(() {
            _tab = gameNow ? RootTab.play : RootTab.connections;
            _openGameNow = gameNow;
          });
        });
      }

      final calls = widget.calls;
      if (calls != null && calls.phase != CallPhase.idle) {
        final ringing = calls.incoming;
        if (ringing != null) {
          return IncomingCallScreen(
            call: ringing,
            busy: calls.busy,
            onAnswer: calls.accept,
            onDecline: calls.decline,
          );
        }
        return CallScreen(
          controller: calls,
          games: _inCallGames,
          onGameSafety: _gameSafety,
        );
      }
      // The match moment takes the whole screen. It is a moment, not a route:
      // it is not pushed, so there is no stack entry to leave behind, and no
      // back control — the two pills are the routes out.
      final matched = widget.discovery.justMatched;
      if (matched != null) {
        final theirs = widget.discovery.photosOf(matched.id);
        final mine = AccountScope.maybeOf(
          context,
        )?.profile?.photos.where((p) => p.state == MediaState.approved);
        return MatchScreen(
          counterpartyName: matched.displayName,
          theirPhoto: theirs == null || theirs.isEmpty
              ? null
              : theirs.first.url,
          myPhoto: mine == null || mine.isEmpty ? null : mine.first.url,
          // "Choose your first game" goes to PLAY, where the new match's games are (owner, 2026-12-05: it used to
          // close the moment exactly like "Not now", leaving the person on Discover with the next profile).
          onPlayNow: () {
            _tab = RootTab.play;
            _closeMatch();
          },
          onKeepLooking: _closeMatch,
        );
      }
      // M11-F. THE NOTIFICATIONS OFFER, right after a match moment closes — the first point at
      // which a notification means something to the person, and never during onboarding (there
      // is no match there). Informational: a question with two stated answers, no system dialog
      // until "Turn on notifications" is chosen.
      final push = widget.push;
      if (push != null && push.offerDue) {
        final l10n = L10n.of(context);
        return BlockingInterstitial(
          severity: Severity.informational,
          glyph: Icons.notifications_none_outlined,
          headline: l10n.pushOfferHeadline,
          body: l10n.pushOfferBody,
          routes: [
            InterstitialRoute(
              label: l10n.pushOfferAllow,
              onSelected: push.acceptOffer,
            ),
            InterstitialRoute(
              label: l10n.pushOfferNotNow,
              onSelected: push.declineOffer,
            ),
          ],
        );
      }
      // A session with a prompt in hand takes the WHOLE screen: the stage is
      // full-bleed Class A Theatre and the tab bar is suppressed on it
      // (M1-UX-Architecture §3.2). Like the match moment, it is a state rather
      // than a route — there is no stack entry and no back control, because
      // leaving a game is the Leave affordance's job and not the platform's.
      if (widget.play.phase == PlayPhase.playing &&
          widget.play.prompt != null) {
        return _playSurface();
      }
      // M8-B. The session's last beat — the private Keep Talking decision and
      // its outcome — takes the whole screen for the same reason the stage
      // does: it is the end of a game, not a tab. A state rather than a route,
      // so there is no stack entry and no back control competing with the
      // decision.
      if (widget.play.phase == PlayPhase.finished) {
        return SessionOutcomeScreen(
          counterpartyName: widget.play.counterpartyName,
          // The SERVER's word, or null for "not decided yet" — which is the
          // caller's own state and theirs to know. Never inferred from two
          // local positives (rule 6, rule 75).
          outcome: widget.play.keepTalking,
          busy: widget.play.busy,
          onDecide: widget.play.decideKeepTalking,
          onOpenConnections: () {
            // The connection is found by READING the list, because
            // games-keep-talking returns one word and nothing else — no
            // connection id, no conversation id (rule 78). Preserving that
            // shape is worth one extra read.
            widget.play.leave();
            setState(() => _tab = RootTab.connections);
          },
          onBackToPlay: widget.play.leave,
        );
      }
      return _Tabs(
        tab: _tab,
        onTab: (t) => setState(() => _tab = t),
        status: widget.status,
        discovery: widget.discovery,
        play: widget.play,
        connections: widget.connections,
        chat: widget.chat,
        dates: widget.dates,
        dateSafety: widget.dateSafety,
        safetyResources: widget.safetyResources,
        support: widget.support,
        restricted: _restriction != null,
        onRestriction: _restriction == null
            ? null
            : () => _openRestriction(context),
        notifications: widget.notifications,
        calls: widget.calls,
        onContinueSetup: widget.onContinueSetup,
        openGameNow: _openGameNow,
        onGameNowOpened: () => _openGameNow = false,
      );
    },
  );

  /// The stage, full-bleed. PlayTab builds the renderer when a prompt is in
  /// hand; it is the same widget the lobby uses, so there is one place that
  /// decides which surface the play state deserves.
  ///
  /// DEFECT FOUND 2026-11-26: this full-screen surface — the one actually on screen during play — was built WITHOUT
  /// `onSafety`, so the stage's Safety control stayed inert in the running app although the lobby's PlayTab had it.
  /// It now gets the same handler, and `game_safety_wiring_test.dart` pins it.
  Widget _playSurface() => PlayTab(
    controller: widget.play,
    matches: widget.discovery.listMatches,
    onSafety: widget.connections == null ? null : _gameSafety,
  );
}

class _Tabs extends StatelessWidget {
  const _Tabs({
    required this.play,
    required this.tab,
    required this.onTab,
    required this.status,
    required this.discovery,
    required this.onContinueSetup,
    this.connections,
    this.chat,
    this.dates,
    this.dateSafety,
    this.safetyResources,
    this.support,
    this.restricted = false,
    this.onRestriction,
    this.notifications,
    this.calls,
    this.openGameNow = false,
    this.onGameNowOpened,
  });

  final RootTab tab;
  final ValueChanged<RootTab> onTab;
  final bool openGameNow;
  final VoidCallback? onGameNowOpened;
  final EligibilityStatus status;
  final DiscoveryController discovery;
  final PlayController play;
  final ConnectionsController? connections;
  final ChatClient? chat;

  /// M9-A. Null where there is no server.
  final DatesClient? dates;

  /// M9-C after-care; null where it is not offered.
  final DateSafetyClient? dateSafety;

  /// M9-D: safety resources; null where none is wired.
  final SafetyResourcesClient? safetyResources;

  /// M10-D: Help & support (AC-13). Null in a fixture build.
  final SupportClient? support;

  /// M11-A. Whether the server says this account is restricted, and SF-09.

  final bool restricted;

  final VoidCallback? onRestriction;
  final NotificationsController? notifications;
  final CallController? calls;
  final VoidCallback onContinueSetup;

  @override
  Widget build(BuildContext context) {
    final motion = MotionPolicy.of(context);

    // Discover and Connections are Gallery — the photography is the surface.
    // Play and You are Workshop.
    final surfaceClass = switch (tab) {
      RootTab.discover || RootTab.connections => SurfaceClass.gallery,
      RootTab.play || RootTab.you => SurfaceClass.workshop,
    };

    // Discover is the only tab whose media reaches the top edge.
    // DISCOVER LANDING (2026-12-06): the loading skeleton stands in the landing's own frame, so it is edge to edge too.
    final edgeToEdge =
        tab == RootTab.discover &&
        status.canInteract &&
        (discovery.current != null ||
            discovery.feed is AsyncLoading<List<Candidate>>);

    return TwinninScreen(
      surfaceClass: surfaceClass,
      lightPool: !edgeToEdge,
      mediaToTopEdge: edgeToEdge,
      padBottomAction: false,
      // CHEMISTRY FIELD (2026-12-06): each tab has its own atmosphere, from ONE shared background. A Discover story
      // and the Play lobby paint their own (one follows how far the story has been read, the other whether a game is
      // in hand), so the shell's stands aside for them.
      background: edgeToEdge || (tab == RootTab.play && status.canInteract)
          ? null
          : TwinninChemistryBackground(
              key: ValueKey('field-${tab.name}'),
              variant: switch (tab) {
                RootTab.discover => ChemistryVariant.discover,
                RootTab.play => ChemistryVariant.play,
                RootTab.connections => ChemistryVariant.connections,
                RootTab.you => ChemistryVariant.you,
              },
            ),
      bottomAction: _TabBar(current: tab, onSelected: onTab),
      child: AnimatedSwitcher(
        // A cross-fade, not a slide: the tabs are peers, and sliding between
        // peers invents a hierarchy the IA does not have.
        duration: motion.duration(MotionDuration.standard, isMovement: false),
        child: KeyedSubtree(
          key: ValueKey(tab),
          child: _TabBody(
            tab: tab,
            status: status,
            discovery: discovery,
            play: play,
            connections: connections,
            chat: chat,
            dates: dates,
            dateSafety: dateSafety,
            safetyResources: safetyResources,
            support: support,
            restricted: restricted,
            onRestriction: onRestriction,
            notifications: notifications,
            calls: calls,
            onContinueSetup: onContinueSetup,
            openGameNow: openGameNow,
            onGameNowOpened: onGameNowOpened,
          ),
        ),
      ),
    );
  }
}

class _TabBody extends StatelessWidget {
  const _TabBody({
    required this.play,
    required this.tab,
    required this.status,
    required this.discovery,
    required this.onContinueSetup,
    this.connections,
    this.chat,
    this.dates,
    this.dateSafety,
    this.safetyResources,
    this.support,
    this.restricted = false,
    this.onRestriction,
    this.notifications,
    this.calls,
    this.openGameNow = false,
    this.onGameNowOpened,
  });

  final bool openGameNow;
  final VoidCallback? onGameNowOpened;
  final RootTab tab;
  final EligibilityStatus status;
  final DiscoveryController discovery;
  final PlayController play;
  final ConnectionsController? connections;
  final ChatClient? chat;

  /// M9-A. Null where there is no server.
  final DatesClient? dates;

  /// M9-C after-care; null where it is not offered.
  final DateSafetyClient? dateSafety;

  /// M9-D: safety resources; null where none is wired.
  final SafetyResourcesClient? safetyResources;

  /// M10-D: Help & support (AC-13). Null in a fixture build.
  final SupportClient? support;

  /// M11-A. Whether the server says this account is restricted, and SF-09.

  final bool restricted;

  final VoidCallback? onRestriction;
  final NotificationsController? notifications;
  final CallController? calls;
  final VoidCallback onContinueSetup;

  @override
  Widget build(BuildContext context) {
    // The gate, read from the server's answer. An account that is not eligible
    // is inert and invisible (rule 63) — and this is only the client saying so.
    // The service boundary is what enforces it, which is why there is no code
    // path here that could be edited to let someone through.
    if (!status.canInteract && tab != RootTab.you) {
      return _GatedTab(onContinueSetup: onContinueSetup);
    }

    return switch (tab) {
      RootTab.discover => _FinishProfile(
        discovery: discovery,
        child: _DiscoverTab(discovery: discovery),
      ),
      // M7. The lobby; the stage replaces the whole shell once a round is in
      // hand, so it is not rendered inside a tab.
      RootTab.play => PlayTab(
        controller: play,
        matches: discovery.listMatches,
        openGameNow: openGameNow,
        onGameNowOpened: onGameNowOpened,
        // FDD 5.8: the stage's Safety control opens Report, Block and safety resources for the other player.
        onSafety: connections == null
            ? null
            : (id, name, session) => openGameSafety(
                context,
                controller: connections!,
                counterpartyId: id,
                counterpartyName: name,
                sessionId: session,
                onBlocked: play.leave,
                onSafetyResources: safetyResources == null
                    ? null
                    : () => _openSafetyResources(
                        context,
                        safetyResources!,
                        'game',
                      ),
              ),
      ),
      // M8-A. Connections and the two safety controls. The tab owns its own
      // navigation so that this switch stays a switch over four tabs.
      RootTab.connections => ConnectionsTab(
        matches: discovery.matches,
        connections: connections,
        chat: chat,
        dates: dates,
        dateSafety: dateSafety,
        safetyResources: safetyResources,
        calls: calls,
        onPlay: (_) {},
      ),
      RootTab.you => _youTab(context),
    };
  }

  /// The You tab (AC-01). Rows that need a server are absent in a fixture build; rows that act on
  /// another person or on the profile are absent until the account is eligible (rule 63), because
  /// before then there is no profile to edit and nobody to block.
  Widget _youTab(BuildContext context) {
    final scope = AccountScope.maybeOf(context);
    final account = scope?.client;
    final profile = scope?.profile;
    final eligible = status.canInteract;
    return VerificationStatusScreen(
      status: status,
      // PROFILE DASHBOARD (2026-12-10): the person at the top — the pencil on the photo opens EDIT STORY. Absent with no
      // server.
      header: account == null || profile == null
          ? null
          : YouProfileHeader(
              loadSettings: account.settings,
              loadPhotos: profile.ownPhotos,
              // CHEMISTRY THEATRE (page 21): the real story completion (the server's counts, CR-075).
              requirements: profile.requirements,
              onEdit: !eligible
                  ? null
                  : () => openStory(context, account, profile),
            ),
      // Three separate destinations (2026-12-10): the pencil and the Edit Story card open the SAME editor; the filter
      // icon and the card open Dating Preferences; the gear opens Account Settings, where Personal details is the
      // Profile Details panel. Dating preferences and comfort are no longer repeated inside the story.
      onEditStory: account == null || profile == null || !eligible
          ? null
          : () => openStory(context, account, profile),
      onDatingPreferences: account == null || profile == null || !eligible
          ? null
          : () => openDatingPreferences(
              context,
              account,
              profile,
              onAgeDistance: (c) => openPreferences(c, discovery),
            ),
      onPersonalDetails: account == null || profile == null || !eligible
          ? null
          : () => openProfileDetails(context, account, profile),
      // CR-085: video selfie verification (built disabled; the screen says when it is not available).
      onPhotoVerification: scope?.verification == null || !eligible
          ? null
          : () => Navigator.of(context).push(
              PageRouteBuilder<void>(
                pageBuilder: (routeContext, _, _) => VideoVerificationScreen(
                  client: scope!.verification!,
                  onBack: () => Navigator.of(routeContext).maybePop(),
                ),
              ),
            ),
      onMembership: scope?.entitlements == null
          ? null
          : () => Navigator.of(context).push(
              PageRouteBuilder<void>(
                pageBuilder: (routeContext, _, _) => MembershipScreen(
                  load: scope!.entitlements!.mine,
                  onBack: () => Navigator.of(routeContext).maybePop(),
                ),
              ),
            ),
      onLanguage: account == null || scope == null
          ? null
          : () => openLanguage(context, account, scope.locale),
      languageLabel: scope == null
          ? null
          : languageEndonym(scope.locale.effectiveTag),
      onRegion: account == null
          ? null
          : () => openRegion(context, account, support: support),
      onBlocked: account == null || !eligible
          ? null
          : () => openBlocked(context, account),
      onSafetyResources: safetyResources == null
          ? null
          : () => _openSafetyResources(context, safetyResources!, 'you'),
      onPrivacy: support == null ? null : () => openPrivacy(context, support!),
      onSignOut: scope == null || account == null
          ? null
          : () => confirmSignOut(context, scope.signOut),
      // M8-C. Absent in a fixture build rather than dead: a quiet window
      // set against no server would be a preference that does nothing.
      onNotifications: notifications == null
          ? null
          : () => _openNotifications(context, notifications!),
      // M10-D. AC-13, reachable by everyone: nothing on this path checks eligibility.
      onHelp: support == null
          ? null
          : () => _openHelp(context, support!, safetyResources),
      // M11-A. SF-09 again, from the You tab, while the server says it applies.
      onRestriction: restricted ? onRestriction : null,
      // UI redesign §3.5: every safety path in one place. Its rows are the same callbacks as above.
      onSafetyCentre: () => Navigator.of(context).push(
        PageRouteBuilder<void>(
          pageBuilder: (routeContext, _, _) => SafetyCentreScreen(
            onBack: () => Navigator.of(routeContext).maybePop(),
            onSafetyResources: safetyResources == null
                ? null
                : () => _openSafetyResources(
                    routeContext,
                    safetyResources!,
                    'you',
                  ),
            onBlocked: account == null || !eligible
                ? null
                : () => openBlocked(routeContext, account),
            onRestriction: restricted ? onRestriction : null,
            onPrivacy: support == null
                ? null
                : () => openPrivacy(routeContext, support!),
            onHelp: support == null
                ? null
                : () => _openHelp(routeContext, support!, safetyResources),
          ),
        ),
      ),
    );
  }
}

void _openNotifications(BuildContext context, NotificationsController c) {
  c.load();
  Navigator.of(context).push(
    PageRouteBuilder<void>(
      pageBuilder: (routeContext, _, _) => NotificationSettingsScreen(
        controller: c,
        onBack: () => Navigator.of(routeContext).maybePop(),
      ),
    ),
  );
}

/// M10-D. Help & support (AC-13), with SF-07 one row away — support is not an emergency
/// service, and the screen says so first.
void _openHelp(
  BuildContext context,
  SupportClient client,
  SafetyResourcesClient? resources,
) {
  final c = SupportController(client: client);
  unawaited(c.load());
  Navigator.of(context).push(
    PageRouteBuilder<void>(
      pageBuilder: (routeContext, _, _) => HelpScreen(
        controller: c,
        onBack: () => Navigator.of(routeContext).maybePop(),
        onSafetyResources: resources == null
            ? null
            : () => _openSafetyResources(routeContext, resources, 'help'),
      ),
    ),
  );
}

/// SF-07 safety resources, as a protected surface. Shared by Help and SY-12 (CR-055).
void _openSafetyResources(
  BuildContext context,
  SafetyResourcesClient resources,
  String entry,
) {
  final rc = SafetyResourcesController(
    client: resources,
    store: const PrefsResourceStore(),
    launcher: const UrlLauncherResources(),
  );
  void load() => unawaited(rc.load(entry: entry));
  load();
  Navigator.of(context).push(
    PageRouteBuilder<void>(
      pageBuilder: (resourcesContext, _, _) => ProtectedSurface(
        child: SafetyResourcesScreen(
          controller: rc,
          onBack: () => Navigator.of(resourcesContext).maybePop(),
          onRetry: load,
        ),
      ),
    ),
  );
}

/// MINIMAL NAVIGATION WHILE READING A PROFILE (owner, 2026-12-04): scrolling DOWN a Discover story folds the tab
/// labels away (icons stay, every tab still one tap and still named for assistive technology); scrolling up, or
/// leaving Discover, brings them back. Presentation only — it changes no state and no navigation.
final _discoverNavCompact = ValueNotifier<bool>(false);

/// CR-075: a profile that finished onboarding but is below the minimums (one that predates the rule, or one that
/// dropped below it) is OUT of Discover — the server decides that. This says so above the feed and opens Edit Your
/// Story, which shows "Photos: X/6" and "Questions: X/3". Never shown without the server's answer.
class _FinishProfile extends StatelessWidget {
  const _FinishProfile({required this.discovery, required this.child});

  final DiscoveryController discovery;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scope = AccountScope.maybeOf(context);
    final profile = scope?.profile;
    final account = scope?.client;
    if (profile == null || account == null) return child;
    return ListenableBuilder(
      listenable: profile,
      builder: (context, _) {
        final r = profile.requirements;
        // CR-079: Discover needs "Looking for" too (where the policy requires it).
        if (r == null || r.discoverReady || !r.onboardingCompleted) {
          return child;
        }
        final l10n = L10n.of(context);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  Layout.gutter,
                  Space.s3,
                  Layout.gutter,
                  Space.s2,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    BrandText(
                      l10n.finishProfileTitle,
                      TypeScale.title,
                      BrandGold.textPrimary,
                      header: true,
                    ),
                    const SizedBox(height: Space.s1),
                    BrandText(
                      r.onlyIntentMissing
                          ? l10n.requirementsIntent
                          : r.onboardingMet
                          ? l10n.requirementsWaiting(r.minPhotos)
                          : l10n.requirementsHidden(r.minPhotos, r.minAnswers),
                      TypeScale.body,
                      BrandGold.textSecondary,
                    ),
                    const SizedBox(height: Space.s1),
                    BrandText(
                      '${l10n.requirementsPhotos(r.photosCounted, r.minPhotos)}  ·  '
                      '${l10n.requirementsQuestions(r.answers, r.minAnswers)}',
                      TypeScale.caption,
                      BrandGold.textSecondary,
                    ),
                    if (!r.onboardingMet) ...[
                      const SizedBox(height: Space.s3),
                      BrandButton(
                        // Outlined: Discover keeps its one accent-filled element (rule 22).
                        kind: BrandButtonKind.outline,
                        label: l10n.finishProfileAction,
                        // Edit Story is the same editor from every entry point (2026-12-10).
                        onPressed: () => openStory(context, account, profile),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            Expanded(
              child: MediaQuery.removePadding(
                context: context,
                removeTop: true,
                child: child,
              ),
            ),
          ],
        );
      },
    );
  }
}

class _DiscoverTab extends StatelessWidget {
  const _DiscoverTab({required this.discovery});

  final DiscoveryController discovery;

  @override
  Widget build(BuildContext context) {
    final feed = discovery.feed;

    // The three async states, each with a real surface. `empty` is not one of
    // them: it is a property of a loaded feed, which is why exhaustion is
    // checked on the data branch rather than conflated with loading.
    return switch (feed) {
      AsyncLoading<List<Candidate>>() => DiscoverLoading(
        onFilters: () => openPreferences(context, discovery),
      ),
      AsyncError<List<Candidate>>(:final failure) => DiscoverError(
        failure: failure,
        onRetry: discovery.load,
      ),
      AsyncData<List<Candidate>>() =>
        discovery.current == null
            ? DiscoverEmpty(
                onAdjustPreferences: () => openPreferences(context, discovery),
                onRetry: discovery.load,
              )
            : NotificationListener<UserScrollNotification>(
                onNotification: (n) {
                  if (n.metrics.axis == Axis.vertical) {
                    if (n.direction == ScrollDirection.reverse) {
                      _discoverNavCompact.value = true;
                    } else if (n.direction == ScrollDirection.forward) {
                      _discoverNavCompact.value = false;
                    }
                  }
                  return false;
                },
                // The gate follows the server's readiness as it changes (a profile finished elsewhere opens it).
                child: ListenableBuilder(
                  listenable:
                      AccountScope.maybeOf(context)?.profile ?? discovery,
                  builder: (context, _) => DiscoverScreen(
                    candidate: discovery.current!,
                    photos: _urls(discovery.photosOf(discovery.current!.id)),
                    // Prefetched by the controller: the next person's hero, warmed in memory only.
                    upNextPhoto: () {
                      final next = discovery.upNext;
                      final shots = next == null
                          ? null
                          : discovery.photosOf(next.id);
                      return shots == null || shots.isEmpty
                          ? null
                          : shots.first.url;
                    }(),
                    busy: discovery.busy,
                    onDecide: discovery.decide,
                    onFilters: () => openPreferences(context, discovery),
                    requestGate: _requestGate(context, discovery),
                  ),
                ),
              ),
    };
  }
}

/// 0137: the request gate, from the SERVER's own answers only — the readiness essentials, or a refusal it just sent.
/// Null (requests open) when the server says they may be sent, or when nothing was read (the server still refuses on
/// its own, and the refusal then turns the gate on).
RequestGate? _requestGate(BuildContext context, DiscoveryController discovery) {
  final scope = AccountScope.maybeOf(context);
  final profile = scope?.profile;
  final account = scope?.client;
  final essentials = profile?.readiness?.essentials;
  final blocked =
      discovery.essentialsRefused ||
      (essentials != null && !essentials.maySendRequests);
  if (!blocked || profile == null || account == null) return null;
  final l10n = L10n.of(context);
  final missing = essentials?.missing ?? const <Essential>[];
  return RequestGate(
    missing: missing.isEmpty
        ? null
        : [for (final e in missing) essentialLabel(l10n, e)].join(', '),
    // Every essential a person can add is on PROFILE DETAILS (owner, 2026-12-10), so that is where this goes.
    onComplete: () async {
      await openProfileDetails(context, account, profile);
      await profile.refresh();
      discovery.clearEssentialsRefusal();
    },
  );
}

List<String>? _urls(List<ProfilePhoto>? photos) =>
    photos == null ? null : [for (final p in photos) p.url];

/// Pushes the preferences surface above the current tab.
///
/// Pushed rather than swapped, so the system back gesture and the [BackChrome]
/// control are the same action — which is what stops the two from drifting
/// apart on Android, where back is a first-class navigation affordance.
///
/// Profile Experience redesign (2026-12-10): the screen opens on the person's STORED preferences (`profile-details`),
/// never on a client default — before, it opened at 18–99 / 25 km whatever was stored, and Save wrote those back.
/// Where they cannot be read, the controller's last saved values are used, as before.
Future<void> openPreferences(
  BuildContext context,
  DiscoveryController discovery,
) async {
  final navigator = Navigator.of(context);
  final account = AccountScope.maybeOf(context)?.client;
  var initial = discovery.preferences;
  if (account != null) {
    final r = await account.profileDetails();
    if (r case Ok<OwnDetails>(value: OwnDetails(:final preferences?))) {
      initial = preferences;
    }
  }
  // States audit (2026-11-26): a refused save left the screen exactly as it was, saying nothing. It now says so.
  final failed = ValueNotifier<bool>(false);
  await navigator
      .push(
        PageRouteBuilder<void>(
          pageBuilder: (routeContext, _, _) => ValueListenableBuilder<bool>(
            valueListenable: failed,
            builder: (context, didFail, _) => PreferencesScreen(
              initial: initial,
              busy: discovery.busy,
              failure: didFail ? L10n.of(context).profileFlowFailed : null,
              onBack: () => Navigator.of(routeContext).maybePop(),
              onSave: (prefs) async {
                failed.value = false;
                final ok = await discovery.savePreferences(prefs);
                if (ok && routeContext.mounted) {
                  Navigator.of(routeContext).maybePop();
                } else {
                  failed.value = true;
                }
              },
            ),
          ),
        ),
      )
      .whenComplete(failed.dispose);
}

/// What an age-ineligible account sees in place of a root tab.
class _GatedTab extends StatelessWidget {
  const _GatedTab({required this.onContinueSetup});

  final VoidCallback onContinueSetup;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);

    return PillAccentScope(
      screenName: 'Gated tab',
      child: ContentColumn(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TwinninText.displayL(l10n.gateHeadline, align: TextAlign.center),
            const SizedBox(height: Space.s4),
            TwinninText.bodyL(
              l10n.gateBody,
              ink: InkLevel.mid,
              align: TextAlign.center,
            ),
            const SizedBox(height: Space.s10),
            Pill(
              label: l10n.gateContinueSetup,
              onPressed: onContinueSetup,
              emphasis: PillEmphasis.filled,
              expand: true,
            ),
          ],
        ),
      ),
    );
  }
}

class _TabBar extends StatelessWidget {
  const _TabBar({required this.current, required this.onSelected});

  final RootTab current;
  final ValueChanged<RootTab> onSelected;

  @override
  Widget build(BuildContext context) {
    final surface = SurfaceScope.of(context);

    return Container(
      decoration: BoxDecoration(
        // ground.2 with a hairline top edge. A real edge, so the hairline is
        // the permitted kind.
        color: surface.chrome,
        // CR-065 app-wide: a thin gold edge on dark, as on the brand's other metal edges.
        border: Border(
          top: BorderSide(
            color: surface.isDark ? BrandGold.cardEdge : surface.hairline,
          ),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            for (final tab in RootTab.values)
              Expanded(
                child: ValueListenableBuilder<bool>(
                  valueListenable: _discoverNavCompact,
                  builder: (context, compact, _) => _TabItem(
                    tab: tab,
                    selected: tab == current,
                    compact: compact && current == RootTab.discover,
                    onTap: () {
                      _discoverNavCompact.value = false;
                      onSelected(tab);
                    },
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _TabItem extends StatelessWidget {
  const _TabItem({
    required this.tab,
    required this.selected,
    required this.onTap,
    this.compact = false,
  });

  final RootTab tab;
  final bool selected;

  /// Labels folded away while a Discover story scrolls down; the icon and the semantic label stay.
  final bool compact;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final surface = SurfaceScope.of(context);

    final (glyph, label) = switch (tab) {
      RootTab.discover => (
        selected ? Icons.explore : Icons.explore_outlined,
        l10n.tabDiscover,
      ),
      RootTab.play => (
        selected ? Icons.sports_esports : Icons.sports_esports_outlined,
        l10n.tabPlay,
      ),
      RootTab.connections => (
        selected ? Icons.forum : Icons.forum_outlined,
        l10n.tabConnections,
      ),
      RootTab.you => (
        selected ? Icons.person : Icons.person_outline,
        l10n.tabYou,
      ),
    };
    // CR-065 app-wide: the active tab is GOLD and its glyph FILLED — two signals, never colour alone.
    final active = surface.isDark ? BrandGold.light : surface.inkHi;

    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: Space.s2),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                glyph,
                size: IconSpec.standard,
                // ink.mid default, ink.hi active. Selection is also carried by
                // the label's ink, so it is not colour alone.
                color: selected ? active : surface.inkMid,
              ),
              if (!compact) const SizedBox(height: Space.s1),
              // fr-CA may step the label down one size; it may never truncate,
              // so it wraps and the bar grows.
              if (compact)
                const SizedBox.shrink()
              else if (selected && surface.isDark)
                Text(
                  label,
                  textAlign: TextAlign.center,
                  style: TypeScale.caption.copyWith(color: active),
                )
              else
                TwinninText.caption(
                  label,
                  ink: selected ? InkLevel.hi : InkLevel.mid,
                  align: TextAlign.center,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
