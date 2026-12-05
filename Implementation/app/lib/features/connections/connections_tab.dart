/// The Connections tab (M8-A) — the list, and the surfaces it opens.
///
/// **Two kinds of row, and the difference is a capability** (CN-03). A
/// connection opens; a match that is not yet a connection offers Play. The
/// visual difference states the difference rather than hiding it behind a
/// disabled tap.
///
/// The navigation lives here rather than in the root shell so that the shell
/// stays a switch over four tabs. Everything pushed from here carries a
/// [BackChrome], so the system back gesture and the control are the same action.
library;

import 'secret_spark_viewer.dart';
import '../account/secret_spark_controller.dart';
import '../../domain/secret_spark.dart';
import '../../app/account_scope.dart';
import 'package:flutter/material.dart' show Icons;
import 'dart:async';

import 'package:flutter/widgets.dart';

import '../../app/chat_controller.dart';
import '../../app/call_controller.dart';
import '../../app/connections_controller.dart';
import '../../design/components/interstitial.dart';
import '../../domain/url_launcher_links.dart';
import '../../domain/calls.dart';
import '../../domain/chat.dart';
import '../../app/date_safety_controller.dart';
import '../../app/safety_resources_controller.dart';
import '../../domain/resource_store.dart';
import '../safety/restriction_screen.dart' show ProtectedSurface;
import '../safety/safety_resources_screen.dart';
import '../../app/dates_controller.dart';
import '../../domain/connections.dart';
import '../../domain/date_safety.dart';
import '../../domain/safety_resources.dart';
import '../../domain/dates.dart';
import '../dates/date_plan_flow.dart';
import '../../domain/discovery.dart';
import '../../domain/result.dart';
import '../../l10n/app_localizations.dart';
import '../../observability/analytics.dart';
import '../chat/conversation_screen.dart';
import 'connection_screen.dart';
import 'connections_screen.dart';
import 'report_screen.dart';

class ConnectionsTab extends StatefulWidget {
  const ConnectionsTab({
    required this.matches,
    required this.connections,
    required this.onPlay,
    this.chat,
    this.dates,
    this.dateSafety,
    this.safetyResources,
    this.calls,
    super.key,
  });

  final List<MatchSummary> matches;

  /// Null where there is no server to ask — a fixture build has no connections
  /// to list, and inventing some would make a surface that cannot be wrong.
  final ConnectionsController? connections;

  /// M8-B. Null in a fixture build: there is no server to ask, and a
  /// conversation invented locally would be a surface that cannot be wrong.
  final ChatClient? chat;

  /// M9-A. Null in a build with no server: a date plan is a thing the other
  /// person can see, so there is nothing to show without one.
  final DatesClient? dates;

  /// M9-C after-care; null where it is not offered.
  final DateSafetyClient? dateSafety;

  /// M9-D: safety resources; null where none is wired.
  final SafetyResourcesClient? safetyResources;

  /// M8-D. Null in a fixture build, for the same reason [chat] is.
  final CallController? calls;

  final void Function(MatchSummary match) onPlay;

  @override
  State<ConnectionsTab> createState() => _ConnectionsTabState();
}

