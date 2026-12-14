/// fr_layout_m11h_test.dart — bilingual layout QA for the M11-H screens, on the FINAL approved fr-CA (2026-11-26).
///
/// `fr_layout_qa_test.dart` predates these surfaces. Each M11-H screen that carries the 109 approved strings is rendered
/// in fr-CA at a 390 x 844 phone at 100% and at 200% text; a layout overflow is an exception and fails the test. The
/// approved copy is asserted present, so the run is on the real French and not on an empty or English screen.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twinnin/app/account_scope.dart';
import 'package:twinnin/design/theme.dart';
import 'package:twinnin/domain/profile_details.dart';
import 'package:twinnin/domain/account.dart';
import 'package:twinnin/domain/eligibility.dart';
import 'package:twinnin/domain/game.dart';
import 'package:twinnin/domain/result.dart';
import 'package:twinnin/features/account/account_screens.dart';
import 'package:twinnin/features/account/verification_status_screen.dart';
import 'package:twinnin/features/play/escalation_offer.dart';
import 'package:twinnin/features/play/game_now.dart';
import 'package:twinnin/features/play/session_stage.dart' show levelName;
import 'package:twinnin/l10n/app_localizations.dart';

class _Account implements AccountClient {
  AccountSettings get _s => const AccountSettings(
    locale: 'fr-CA',
    comfort: ComfortLevel.flirty,
    jurisdictionCode: 'CA-QC',
    jurisdictionNameEn: 'Quebec',
    jurisdictionNameFr: 'Québec',
    releaseState: 'dev',
    profile: OwnProfile(displayName: 'Gabrielle'),
  );

  @override
  Future<Result<AccountSettings>> settings() async => Result.ok(_s);
  @override
  Future<Result<AccountSettings>> setLocale(String l) async => Result.ok(_s);
  @override
  Future<Result<AccountSettings>> setComfort(ComfortLevel level) async =>
      Result.ok(_s);
  @override
  Future<Result<List<BlockedAccount>>> blocks() async => Result.ok([
    BlockedAccount(
      userId: 'u-1',
      displayName: 'Marie-Ève',
      blockedAt: DateTime(2026, 11, 1),
    ),
  ]);
  @override
  Future<Result<void>> unblock(String userId) async => const Result.ok(null);
  // CR-079: About You. Not exercised by this test; answered as an empty profile.
  @override
  Future<Result<OwnDetails>> profileDetails() async =>
      const Result.ok(OwnDetails(details: ProfileDetails(), interestedIn: []));

  @override
  Future<Result<void>> saveProfileDetails(ProfileDetails details) async =>
      const Result.ok(null);

  @override
  Future<Result<void>> saveInterestedIn(List<String> categories) async =>
      const Result.ok(null);

  @override
  Future<Result<void>> unmatch(String userId) async => const Result.ok(null);
  @override
  Future<void> signOut() async {}
}

class _GameNow implements GameNowClient {
  _GameNow(this.next);
  final GameNowStatus next;
  @override
  Future<Result<GameNowStatus>> status() async => Result.ok(next);
  @override
  Future<Result<GameNowStatus>> enter(GameType game) async => Result.ok(next);
  @override
  Future<Result<GameNowStatus>> leave() async => Result.ok(next);
  @override
  Future<Result<void>> respond({
    required String pairingId,
    required bool accept,
  }) async => const Result.ok(null);
}

const _eligible = EligibilityStatus(
  ageEligibility: AgeEligibilityState.eligible,
  accountVerified: true,
  photoVerification: Capability.unavailable('not_implemented_in_mvp'),
  identityVerification: Capability.unavailable('not_implemented_in_mvp'),
);

Future<void> _pump(WidgetTester t, Widget child, double scale) async {
  t.view.physicalSize = const Size(1170, 2532); // 390 x 844 at 3x
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(
      key: UniqueKey(),
      theme: TwinninTheme.of(Brightness.light),
      locale: const Locale('fr', 'CA'),
      localizationsDelegates: L10n.localizationsDelegates,
      supportedLocales: L10n.supportedLocales,
      builder: (context, c) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(scale)),
        child: c!,
      ),
      home: child,
    ),
  );
  for (var i = 0; i < 6; i++) {
    await t.pump(const Duration(milliseconds: 200));
  }
}

