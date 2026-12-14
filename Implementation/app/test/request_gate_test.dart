/// 0137 (owner, 2026-12-10): NO REQUEST UNTIL THE PROFILE ESSENTIALS ARE COMPLETE — the app's side.
///
/// The SERVER refuses on its own (suite 680, `request_gate_e2e.py`); the app only says so, from the server's answers:
///   * with the gate on, a Spark explains what is missing instead of sending — and a Pass is untouched;
///   * positive control: with the gate off, Spark opens the ordinary confirmation;
///   * the controllers turn the gate on ONLY on the server's own `profile_essentials_incomplete` refusal;
///   * the readiness model reads the server's essentials and fails closed when they are absent;
///   * the Profile Details panel counts the SERVER's essentials when present, so it can never disagree with the gate.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twinnin/app/discovery_controller.dart';
import 'package:twinnin/design/theme.dart';
import 'package:twinnin/domain/discovery.dart';
import 'package:twinnin/domain/game.dart';
import 'package:twinnin/domain/profile.dart';
import 'package:twinnin/domain/profile_details.dart';
import 'package:twinnin/domain/result.dart';
import 'package:twinnin/features/account/about_you.dart';
import 'package:twinnin/features/discovery/discover_screen.dart';
import 'package:twinnin/features/play/game_now.dart';
import 'package:twinnin/l10n/app_localizations.dart';
import 'package:twinnin/observability/analytics.dart';

const _rae = Candidate(
  id: 'c1',
  displayName: 'Rae',
  age: 29,
  effectiveCeiling: IntensityLevel.icebreaker,
);

Future<void> _pump(WidgetTester t, Widget child) async {
  t.view.physicalSize = const Size(412, 915);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(
      theme: TwinninTheme.of(Brightness.dark),
      locale: const Locale('en', 'CA'),
      localizationsDelegates: L10n.localizationsDelegates,
      supportedLocales: L10n.supportedLocales,
      home: child,
    ),
  );
  await t.pumpAndSettle();
}

const _refused = DomainFailure(
  kind: FailureKind.rejected,
  code: 'profile_essentials_incomplete',
);
const _other = DomainFailure(kind: FailureKind.unavailable, code: 'internal');

class _Discovery implements DiscoveryClient {
  _Discovery(this.answer);

  final Result<DecisionOutcome> answer;

  @override
  Future<Result<List<Candidate>>> feed({int limit = 20}) async =>
      const Result.ok([_rae]);

  @override
  Future<Result<DecisionOutcome>> decide({
    required String subjectId,
    required DiscoveryDecision decision,
  }) async => answer;

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnsupportedError('not used here');
}

class _NoAnalytics implements Analytics {
  const _NoAnalytics();

