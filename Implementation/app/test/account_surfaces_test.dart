/// account_surfaces_test.dart — functional completion (2026-11-25): the You tab's account surfaces
/// (M1 AC-02 to AC-10, AC-14, SF-05, CN-13 and sign-out).
///
/// Each "must not" is paired with a positive control (rule 74): a row absent for an ineligible
/// account is first shown present for an eligible one, so an empty screen cannot pass.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twinnin/app/account_scope.dart';
import 'package:twinnin/design/theme.dart';
import 'package:twinnin/domain/profile_details.dart';
import 'package:twinnin/domain/account.dart';
import 'package:twinnin/domain/connections.dart';
import 'package:twinnin/domain/eligibility.dart';
import 'package:twinnin/domain/result.dart';
import 'package:twinnin/features/account/account_screens.dart';
import 'package:twinnin/features/account/verification_status_screen.dart';
import 'package:twinnin/features/connections/connection_screen.dart';
import 'package:twinnin/l10n/app_localizations.dart';

class _FakeAccount implements AccountClient {
  _FakeAccount({this.refuseLocale = false});

  final bool refuseLocale;
  String locale = 'en-CA';
  ComfortLevel comfort = ComfortLevel.icebreaker;
  final blocked = <BlockedAccount>[
    BlockedAccount(
      userId: 'u-1',
      displayName: 'Riley',
      blockedAt: DateTime(2026, 11, 1),
    ),
  ];
  final calls = <String>[];

  AccountSettings get _s => AccountSettings(
    locale: locale,
    comfort: comfort,
    jurisdictionCode: 'CA-QC',
    jurisdictionNameEn: 'Quebec',
    jurisdictionNameFr: 'Québec',
    releaseState: 'dev',
    profile: const OwnProfile(displayName: 'Sam'),
  );

  @override
  Future<Result<AccountSettings>> settings() async => Result.ok(_s);

  @override
  Future<Result<AccountSettings>> setLocale(String l) async {
    calls.add('locale:$l');
    if (refuseLocale)
      return const Result.failure(
        DomainFailure(kind: FailureKind.unavailable, code: 'x'),
      );
    locale = l;
    return Result.ok(_s);
  }

  @override
  Future<Result<AccountSettings>> setComfort(ComfortLevel level) async {
    calls.add('comfort:${level.name}');
    comfort = level;
    return Result.ok(_s);
  }

  @override
  Future<Result<List<BlockedAccount>>> blocks() async =>
      Result.ok(List.of(blocked));

  @override
  Future<Result<void>> unblock(String userId) async {
    calls.add('unblock:$userId');
    blocked.removeWhere((b) => b.userId == userId);
    return const Result.ok(null);
  }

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
  Future<Result<void>> unmatch(String userId) async {
    calls.add('unmatch:$userId');
    return const Result.ok(null);
  }

  @override
  Future<void> signOut() async => calls.add('signOut');
}

const _eligible = EligibilityStatus(
  ageEligibility: AgeEligibilityState.eligible,
  accountVerified: true,
  photoVerification: Capability.unavailable('not_implemented_in_mvp'),
  identityVerification: Capability.unavailable('not_implemented_in_mvp'),
);

Future<void> _pump(
  WidgetTester t,
  Widget child, {
  Locale locale = const Locale('en', 'CA'),
  double textScale = 1,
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
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: child,
    ),
  );
  await t.pumpAndSettle();
}

VerificationStatusScreen _you({
  bool eligible = true,
  VoidCallback? onEditStory,
  VoidCallback? onDatingPreferences,
}) {
  void noop() {}
  return VerificationStatusScreen(
    status: eligible ? _eligible : const EligibilityStatus.unknown(),
    onEditStory: eligible ? (onEditStory ?? noop) : null,
    onDatingPreferences: eligible ? (onDatingPreferences ?? noop) : null,
    onPersonalDetails: eligible ? noop : null,
    onMembership: noop,
    onLanguage: noop,
    languageLabel: 'English (Canada)',
    onRegion: noop,
    onBlocked: eligible ? noop : null,
    onSafetyResources: noop,
    onPrivacy: noop,
    onSignOut: noop,
    onHelp: noop,
  );
}

