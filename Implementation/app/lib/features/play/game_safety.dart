/// FDD 5.8 / M1 P4 — "Report/block remains accessible from the game room", in one gesture.
///
/// FOUND IN THE AUDIT (2026-11-25): every renderer drew a Safety control, and the Play tab handed each one
/// `onSafety: () {}`. The control was inert on every stage. This is what it opens: the same Report and Block
/// the connection surface offers (the same strings, screens and confirmation, never a second design), with the
/// game session as the report's interaction context (CR-051), and safety resources one row away.
///
/// A Workshop surface pushed over the Theatre stage: safety is never styled as part of the game.
library;

import 'package:flutter/material.dart' show Icons;
import 'package:flutter/widgets.dart';

import '../../app/connections_controller.dart';
import '../../design/components/back.dart';
import '../../design/components/interstitial.dart';
import '../../design/components/screen.dart';
import '../../design/components/text.dart';
import '../../design/surface.dart';
import '../../design/theme.dart';
import '../../design/tokens/space.dart';
import '../../domain/connections.dart';
import '../../domain/result.dart';
import '../../l10n/app_localizations.dart';
import '../connections/report_screen.dart';
import '../shared/choice_row.dart';

void openGameSafety(
  BuildContext context, {
  required ConnectionsController controller,
  required String counterpartyId,
  required String counterpartyName,
  required String sessionId,
  required VoidCallback onBlocked,
  VoidCallback? onSafetyResources,
}) {
  Navigator.of(context).push(
    PageRouteBuilder<void>(
      pageBuilder: (routeContext, _, _) => _GameSafetyScreen(
        controller: controller,
        counterpartyId: counterpartyId,
        name: counterpartyName,
        sessionId: sessionId,
        onBlocked: onBlocked,
        onSafetyResources: onSafetyResources,
      ),
    ),
  );
}

class _GameSafetyScreen extends StatelessWidget {
  const _GameSafetyScreen({
    required this.controller,
    required this.counterpartyId,
    required this.name,
    required this.sessionId,
    required this.onBlocked,
    this.onSafetyResources,
  });

  final ConnectionsController controller;
  final String counterpartyId;
  final String name;
  final String sessionId;
  final VoidCallback onBlocked;
  final VoidCallback? onSafetyResources;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) => TwinninScreen(
        surfaceClass: SurfaceClass.workshop,
        chrome: BackChrome(onBack: () => Navigator.of(context).maybePop()),
        child: ContentColumn(
          child: ListView(
            children: [
              const SizedBox(height: Space.s6),
              TwinninText.displayL(l10n.connectionSafetyTitle),
              const SizedBox(height: Space.s8),
              ChoiceRow(
                title: l10n.connectionReportTitle(name),
                detail: l10n.connectionReportDetail,
                onTap: controller.busy ? null : () => _report(context),
              ),
              ChoiceRow(
                title: l10n.connectionBlockTitle(name),
                detail: l10n.connectionBlockDetail,
                onTap: controller.busy ? null : () => _confirmBlock(context),
              ),
              if (onSafetyResources != null)
                ChoiceRow(
                  title: l10n.connectionSafetyResources,
                  detail: l10n.connectionSafetyResourcesDetail,
                  onTap: onSafetyResources,
                ),
            ],
          ),
        ),
      ),
    );
  }

  void _confirmBlock(BuildContext context) {
    final l10n = L10n.of(context);
    final navigator = Navigator.of(context);
    navigator.push(
      PageRouteBuilder<void>(
        opaque: false,
        pageBuilder: (routeContext, _, _) => BlockingInterstitial(
          severity: Severity.actionRequired,
          glyph: Icons.block,
          headline: l10n.blockConfirmHeadline(name),
          body: l10n.blockConfirmBody,
          routes: [
            InterstitialRoute(
              label: l10n.blockConfirmAction,
              onSelected: () async {
                Navigator.of(routeContext).pop();
                final r = await controller.block(userId: counterpartyId);
                if (r is Ok<BlockOutcome>) {
                  // The game cannot go on with someone you blocked: back to the lobby.
                  navigator.pop();
                  onBlocked();
                }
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

  void _report(BuildContext context) {
    final l10n = L10n.of(context);
    final navigator = Navigator.of(context);
    navigator.push(
      PageRouteBuilder<void>(
        pageBuilder: (routeContext, _, _) => ListenableBuilder(
          listenable: controller,
          builder: (_, _) => ReportScreen(
            displayName: name,
            busy: controller.busy,
            onBack: () => Navigator.of(routeContext).maybePop(),
            onSubmit:
                ({
                  required ReportReason reason,
                  String? narrative,
                  required bool alsoBlock,
                }) async {
                  final reportRoute = Navigator.of(routeContext);
                  final result = await controller.report(
                    userId: counterpartyId,
                    reason: reason,
                    narrative: narrative,
                    sessionId: sessionId,
                    alsoBlock: alsoBlock,
                  );
                  if (result is! Ok<void>) return;
                  reportRoute.pop();
                  if (alsoBlock) {
                    navigator.pop();
                    onBlocked();
                  }
                  // CR-047 decision 2: the same neutral acknowledgement as everywhere else.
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
                },
          ),
        ),
      ),
    );
  }
}