  @override
  void record(AnalyticsEvent event, {String? jurisdiction, String? locale}) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _GameNow implements GameNowClient {
  _GameNow(this.enterAnswer);

  final Result<GameNowStatus> enterAnswer;

  @override
  Future<Result<GameNowStatus>> status() async =>
      const Result.ok(GameNowStatus(state: GameNowState.idle));

  @override
  Future<Result<GameNowStatus>> enter(GameType game) async => enterAnswer;

  @override
  Future<Result<GameNowStatus>> leave() async =>
      const Result.ok(GameNowStatus(state: GameNowState.idle));

  @override
  Future<Result<void>> respond({
    required String pairingId,
    required bool accept,
  }) async => const Result.ok(null);
}

void main() {
  group('Discover', () {
    testWidgets(
      'gate ON: a Spark explains what is missing and sends NOTHING; a Pass is untouched',
      (t) async {
        final decisions = <DiscoveryDecision>[];
        var completed = 0;
        await _pump(
          t,
          DiscoverScreen(
            candidate: _rae,
            photos: const ['https://example.invalid/1'],
            onDecide: decisions.add,
            requestGate: RequestGate(
              missing: 'Looking for',
              onComplete: () => completed++,
            ),
          ),
        );
        await t.tap(find.bySemanticsLabel('Send Rae a Spark').last);
        await t.pumpAndSettle();
        expect(find.byType(SparkSheet), findsNothing);
        expect(find.byKey(const ValueKey('essentials-gate')), findsOneWidget);
        expect(
          find.text('Finish your profile essentials first'),
          findsOneWidget,
        );
        expect(find.text('Still to add: Looking for'), findsOneWidget);
        await t.tap(find.byKey(const ValueKey('essentials-gate-complete')));
        await t.pumpAndSettle();
        expect(completed, 1, reason: 'opens the profile editor');
        expect(decisions, isEmpty, reason: 'no request was sent');

        await t.tap(find.bySemanticsLabel('Pass on this profile'));
        await t.pumpAndSettle();
        expect(decisions, [DiscoveryDecision.pass], reason: 'never gated');
      },
    );

    testWidgets(
      'POSITIVE CONTROL — gate OFF: Spark opens the ordinary confirmation',
      (t) async {
        await _pump(
          t,
          DiscoverScreen(
            candidate: _rae,
            photos: const ['https://example.invalid/1'],
            onDecide: (_) {},
          ),
        );
        await t.tap(find.bySemanticsLabel('Send Rae a Spark').last);
        await t.pumpAndSettle();
        expect(find.byType(SparkSheet), findsOneWidget);
        expect(find.byKey(const ValueKey('essentials-gate')), findsNothing);
      },
    );

    test(
      'the controller turns the gate on ONLY for the server\'s essentials refusal',
      () async {
        Future<bool> after(Result<DecisionOutcome> answer) async {
          final c = DiscoveryController(
            client: _Discovery(answer),
            analytics: const _NoAnalytics(),
          );
          await c.load();
          await c.decide(DiscoveryDecision.like);
          return c.essentialsRefused;
        }

        expect(await after(const Result.failure(_refused)), isTrue);
        expect(await after(const Result.failure(_other)), isFalse);
        expect(
          await after(const Result.ok(DecisionOutcome(matched: false))),
          isFalse,
        );
      },
    );
  });

  group('Game Now', () {
    testWidgets(
      'the server\'s refusal is explained, with a way to finish the profile',
      (t) async {
        var completed = 0;
        final c = GameNowController(
          client: _GameNow(const Result.failure(_refused)),
          onStarted: () {},
        );
        await _pump(
          t,
          GameNowScreen(
            controller: c,
            onBack: () {},
            gameName: (w) => w,
            onCompleteProfile: () => completed++,
          ),
        );
        await c.enter(GameType.wouldYouRather);
        await t.pumpAndSettle();
        expect(c.essentialsNeeded, isTrue);
        expect(
          find.byKey(const ValueKey('game-now-essentials')),
          findsOneWidget,
        );
        await t.tap(find.text('Complete my profile'));
        expect(completed, 1);
        c.detach();
      },
    );

    test(
      'POSITIVE CONTROL: any other failure is not an essentials refusal',
      () async {
        final c = GameNowController(
          client: _GameNow(const Result.failure(_other)),
          onStarted: () {},
        );
        await c.enter(GameType.wouldYouRather);
        expect(c.essentialsNeeded, isFalse);
        c.detach();
      },
    );
  });

  group('the server\'s essentials', () {
    test('read fact by fact; absent means nothing is assumed', () {
      final e = ProfileEssentials.fromJson({
        'name': true,
        'age': true,
        'gender': true,
        'interested_in': true,
        'looking_for': false,
        'location': true,
        'height': true,
        'smoking': false,
        'drinking': true,
        'cannabis': true,
        'complete': false,
        'may_send_requests': false,
      })!;
      expect(e.maySendRequests, isFalse);
      // CR-082: height and lifestyle are read fact by fact too.
      expect(e.missing, [Essential.lookingFor, Essential.smoking]);
      expect(ProfileEssentials.fromJson(null), isNull);
      expect(
        ProfileEssentials.fromJson(const <String, dynamic>{})!.maySendRequests,
        isFalse,
        reason: 'fails closed',
      );
    });

    testWidgets(
      'the panel counts the SERVER\'s essentials, so it matches the gate',
      (t) async {
        await _pump(
          t,
          ProfileDetailsScreen(
            view: const DetailsView(
              own: OwnDetails(
                details: ProfileDetails({'intent': 'long_term'}),
                interestedIn: [],
                age: 31,
              ),
              genderIdentity: 'man',
              displayName: 'Eli',
              hasLocation: true,
              // The server says no location is on file: that is what counts.
              server: ProfileEssentials(
                name: true,
                age: true,
                gender: true,
                interestedIn: true,
                lookingFor: true,
                location: false,
                height: true,
                smoking: true,
                drinking: true,
                cannabis: true,
                complete: false,
                maySendRequests: false,
              ),
            ),
            save: DetailsSavers(
              details: (_) async => true,
              gender: (_, _) async => null,
              interestedIn: (_) async => true,
            ),
            onBack: () {},
          ),
        );
        // Rule 58: ten essentials since CR-082 (height and lifestyle), so one missing is 9/10.
        expect(find.text('Profile essentials 9/10'), findsOneWidget);
        expect(find.text('Still to add: Approximate location'), findsOneWidget);
      },
    );
  });
}