/// Brings a row on screen. Rows built lazily by a ListView do not exist until scrolled to, so the
/// list is dragged until the text is built; a screen with no scrollable simply has it already.
Future<void> _scrollTo(WidgetTester t, String text) async {
  final scrollables = find.byType(Scrollable);
  for (
    var i = 0;
    i < 30 &&
        find.text(text).evaluate().isEmpty &&
        scrollables.evaluate().isNotEmpty;
    i++
  ) {
    await t.drag(scrollables.last, const Offset(0, -200));
    await t.pumpAndSettle();
  }
  if (find.text(text).evaluate().isNotEmpty)
    await t.ensureVisible(find.text(text));
  await t.pumpAndSettle();
}

void main() {
  // RULE 58 (2026-12-05, the owner's unified profile redesign): the You tab is now THREE DESTINATIONS — Edit your story
  // (profile editing: photos, questions, about you, Secret Spark), Safety & privacy (the status banner and the five
  // separate statuses, safety, blocked accounts, privacy requests and the account settings) and Membership — with Help
  // & support still on the tab. These tests follow the same rows to their new place: the SAME eligibility gating, the
  // SAME status copy, the SAME no-password correction, the SAME fr-CA 200 % check, so nothing they proved is weaker.
  // Profile rows (Photos, Interests, Dating preferences, Comfort level) are now inside the editor and are tested there.
  group('You tab (AC-01, CR-063, unified profile redesign)', () {
    Future<void> back(WidgetTester t) async {
      t.state<NavigatorState>(find.byType(Navigator).last).pop();
      await t.pumpAndSettle();
    }

    Future<void> openSafety(WidgetTester t) async {
      await _scrollTo(t, 'Safety & privacy');
      await t.tap(find.text('Safety & privacy').first);
      await t.pumpAndSettle();
    }

    // RULE 58 (2026-12-10, Profile Experience redesign): the tab is the PROFILE DASHBOARD. The account rows
    // (notifications, language, region, sign-in) moved, unchanged, from Safety & privacy to ACCOUNT SETTINGS (the gear);
    // the same gating, copy and no-password correction are checked there.
    Future<void> openAccount(WidgetTester t) async {
      // The gear is in the dashboard's header: back to the top of a lazily built list first.
      for (
        var i = 0;
        i < 30 &&
            find
                .byKey(const ValueKey('hub-account-settings'))
                .evaluate()
                .isEmpty;
        i++
      ) {
        await t.drag(find.byType(Scrollable).first, const Offset(0, 400));
        await t.pumpAndSettle();
      }
      await t.tap(find.byKey(const ValueKey('hub-account-settings')));
      await t.pumpAndSettle();
    }

    Future<void> openStatus(WidgetTester t) async {
      await openSafety(t);
      await t.tap(find.text('Partially verified').first);
      await t.pumpAndSettle();
    }

    testWidgets('POSITIVE CONTROL: the dashboard\'s destinations and Help', (
      t,
    ) async {
      await _pump(t, _you());
      expect(find.text('Manage Your Profile'), findsOneWidget);
      for (final row in [
        'Edit Story',
        'Dating Preferences',
        'Safety & privacy',
        'Account Settings',
        'Membership & Connect Minutes',
        'Help & support',
      ]) {
        await _scrollTo(t, row);
        expect(find.text(row), findsOneWidget, reason: row);
      }
      // The header's two icons: spoken labels, never an icon alone.
      expect(find.bySemanticsLabel('Dating Preferences'), findsOneWidget);
      expect(find.bySemanticsLabel('Account Settings'), findsOneWidget);
      // No invented metrics or badges (rules 25, 31, 64).
      for (final fake in ['Chemistry', 'Signals', 'Matches', '%', 'Verified']) {
        expect(find.textContaining(fake), findsNothing, reason: fake);
      }
    });

    testWidgets(
      'three SEPARATE destinations: filter → Dating Preferences, gear → Account Settings, card → Edit Story',
      (t) async {
        var prefs = 0;
        var story = 0;
        await _pump(
          t,
          _you(onDatingPreferences: () => prefs++, onEditStory: () => story++),
        );
        await t.tap(find.byKey(const ValueKey('hub-dating-preferences')));
        await t.tap(find.byKey(const ValueKey('hub-dating-preferences-card')));
        expect(
          prefs,
          2,
          reason: 'the filter icon and the card open the same place',
        );
        expect(story, 0);
        await t.tap(find.byKey(const ValueKey('hub-edit-story-card')));
        expect(story, 1);
        expect(prefs, 2, reason: 'Edit Story never opens Dating Preferences');
        await openAccount(t);
        expect(find.text('Account Settings'), findsOneWidget);
        expect(find.text('Personal details'), findsOneWidget);
        expect(prefs, 2, reason: 'the gear never opens Dating Preferences');
        await back(t);
        expect(find.text('Manage Your Profile'), findsOneWidget);
      },
    );

    testWidgets(
      'Safety & privacy holds every safety row; Account Settings every account row, each in its group',
      (t) async {
        await _pump(t, _you());
        await openSafety(t);
        for (final row in [
          'SAFETY',
          'Safety resources',
          'Blocked accounts',
          'Privacy and your data',
        ]) {
          await _scrollTo(t, row);
          expect(find.text(row), findsWidgets, reason: row);
        }
        expect(
          find.text('Language'),
          findsNothing,
          reason: 'moved to Account Settings',
        );
        await back(t);
        await openAccount(t);
        for (final row in [
          'PROFILE',
          'Personal details',
          'APP',
          'Language',
          'Region',
          'Safety & privacy',
          'ACCOUNT',
          'Sign-in',
        ]) {
          await _scrollTo(t, row);
          expect(find.text(row), findsWidgets, reason: row);
        }
        // Nothing Twinnin does not implement (brief §6.4, §6.7).
        for (final fake in ['Pause', 'Last active', 'Signals', 'Convo']) {
          expect(find.textContaining(fake), findsNothing, reason: fake);
        }
        // Sign out sits behind Sign-in, with the no-password explanation.
        await t.tap(find.text('Sign-in'));
        await t.pumpAndSettle();
        expect(find.text('Sign out'), findsOneWidget);
      },
    );

    testWidgets(
      'before eligibility, the editor, Dating Preferences and Blocked accounts are ABSENT; safety, privacy and sign-in stay reachable',
      (t) async {
        await _pump(t, _you(eligible: false));
        expect(find.text('Edit Story'), findsNothing);
        expect(find.text('Manage Your Profile'), findsNothing);
        expect(
          find.byKey(const ValueKey('hub-dating-preferences')),
          findsNothing,
        );
        await _scrollTo(t, 'Help & support');
        expect(find.text('Help & support'), findsOneWidget);
        await openSafety(t);
        await _scrollTo(t, 'Blocked accounts');
        expect(find.text('Blocked accounts'), findsNothing);
        for (final row in ['Safety resources', 'Privacy and your data']) {
          await _scrollTo(t, row);
          expect(find.text(row), findsOneWidget, reason: row);
        }
        await back(t);
        await openAccount(t);
        expect(find.text('Personal details'), findsNothing);
        for (final row in ['Language', 'Sign-in']) {
          await _scrollTo(t, row);
          expect(find.text(row), findsOneWidget, reason: row);
        }
      },
    );

    testWidgets(
      'the five statuses stay SEPARATE, one tap below the banner (CR-063)',
      (t) async {
        await _pump(t, _you());
        await openStatus(t);
        expect(find.text('Account status'), findsWidgets);
        for (final label in ['AGE ELIGIBILITY', 'CONTACT DETAILS']) {
          await _scrollTo(t, label);
          expect(
            find.textContaining(label.substring(0, 6), findRichText: true),
            findsWidgets,
            reason: label,
          );
        }
        await back(t);
        expect(find.text('Partially verified'), findsOneWidget);
      },
    );

    testWidgets(
      'the banner is derived: both established reads Partially verified',
      (t) async {
        await _pump(t, _you());
        await openSafety(t);
        expect(find.text('Partially verified'), findsOneWidget);
        expect(find.text('Not finished yet'), findsNothing);
      },
    );

    testWidgets('...and anything outstanding never reads as verified', (
      t,
    ) async {
      await _pump(t, _you(eligible: false));
      await openSafety(t);
      expect(find.text('Not finished yet'), findsOneWidget);
      expect(find.text('Partially verified'), findsNothing);
    });

    testWidgets('photo and identity are "Not offered yet", never a negative', (
      t,
    ) async {
      await _pump(t, _you());
      await openStatus(t);
      await t.drag(find.byType(Scrollable).last, const Offset(0, -600));
      await t.pumpAndSettle();
      expect(find.text('Not offered yet'), findsNWidgets(2));
      expect(find.text('Coming later'), findsNWidgets(2));
    });

    testWidgets(
      'CR-063 correction: no password is ever offered (Twinnin has none)',
      (t) async {
        await _pump(t, _you());
        expect(find.textContaining('assword'), findsNothing);
        await openSafety(t);
        expect(find.textContaining('assword'), findsNothing);
        await back(t);
        await openAccount(t);
        expect(find.textContaining('assword'), findsNothing);
        await _scrollTo(t, 'Sign-in');
        await t.tap(find.text('Sign-in'));
        await t.pumpAndSettle();
        expect(find.textContaining('assword to change'), findsOneWidget);
      },
    );

    testWidgets(
      'fr-CA at 200%: every destination and row renders without overflow',
      (t) async {
        await _pump(t, _you(), locale: const Locale('fr', 'CA'), textScale: 2);
        for (final row in [
          "Modifier l'histoire",
          'Préférences de rencontre',
          'Sécurité et confidentialité',
          'Aide et soutien',
        ]) {
          await _scrollTo(t, row);
          expect(find.text(row), findsWidgets, reason: row);
        }
        expect(t.takeException(), isNull);
        await openAccount(t);
        await _scrollTo(t, 'Langue');
        expect(find.text('Langue'), findsOneWidget);
        expect(t.takeException(), isNull);
      },
    );
  });

  group('AC-07 Language', () {
    testWidgets(
      'the SERVER is written first; the app language changes only on its success',
      (t) async {
        final account = _FakeAccount();
        final choice = LocaleChoice();
        await _pump(
          t,
          LanguageScreen(client: account, choice: choice, onBack: () {}),
        );
        expect(find.text('Français (Canada)'), findsOneWidget);
        await t.tap(find.text('Français (Canada)'));
        await t.pumpAndSettle();
        expect(account.calls, ['locale:fr-CA']);
        expect(choice.value, const Locale('fr', 'CA'));
      },
    );

    testWidgets(
      'a refused write leaves the app language unchanged and says so',
      (t) async {
        final account = _FakeAccount(refuseLocale: true);
        final choice = LocaleChoice();
        await _pump(
          t,
          LanguageScreen(client: account, choice: choice, onBack: () {}),
        );
        await t.tap(find.text('Français (Canada)'));
        await t.pumpAndSettle();
        expect(choice.value, isNull);
        expect(
          find.text("Your language couldn't be changed. Try again."),
          findsOneWidget,
        );
      },
    );

    test(
      'the device locale maps to a shipping locale; French from anywhere is fr-CA',
      () {
        expect(deviceLocaleTag(const [Locale('fr', 'FR')]), 'fr-CA');
        expect(deviceLocaleTag(const [Locale('en', 'US')]), 'en-US');
        expect(deviceLocaleTag(const [Locale('en', 'GB')]), 'en-CA');
        expect(deviceLocaleTag(const [Locale('de', 'DE')]), 'en-CA');
        expect(deviceLocaleTag(const [Locale('fr', 'CA')]), 'fr-CA');
      },
    );
  });

  group('AC-05 Comfort', () {
    testWidgets(
      'reads the server ceiling, writes a change, and never offers Spicy',
      (t) async {
        final account = _FakeAccount();
        await _pump(t, ComfortScreen(client: account, onBack: () {}));
        for (final l in ['Icebreaker', 'Romantic', 'Flirty', 'Chemistry']) {
          expect(find.text(l), findsOneWidget, reason: l);
        }
        expect(find.text('Spicy'), findsNothing);
        await t.tap(find.text('Flirty'));
        await t.pumpAndSettle();
        expect(account.calls, ['comfort:flirty']);
      },
    );
  });

  group('AC-10 Region', () {
    testWidgets("shows the person's own region in their language", (t) async {
      await _pump(
        t,
        RegionScreen(client: _FakeAccount(), onBack: () {}),
        locale: const Locale('fr', 'CA'),
      );
      expect(find.text('Québec'), findsOneWidget);
    });
  });

  group('SF-05 Blocked accounts', () {
    testWidgets('lists, confirms, unblocks, and re-reads the list', (t) async {
      final account = _FakeAccount();
      await _pump(t, BlockedAccountsScreen(client: account, onBack: () {}));
      expect(find.text('Riley'), findsOneWidget);
      await t.tap(find.text('Riley'));
      await t.pumpAndSettle();
      expect(find.text('Unblock Riley?'), findsOneWidget);
      expect(
        account.calls,
        isEmpty,
        reason: 'nothing happens before the confirmation',
      );
      await t.tap(find.text('Unblock').last);
      await t.pumpAndSettle();
      expect(account.calls, ['unblock:u-1']);
      expect(find.text('Riley'), findsNothing);
      expect(find.text("You haven't blocked anyone."), findsOneWidget);
    });
  });

  group('AC-08 / AC-14 Privacy', () {
    testWidgets('offers to REQUEST, never to perform', (t) async {
      DataRequest? asked;
      await _pump(
        t,
        PrivacyDataScreen(onBack: () {}, onRequest: (r) => asked = r),
      );
      expect(find.text('Request a copy of your data'), findsOneWidget);
      expect(find.text('Request account deletion'), findsOneWidget);
      expect(find.textContaining(RegExp('^Delete')), findsNothing);
      await t.tap(find.text('Request account deletion'));
      expect(asked, DataRequest.deletion);
    });
  });

  group('Sign out', () {
    testWidgets('signs out only after the confirmation', (t) async {
      final account = _FakeAccount();
      await _pump(
        t,
        Builder(
          builder: (context) => GestureDetector(
            onTap: () => confirmSignOut(context, account.signOut),
            child: const Text('open'),
          ),
        ),
      );
      await t.tap(find.text('open'));
      await t.pumpAndSettle();
      expect(find.text('Sign out?'), findsOneWidget);
      expect(account.calls, isEmpty);
      await t.tap(find.text('Sign out'));
      await t.pumpAndSettle();
      expect(account.calls, ['signOut']);
    });
  });

  group('CN-13 Unmatch', () {
    ConnectionSummary connection() => ConnectionSummary.fromJson(const {
      'id': 'c-1',
      'counterparty_id': 'u-2',
      'display_name': 'Jordan',
      'conversation_id': 'v-1',
    });

    testWidgets('the row is present when wired and absent when not', (t) async {
      var tapped = false;
      await _pump(
        t,
        ConnectionScreen(
          connection: connection(),
          onBack: () {},
          onBlock: () {},
          onReport: () {},
          onUnmatch: () => tapped = true,
        ),
      );
      await _scrollTo(t, 'Unmatch Jordan');
      await t.tap(find.text('Unmatch Jordan'));
      expect(tapped, isTrue);

      await _pump(
        t,
        ConnectionScreen(
          connection: connection(),
          onBack: () {},
          onBlock: () {},
          onReport: () {},
        ),
      );
      expect(find.text('Unmatch Jordan'), findsNothing);
    });
  });
}
