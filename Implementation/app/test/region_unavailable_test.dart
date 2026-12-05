/// region_unavailable_test.dart — CR-055 / SY-12. When Twinnin is not available in the person's own
/// jurisdiction, the server answers `jurisdiction_unavailable`. The client shows SY-12: severity 2,
/// distinct from SF-09, neutral, bilingual, with Help and safety resources one tap away — and it
/// never names an enforcement detail.
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:twinnin/app/discovery_controller.dart';
import 'package:twinnin/config/environment.dart';
import 'package:twinnin/design/components/interstitial.dart';
import 'package:twinnin/design/theme.dart';
import 'package:twinnin/domain/api_transport.dart';
import 'package:twinnin/domain/discovery_fixtures.dart';
import 'package:twinnin/domain/eligibility.dart';
import 'package:twinnin/domain/game.dart';
import 'package:twinnin/features/play/play_controller.dart';
import 'package:twinnin/features/safety/region_unavailable_screen.dart';
import 'package:twinnin/features/safety/restriction_screen.dart';
import 'package:twinnin/features/shell/root_shell.dart';
import 'package:twinnin/l10n/app_localizations.dart';
import 'package:twinnin/observability/analytics.dart';

const _keys = [
  'regionUnavailableHeadline',
  'regionUnavailableBody',
  'regionUnavailableStillAvailable',
  'regionUnavailableHelp',
  'regionUnavailableSafety',
  'regionUnavailableContinue',
];

// Words that would disclose an enforcement detail, a decision about the person, or the mechanism.
final _forbidden = RegExp(
  r'(restrict|suspend|ban|block(ed)? from|law|legal|regulat|government|compliance|violation|enforce|'
  r'restreint|suspendu|interdit|loi|légal|réglement|gouvernement|conformité|infraction)',
  caseSensitive: false,
);

ApiTransport _transport(int status, String error) => ApiTransport(
  config: const AppConfig(
    environment: AppEnvironment.dev,
    apiBaseUrl: 'https://project.supabase.co',
    publishableKey: 'anon-key',
  ),
  httpClient: MockClient(
    (_) async => http.Response(
      '{"error":"$error"}',
      status,
      headers: {'content-type': 'application/json'},
    ),
  ),
);

Future<void> _pump(
  WidgetTester t,
  Widget child, {
  Locale locale = const Locale('en', 'CA'),
}) async {
  t.view.physicalSize = const Size(1080, 2400);
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(
      key: UniqueKey(),
      theme: TwinninTheme.of(Brightness.light),
      locale: locale,
      localizationsDelegates: L10n.localizationsDelegates,
      supportedLocales: L10n.supportedLocales,
      home: child,
    ),
  );
  await t.pumpAndSettle();
}

Map<String, dynamic> _arb(String f) =>
    jsonDecode(File('lib/l10n/$f').readAsStringSync()) as Map<String, dynamic>;