class _ConnectionsTabState extends State<ConnectionsTab> {
  @override
  void initState() {
    super.initState();
    widget.connections?.load();
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.connections;
    if (controller == null) {
      return ConnectionsScreen(
        matches: widget.matches,
        connections: const [],
        onPlay: widget.onPlay,
        onOpen: (_) {},
      );
    }

    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        // A failed list is NOT an empty list. Showing "nothing here yet" after
        // a network failure tells someone their connections are gone.
        final data = controller.connections;
        return ConnectionsScreen(
          matches: widget.matches,
          connections: switch (data) {
            AsyncData<List<ConnectionSummary>>(:final value) => value,
            _ => const [],
          },
          loadFailed: data is AsyncError<List<ConnectionSummary>>,
          onRetry: controller.load,
          onPlay: widget.onPlay,
          onOpen: (c) => _open(context, controller, c),
        );
      },
    );
  }

  void _open(
    BuildContext context,
    ConnectionsController controller,
    ConnectionSummary connection,
  ) {
    // SECRET SPARK (0127): what I may do here, and what was shared with me, are the SERVER's answers — loaded fresh.
    final secret = AccountScope.maybeOf(context)?.profile?.secret;
    secret?.load();
    secret?.loadSharedWithMe();
    Navigator.of(context).push(
      PageRouteBuilder<void>(
        pageBuilder: (routeContext, _, _) => ListenableBuilder(
          listenable: Listenable.merge([controller, ?secret]),
          builder: (innerContext, _) => ConnectionScreen(
            connection: connection,
            busy: controller.busy,
            secretSharedWithMe:
                secret?.sharedWithMe.contains(connection.id) ?? false,
            onViewSecretSpark: secret == null
                ? null
                : () => _viewSecret(routeContext, secret, connection),
            mySecretApproved:
                secret?.status?.state == SecretSparkState.approved,
            mySecretSharedHere:
                secret?.status?.shares.any(
                  (s) => s.connectionId == connection.id,
                ) ??
                false,
            onShareSecretSpark: secret == null || secret.busy
                ? null
                : () => secret.share(connection.id),
            onWithdrawSecretSpark: secret == null || secret.busy
                ? null
                : () => secret.withdraw(connection.id),
            onBack: () => Navigator.of(routeContext).maybePop(),
            onBlock: () => _confirmBlock(routeContext, controller, connection),
            onUnmatch: () =>
                _confirmUnmatch(routeContext, controller, connection),
            onReport: () => _report(routeContext, controller, connection),
            onSafetyResources: widget.safetyResources == null
                ? null
                : () => _openSafetyResources(routeContext),
            // Null where chat cannot be reached — no server, or the server
            // served no conversation id. The row is then ABSENT rather than a
            // control that does nothing.
            onOpenMessages: _canChat(connection)
                ? () => _openConversation(routeContext, connection)
                : null,
            // M8-D. Reachable on the same terms as chat: a live conversation on
            // this connection. Tapping asks the SERVER whether a call may be
            // placed; the row never decides.
            onVoiceCall: _canCall(connection)
                ? () => _place(routeContext, connection, CallMedium.voice)
                : null,
            onVideoCall: _canCall(connection)
                ? () => _place(routeContext, connection, CallMedium.video)
                : null,
            // M9-A. Reachable on the same terms as chat and calls: a live
            // persistent conversation on an active connection (rule 16).
            onPlanDate: _canPlan(connection)
                ? () => _openDatePlan(routeContext, connection)
                : null,
          ),
        ),
      ),
    );
  }

  /// Opens a Secret Spark shared with me: a 60-second link fetched NOW (never cached), shown full-screen.
  Future<void> _viewSecret(
    BuildContext context,
    SecretSparkController secret,
    ConnectionSummary connection,
  ) async {
    final url = await secret.view(connection.id);
    if (!context.mounted) return;
    unawaited(
      Navigator.of(context).push(
        PageRouteBuilder<void>(
          pageBuilder: (viewContext, _, _) => SecretSparkViewer(
            url: url,
            name: connection.displayName,
            onBack: () => Navigator.of(viewContext).maybePop(),
          ),
        ),
      ),
    );
  }

  bool _canChat(ConnectionSummary c) =>
      widget.chat != null && (c.conversationId ?? '').isNotEmpty;

  bool _canPlan(ConnectionSummary c) =>
      widget.dates != null && (c.conversationId ?? '').isNotEmpty;

  bool _canCall(ConnectionSummary c) =>
      callActionOffered(callsWired: widget.calls != null, connection: c);

  /// Places a call and leaves this surface.
  ///
  /// The call surface is owned by the shell, as a STATE rather than a route —
  /// the same treatment the game stage and the match moment get. So this pops
  /// back to the tab and the shell takes over: a call pushed as a route would
  /// leave a stack entry behind a full-screen surface that has no back control.
  void _place(
    BuildContext routeContext,
    ConnectionSummary connection,
    CallMedium medium,
  ) {
    final calls = widget.calls;
    if (calls == null) return;
    Navigator.of(routeContext).maybePop();
    calls.place(
      connectionId: connection.id,
      medium: medium,
      displayName: connection.displayName,
    );
  }

  /// Opens the persistent conversation.
  ///
  /// A controller per conversation, disposed with the route: it holds an outbox
  /// and a poll timer, and both belong to one open thread rather than to the
  /// tab.
  /// Opens the date-plan surface for this connection.
  ///
  /// It READS first and creates only when the person asks: entering should not
  /// produce a date plan as a side effect of looking, because the other person
  /// can see it.
  void _openDatePlan(BuildContext context, ConnectionSummary connection) {
    final controller = DatesController(client: widget.dates!);
    unawaited(controller.load(connection.conversationId!));
    Navigator.of(context).push(
      PageRouteBuilder<void>(
        pageBuilder: (routeContext, _, _) => DatePlanFlow(
          controller: controller,
          onBack: () => Navigator.of(routeContext).maybePop(),
          // THE REAL LAUNCHER. Omitted, every external link silently became the
          // fallback — found on the device in M9-B, after every test passed
          // because each one injected a launcher of its own.
          launcher: const UrlLauncherLinks(),
          // M9-C: the after-care surfaces of a confirmed date.
          safety: widget.dateSafety == null
              ? null
              : DateSafetyController(client: widget.dateSafety!),
          onSafetyResources: widget.safetyResources == null
              ? null
              : (planId) => _openSafetyResources(routeContext, planId: planId),
        ),
      ),
    );
  }

  /// M9-D. Safety resources (M0 C10), for where the person lives and — from a confirmed date
  /// — where the date is. Real launcher and the device copy for offline (M1 SF-06/07).
  void _openSafetyResources(BuildContext context, {String? planId}) {
    final controller = SafetyResourcesController(
      client: widget.safetyResources!,
      store: const PrefsResourceStore(),
      launcher: const UrlLauncherResources(),
    );
    void load() => unawaited(
      controller.load(
        planId: planId,
        entry: planId == null ? 'connection' : 'date',
      ),
    );
    load();
    Navigator.of(context).push(
      PageRouteBuilder<void>(
        pageBuilder: (routeContext, _, _) => ProtectedSurface(
          child: SafetyResourcesScreen(
            controller: controller,
            onBack: () => Navigator.of(routeContext).maybePop(),
            onRetry: load,
          ),
        ),
      ),
    );
  }

  void _openConversation(BuildContext context, ConnectionSummary connection) {
    final controller = ChatController(
      client: widget.chat!,
      analytics: const ConsoleAnalytics(),
      conversationId: connection.conversationId!,
    );
    Navigator.of(context)
        .push(
          PageRouteBuilder<void>(
            pageBuilder: (routeContext, _, _) => ConversationScreen(
              controller: controller,
              onBack: () => Navigator.of(routeContext).maybePop(),
              // Play again leaves chat for the Play tab's own flow rather than
              // starting a game from inside a conversation: chat is not a game
              // surface and does not acquire game controls (rule 32).
              onPlayAgain: null,
            ),
          ),
        )
        // The timer and the outbox go with the route. A poll left running
        // behind a closed thread is a request nobody is waiting for.
        .whenComplete(controller.dispose);
  }

  /// Asks once, through the approved blocking-interstitial family at severity 2
  /// (D-UX-09, rule 18).
  ///
  /// Severity 2 rather than 3: it ends a relationship and deserves an explicit
  /// acknowledgement, but severity 3 is for states the product imposes on
  /// someone, and treating a person's own safety decision that way would read
  /// as a warning against making it.
  /// CN-13. States what is lost, for both people, and that it cannot be undone (M1 T7). It is a
  /// severity-2 decision, never a warning: leaving is an ordinary thing to do.
  void _confirmUnmatch(
    BuildContext context,
    ConnectionsController controller,
    ConnectionSummary connection,
  ) {
    final l10n = L10n.of(context);
    final navigator = Navigator.of(context);
    navigator.push(
      PageRouteBuilder<void>(
        opaque: false,
        pageBuilder: (routeContext, _, _) => BlockingInterstitial(
          severity: Severity.actionRequired,
          glyph: Icons.link_off,
          headline: l10n.unmatchConfirmHeadline(connection.displayName),
          body: l10n.unmatchConfirmBody(connection.displayName),
          routes: [
            InterstitialRoute(
              label: l10n.unmatchConfirmAction,
              onSelected: () async {
                Navigator.of(routeContext).pop();
                final result = await controller.unmatch(
                  userId: connection.counterpartyId,
                );
                // Back to the list, which was re-read from the server.
                if (result is Ok<void>) navigator.pop();
              },
            ),
            InterstitialRoute(
              label: l10n.blockConfirmCancel,
              onSelected: () => Navigator.of(routeContext).pop(),
            ),
          ],
        ),
      ),
    );
  }

  void _confirmBlock(
    BuildContext context,
    ConnectionsController controller,
    ConnectionSummary connection,
  ) {
    final l10n = L10n.of(context);
    final navigator = Navigator.of(context);

    navigator.push(
      PageRouteBuilder<void>(
        opaque: false,
        pageBuilder: (routeContext, _, _) => BlockingInterstitial(
          severity: Severity.actionRequired,
          glyph: Icons.block,
          headline: l10n.blockConfirmHeadline(connection.displayName),
          body: l10n.blockConfirmBody,
          routes: [
            InterstitialRoute(
              label: l10n.blockConfirmAction,
              onSelected: () async {
                Navigator.of(routeContext).pop();
                final result = await controller.block(
                  userId: connection.counterpartyId,
                );
                // Back to the list either way: the connection is gone from it
                // if the block succeeded, and the list is the truthful place to
                // find out, because it was re-read from the server.
                if (result is Ok<BlockOutcome>) navigator.pop();
              },
            ),
            InterstitialRoute(
              label: l10n.blockConfirmCancel,
              onSelected: () => Navigator.of(routeContext).pop(),
            ),
          ],
        ),
      ),
    );
  }

  void _report(
    BuildContext context,
    ConnectionsController controller,
    ConnectionSummary connection,
  ) {
    final navigator = Navigator.of(context);
    final l10n = L10n.of(context);

    navigator.push(
      PageRouteBuilder<void>(
        pageBuilder: (routeContext, _, _) => ListenableBuilder(
          listenable: controller,
          builder: (innerContext, _) => ReportScreen(
            displayName: connection.displayName,
            busy: controller.busy,
            onBack: () => Navigator.of(routeContext).maybePop(),
            onSubmit:
                ({
                  required ReportReason reason,
                  String? narrative,
                  required bool alsoBlock,
                }) async {
                  // Captured BEFORE the await: a navigator looked up from a
                  // context after an async gap may belong to a route that has
                  // already gone.
                  final reportRoute = Navigator.of(routeContext);
                  final result = await controller.report(
                    userId: connection.counterpartyId,
                    reason: reason,
                    narrative: narrative,
                    conversationId: connection.conversationId,
                    alsoBlock: alsoBlock,
                  );
                  if (result is Ok<void>) {
                    reportRoute.pop();
                    // Blocking ended the connection, so the surface behind
                    // this one is about something that no longer exists.
                    if (alsoBlock) navigator.pop();
                    // CR-047 decision 2: a NEUTRAL acknowledgement — received, and
                    // nothing about what happens next or about the other account.
                    navigator.push(
                      PageRouteBuilder<void>(
                        opaque: false,
                        pageBuilder: (ackContext, _, _) => BlockingInterstitial(
                          severity: Severity.informational,
                          glyph: Icons.check_circle_outline,
                          headline: l10n.reportDone,
                          body: l10n.reportReceivedBody,
                          routes: [
                            InterstitialRoute(
                              label: l10n.reportReceivedClose,
                              onSelected: () => Navigator.of(ackContext).pop(),
                            ),
                          ],
                        ),
                      ),
                    );
                  }
                },
          ),
        ),
      ),
    );
  }
}

/// Whether the call action is offered on a connection.
///
/// R-1 (M11-G decision 4): ABSENT when the server says calls are switched off — never a control the server would
/// then refuse. Also absent where this build has no calling wired, or the connection has no live conversation
/// (rule 16). Public so the exact predicate the tab uses is the one the tests prove.
bool callActionOffered({
  required bool callsWired,
  required ConnectionSummary connection,
}) =>
    callsWired &&
    connection.callsAvailable &&
    (connection.conversationId ?? '').isNotEmpty;