void main() {
  void noop() {}
  final screens = <String, (Widget Function(), String)>{
    'You tab': (
      () => VerificationStatusScreen(
        status: _eligible,
        // Rule 58 (2026-12-05): the You tab's profile rows moved into Edit your story (one destination).
        // Rule 58 (2026-12-10, Profile Dashboard): the account rows moved to Account Settings (checked below).
        onEditStory: noop,
        onDatingPreferences: noop,
        onPersonalDetails: noop,
        onMembership: noop,
        onLanguage: noop,
        languageLabel: 'Français (Canada)',
        onRegion: noop,
        onBlocked: noop,
        onSafetyResources: noop,
        onPrivacy: noop,
        onSignOut: noop,
        onHelp: noop,
      ),
      'Modifier votre histoire',
    ),
    'Safety & privacy': (
      () => SafetyPrivacyScreen(
        status: _eligible,
        onBack: noop,
        onBlocked: noop,
        onSafetyResources: noop,
        onPrivacy: noop,
      ),
      'Comptes bloqués',
    ),
    'Account Settings': (
      () => AccountSettingsScreen(
        onBack: noop,
        onPersonalDetails: noop,
        onNotifications: noop,
        onLanguage: noop,
        languageLabel: 'Français (Canada)',
        onRegion: noop,
        onSafetyPrivacy: noop,
        onSignOut: noop,
      ),
      'Connexion',
    ),
    'Language': (
      () => LanguageScreen(
        client: _Account(),
        choice: LocaleChoice(),
        onBack: noop,
      ),
      'Langue',
    ),
    'Comfort level': (
      () => ComfortScreen(client: _Account(), onBack: noop),
      'Niveau de confort',
    ),
    'Region': (
      () => RegionScreen(client: _Account(), onBack: noop, onHelp: noop),
      'Votre région',
    ),
    'Blocked accounts': (
      () => BlockedAccountsScreen(client: _Account(), onBack: noop),
      'Comptes bloqués',
    ),
    'Privacy and data': (
      () => PrivacyDataScreen(onBack: noop, onRequest: (_) {}),
      'Confidentialité et données personnelles',
    ),
    'Escalation': (
      () => EscalationOfferScreen(
        offer: const EscalationOffer(
          from: IntensityLevel.icebreaker,
          to: IntensityLevel.romantic,
        ),
        levelName: levelName,
        onDecide: (_) {},
      ),
      'Passer au niveau Romantic?',
    ),
  };
  final gameNow = <String, (GameNowStatus, String)>{
    'Game Now found': (
      const GameNowStatus(
        state: GameNowState.found,
        pairingId: 'p',
        game: 'guess_me',
        counterpartyName: 'Gabrielle',
      ),
      'Pas cette fois',
    ),
    'Game Now closed': (
      const GameNowStatus(state: GameNowState.closed),
      'Cette partie n’a pas commencé',
    ),
    'Game Now unavailable': (
      const GameNowStatus(state: GameNowState.unavailable, game: 'guess_me'),
      'Personne n’est disponible pour jouer en ce moment',
    ),
  };

  for (final scale in const [1.0, 2.0]) {
    final pct = '${(scale * 100).toInt()}%';
    for (final e in screens.entries) {
      testWidgets('fr-CA ${e.key} at $pct: approved copy, no overflow', (
        t,
      ) async {
        await _pump(t, e.value.$1(), scale);
        // A long list builds lazily: scroll it through, collecting every approved heading on the way, so the rows
        // below the fold are laid out (and checked for overflow) too.
        // RULE 58: before CR-063 the You tab showed its section headings and Sign out directly. CR-063 rebuilt it
        // to six cards; the UI redesign (§3.4, 2026-12-01) brought the rows back as grouped sections whose headings
        // are the SAME approved strings, shown in capitals. The check is the same — the approved French headings and
        // rows are on screen, at both scales, without overflow.
        // RULE 58 (2026-12-05, unified profile redesign): the You tab is three destinations + Help; its approved
        // account and privacy rows moved, unchanged, to Safety & privacy — checked there, at both scales.
        final wanted = switch (e.key) {
          // RULE 58 (2026-12-10, Profile Dashboard): the account rows (Language, Sign-in) moved, unchanged, from Safety
          // & privacy to Account Settings — checked there; privacy requests stay on Safety & privacy.
          'You tab' => ['Aide et soutien'],
          'Safety & privacy' => [
            'Comptes bloqués',
            'Confidentialité et données personnelles',
          ],
          'Account Settings' => ['Connexion', 'Langue'],
          _ => [e.value.$2],
        };
        final seen = <String>{};
        for (var i = 0; i < 40; i++) {
          for (final w in wanted) {
            if (find.text(w).evaluate().isNotEmpty) seen.add(w);
          }
          if (seen.length == wanted.length) break;
          final scroll = find.byType(Scrollable);
          if (scroll.evaluate().isEmpty) break;
          await t.drag(scroll.first, const Offset(0, -300));
          await t.pump(const Duration(milliseconds: 100));
        }
        expect(seen, wanted.toSet(), reason: 'approved French not on screen');
        expect(t.takeException(), isNull);
      });
    }
    for (final e in gameNow.entries) {
      testWidgets('fr-CA ${e.key} at $pct: approved copy, no overflow', (
        t,
      ) async {
        final c = GameNowController(
          client: _GameNow(e.value.$1),
          onStarted: noop,
          interval: const Duration(hours: 1),
        );
        await c.load();
        await _pump(
          t,
          GameNowScreen(
            controller: c,
            onBack: noop,
            gameName: (w) => 'Guess Me',
          ),
          scale,
        );
        expect(
          find.text(e.value.$2),
          findsWidgets,
          reason: 'approved French not on screen',
        );
        expect(t.takeException(), isNull);
        c.dispose();
      });
    }
  }
}