void main() {
  test(
    'the transport signals `jurisdiction_unavailable` on its OWN channel — never as a restriction',
    () async {
      final region = _transport(403, 'jurisdiction_unavailable');
      await region.callFunction(
        'chat-send',
        body: const {},
        authenticated: false,
      );
      expect(region.jurisdictionUnavailableRefusals.value, 1);
      expect(
        region.restrictedRefusals.value,
        0,
        reason: 'SF-09 must never follow a jurisdiction refusal',
      );
      final restricted = _transport(403, 'account_restricted');
      await restricted.callFunction(
        'chat-send',
        body: const {},
        authenticated: false,
      );
      expect(
        restricted.jurisdictionUnavailableRefusals.value,
        0,
        reason: 'and SY-12 never follows a restriction',
      );
      final neutral = _transport(403, 'cannot_send');
      await neutral.callFunction(
        'chat-send',
        body: const {},
        authenticated: false,
      );
      expect(
        neutral.jurisdictionUnavailableRefusals.value,
        0,
        reason:
            "a counterparty's neutral refusal is not this person's jurisdiction",
      );
    },
  );

  test(
    'every string exists in English AND French, and no wording discloses enforcement detail',
    () {
      final en = _arb('app_en.arb'), fr = _arb('app_fr.arb');
      for (final k in _keys) {
        expect(en[k], isA<String>(), reason: '$k (en)');
        expect(fr[k], isA<String>(), reason: '$k (fr)');
        expect(
          fr[k],
          isNot(en[k]),
          reason: '$k: French must be French, not a copy of the English',
        );
        expect(
          _forbidden.hasMatch(en[k] as String),
          isFalse,
          reason: '$k (en): ${en[k]}',
        );
        expect(
          _forbidden.hasMatch(fr[k] as String),
          isFalse,
          reason: '$k (fr): ${fr[k]}',
        );
        expect(
          RegExp(
            r'[\u{1F300}-\u{1FAFF}\u{2600}-\u{27BF}]',
            unicode: true,
          ).hasMatch('${en[k]}${fr[k]}'),
          isFalse,
          reason: 'rule 29: no emoji',
        );
      }
    },
  );

  testWidgets(
    'SY-12 is severity 2, not SF-09 — and names the routes that stay open',
    (t) async {
      var help = 0, safety = 0, cont = 0;
      await _pump(
        t,
        RegionUnavailableScreen(
          onContinue: () => cont++,
          onHelp: () => help++,
          onSafetyResources: () => safety++,
        ),
      );
      final i = t.widget<BlockingInterstitial>(
        find.byType(BlockingInterstitial),
      );
      expect(
        i.severity,
        Severity.actionRequired,
        reason: 'D-M2-24: SY-12 is severity 2; SF-09 is severity 3',
      );
      expect(
        find.text('Not available where you are right now'),
        findsOneWidget,
      );
      expect(
        find.textContaining('conversations and history are kept'),
        findsOneWidget,
      );
      expect(find.textContaining('appeal a decision'), findsOneWidget);
      // M11-F §12 final decision (2026-11-24): data-rights workflows are not active, so the copy offers a REQUEST
      // for access, export or deletion — never the act itself. The old wording must not come back.
      expect(
        find.textContaining(
          'request access to, export or deletion of your data',
        ),
        findsOneWidget,
      );
      expect(find.textContaining('download or delete'), findsNothing);
      expect(find.text('Your account is restricted'), findsNothing);
      expect(
        find.text('Appeal'),
        findsNothing,
        reason: 'there is no decision about the person to appeal',
      );
      expect(
        ProtectedSurface.isActive,
        isTrue,
        reason: 'SF-09 never stacks on SY-12',
      );
      await t.tap(find.text('Help & support'));
      await t.tap(find.text('Safety resources'));
      await t.tap(find.text('Continue'));
      expect([help, safety, cont], [1, 1, 1]);
    },
  );

  testWidgets('a route that is not wired is absent, never dead', (t) async {
    await _pump(t, RegionUnavailableScreen(onContinue: () {}));
    expect(find.text('Help & support'), findsNothing);
    expect(find.text('Safety resources'), findsNothing);
    expect(find.text('Continue'), findsOneWidget);
  });

  testWidgets('fr-CA renders the French, and fits at 200% text', (t) async {
    await _pump(
      t,
      RegionUnavailableScreen(
        onContinue: () {},
        onHelp: () {},
        onSafetyResources: () {},
      ),
      locale: const Locale('fr', 'CA'),
    );
    expect(
      find.text('Non disponible dans votre région pour le moment'),
      findsOneWidget,
    );
    expect(find.text('Aide et soutien'), findsOneWidget);
    expect(find.text('Ressources de sécurité'), findsOneWidget);
    t.platformDispatcher.textScaleFactorTestValue = 2.0;
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    await t.pumpAndSettle();
    expect(
      t.takeException(),
      isNull,
      reason: 'no overflow at 200% in French (15-25% expansion, rule 9)',
    );
    expect(
      find.textContaining(
        "demander l'accès à vos données, leur exportation ou leur suppression",
      ),
      findsOneWidget,
    );
  });

  for (final locale in const [Locale('en', 'CA'), Locale('fr', 'CA')]) {
    testWidgets(
      '$locale: fits at 200% text and meets the tap-target, label and contrast guidelines',
      (t) async {
        final handle = t.ensureSemantics();
        await _pump(
          t,
          RegionUnavailableScreen(
            onContinue: () {},
            onHelp: () {},
            onSafetyResources: () {},
          ),
          locale: locale,
        );
        t.platformDispatcher.textScaleFactorTestValue = 2.0;
        addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
        await t.pumpAndSettle();
        expect(t.takeException(), isNull, reason: 'no overflow at 200%');
        await expectLater(t, meetsGuideline(androidTapTargetGuideline));
        await expectLater(t, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(t, meetsGuideline(textContrastGuideline));
        handle.dispose();
      },
    );
  }

  group('the shell', () {
    DiscoveryController controller() {
      final c = DiscoveryController(
        client: FixtureDiscoveryClient(),
        analytics: const ConsoleAnalytics(),
      );
      addTearDown(c.dispose);
      return c;
    }

    const eligible = EligibilityStatus(
      ageEligibility: AgeEligibilityState.eligible,
      accountVerified: true,
      photoVerification: Capability.unavailable('not_implemented_in_mvp'),
      identityVerification: Capability.unavailable('not_implemented_in_mvp'),
    );

    testWidgets(
      'a `jurisdiction_unavailable` refusal shows SY-12 once — and never SF-09',
      (t) async {
        final signal = ValueNotifier<int>(0);
        await _pump(
          t,
          RootShell(
            play: PlayController(client: const UnavailableGameClient()),
            status: eligible,
            discovery: controller(),
            onContinueSetup: () {},
            regionUnavailable: signal,
          ),
        );
        expect(
          find.byType(RegionUnavailableScreen),
          findsNothing,
          reason: 'positive control: not before a refusal',
        );
        signal.value++;
        await t.pumpAndSettle();
        expect(find.byType(RegionUnavailableScreen), findsOneWidget);
        expect(find.byType(RestrictionScreen), findsNothing);
        signal.value++;
        await t.pumpAndSettle();
        expect(
          find.byType(RegionUnavailableScreen),
          findsOneWidget,
          reason: 'never stacked on itself',
        );
        await t.tap(find.text('Continue'));
        await t.pumpAndSettle();
        expect(
          find.byType(RegionUnavailableScreen),
          findsNothing,
          reason: 'severity 2 is dismissable',
        );
        signal.value++;
        await t.pumpAndSettle();
        expect(
          find.byType(RegionUnavailableScreen),
          findsOneWidget,
          reason: 'and returns on the next refusal',
        );
      },
    );
  });
}
