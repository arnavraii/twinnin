// router_profile_race_test.dart — M11-F Android QA defect: the launch dead end.
//
// At launch the session and the profile refresh concurrently. The router chooses between the
// profile flow and the tabs from the PROFILE, but rebuilt only when the SESSION changed — so when
// readiness arrived after the session's last change, the flow reached "done", called
// followServer(), and nothing rebuilt the router: "That is everything." with no tabs and no way out.
// Found on an emulator as a restricted user, whose launch timing exposed it; nothing about it is
// restriction-specific. This reproduces the ordering deterministically.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twinnin/app/discovery_controller.dart';
import 'package:twinnin/app/router.dart';
import 'package:twinnin/app/session.dart';
import 'package:twinnin/design/theme.dart';
import 'package:twinnin/domain/client.dart';
import 'package:twinnin/domain/discovery_fixtures.dart';
import 'package:twinnin/domain/game.dart';
import 'package:twinnin/domain/profile.dart';
import 'package:twinnin/domain/result.dart';
import 'package:twinnin/features/onboarding/profile_controller.dart';
import 'package:twinnin/features/play/play_controller.dart';
import 'package:twinnin/l10n/app_localizations.dart';
import 'package:twinnin/observability/analytics.dart';

/// Answers readiness only when the test releases it, so the arrival ORDER is the test's to choose.
class _Gated implements ProfileClient {
  _Gated(this._gate);

  final Future<void> _gate;

  @override
  Future<Result<ProfileReadiness>> readiness() async {
    await _gate;
    return Result.ok(
      const ProfileReadiness(
        hasProfile: true,
        interestCount: 3,
        approvedMedia: 1,
        pendingMedia: 0,
        hasLocation: true,
        isComplete: true,
        // CR-075 (rule 58): a finished profile, as the server now records it.
        requirements: ProfileRequirements(
          photosCounted: 6,
          photosApproved: 6,
          answers: 3,
          minPhotos: 6,
          minAnswers: 3,
          onboardingMet: true,
          discoverMet: true,
          onboardingCompleted: true,
        ),
      ),
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnsupportedError('not used here');
}

void main() {
  testWidgets('readiness arriving AFTER the session still reaches the tabs', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844) * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    final gate = Completer<void>();
    final profile = ProfileController(client: _Gated(gate.future));
    final session = Session(
      client: FixtureDomainClient(),
      analytics: const ConsoleAnalytics(),
    )..goTo(OnboardingStep.complete);

    await tester.pumpWidget(
      MaterialApp(
        theme: TwinninTheme.of(Brightness.light),
        locale: const Locale('en', 'CA'),
        localizationsDelegates: L10n.localizationsDelegates,
        supportedLocales: L10n.supportedLocales,
        home: TwinninRouter(
          session: session,
          discovery: DiscoveryController(
            client: FixtureDiscoveryClient(),
            analytics: const ConsoleAnalytics(),
          ),
          play: PlayController(client: const UnavailableGameClient()),
          profile: profile,
        ),
      ),
    );
    await tester.pump();

    // Positive control: while readiness is outstanding the profile flow is what is shown.
    expect(
      find.byType(NavigationBar).evaluate().isEmpty ||
          find.text('Discover').evaluate().isEmpty,
      isTrue,
    );

    // Readiness lands now — after the session's last change. Nothing else notifies the session.
    gate.complete();
    await tester.pumpAndSettle(
      const Duration(milliseconds: 100),
      EnginePhase.sendSemanticsUpdate,
      const Duration(seconds: 5),
    );

    expect(
      find.text('That is everything.'),
      findsNothing,
      reason:
          'the launch must not strand the person on the finished profile flow',
    );
    expect(find.text('Discover'), findsWidgets, reason: 'the tabs are reached');
  });
}
