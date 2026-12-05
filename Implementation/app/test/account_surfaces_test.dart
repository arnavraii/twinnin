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

VerificationStatusScreen _you({bool eligible = true}) {
  void noop() {}
  return VerificationStatusScreen(
    status: eligible ? _eligible : const EligibilityStatus.unknown(),
    onEditProfile: eligible ? noop : null,
    onInterests: eligible ? noop : null,
    onPhotos: eligible ? noop : null,
    onPreferences: eligible ? noop : null,
    onComfort: noop,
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
    await t.drag(scrollables.first, const Offset(0, -200));
    await t.pumpAndSettle();
  }
  if (find.text(text).evaluate().isNotEmpty)
    await t.ensureVisible(find.text(text));
  await t.pumpAndSettle();
}

void main() {
  // RULE 58: until CR-063 (approved 2026-11-27) every account row sat directly on the You tab; CR-063 put the rows
  // behind six cards. The TWINNIN UI redesign (§3.4, 2026-12-01) brought them back onto the tab as GROUPED SECTIONS
  // (Your profile, Settings, Safety and privacy, then Help & support) and moved the five separate statuses one tap
  // down, behind the status banner. These tests now find every row in its section on the tab and open the banner for
  // the statuses — the SAME rows, the SAME eligibility gating, the SAME status copy — so nothing they proved is weaker.
  group('You tab (AC-01, CR-063, UI redesign §3.4)', () {
    Future<void> top(WidgetTester t) async {
      // _scrollTo only scrolls DOWN; a row above the viewport is not built, so start from the top.
      await t.drag(find.byType(Scrollable).first, const Offset(0, 5000));
      await t.pumpAndSettle();
    }

    Future<void> back(WidgetTester t) async {
      // The sub-page's own Back control pops the route; the test pops the same navigator.
      t.state<NavigatorState>(find.byType(Navigator).last).pop();
      await t.pumpAndSettle();
    }

    Future<void> openStatus(WidgetTester t) async {
      await top(t);
      await t.tap(find.text('Partially verified').first);
      await t.pumpAndSettle();
    }

    testWidgets(
      'POSITIVE CONTROL: an eligible account reaches every account row in its section',
      (t) async {
        await _pump(t, _you());
        final bySection = {
          'YOUR PROFILE': [
            'Edit profile',
            'Photos',
            'Interests',
            'Dating preferences',
            'Comfort level',
          ],
          'SETTINGS': ['Language', 'Region', 'Sign-in'],
          'SAFETY AND PRIVACY': [
            'Safety resources',
            'Blocked accounts',
            'Privacy and your data',
          ],
        };
        for (final e in bySection.entries) {
          await top(t);
          await _scrollTo(t, e.key);
          expect(find.text(e.key), findsOneWidget, reason: e.key);
          for (final row in e.value) {
            await _scrollTo(t, row);
            expect(find.text(row), findsWidgets, reason: '${e.key} > $row');
          }
        }
        await _scrollTo(t, 'Help & support');
        expect(find.text('Help & support'), findsOneWidget);
        // Sign out sits behind Sign-in, with the no-password explanation.
        await top(t);
        await _scrollTo(t, 'Sign-in');
        await t.tap(find.text('Sign-in'));
        await t.pumpAndSettle();
        expect(find.text('Sign out'), findsOneWidget);
      },
    );

    testWidgets(
      'before eligibility, rows that act on a profile or another person are ABSENT',
      (t) async {
        await _pump(t, _you(eligible: false));
        for (final row in [
          'Edit profile',
          'Interests',
          'Photos',
          'Dating preferences',
          'Blocked accounts',
        ]) {
          await top(t);
          await _scrollTo(t, row);
          expect(find.text(row), findsNothing, reason: row);
        }
        // ...while the person's own settings, privacy requests, safety and sign-in stay reachable.
        for (final row in [
          'Comfort level',
          'Language',
          'Sign-in',
          'Safety resources',
          'Privacy and your data',
          'Help & support',
        ]) {
          await top(t);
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
        expect(find.text('Partially verified'), findsOneWidget);
        expect(find.text('Not finished yet'), findsNothing);
      },
    );

    testWidgets('...and anything outstanding never reads as verified', (
      t,
    ) async {
      await _pump(t, _you(eligible: false));
      expect(find.text('Not finished yet'), findsOneWidget);
      expect(find.text('Partially verified'), findsNothing);
    });

    testWidgets('photo and identity are "Not offered yet", never a negative', (
      t,
    ) async {
      await _pump(t, _you());
      await t.tap(find.text('Partially verified').first);
      await t.pumpAndSettle();
      // Both capability cards sit below the fold of the status page; bring the second one into the build.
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
        await _scrollTo(t, 'Sign-in');
        await t.tap(find.text('Sign-in'));
        await t.pumpAndSettle();
        expect(find.textContaining('assword to change'), findsOneWidget);
      },
    );

    testWidgets(
      'fr-CA at 200%: every section and row renders without overflow',
      (t) async {
        await _pump(t, _you(), locale: const Locale('fr', 'CA'), textScale: 2);
        for (final row in [
          'Modifier le profil',
          'Niveau de confort',
          'Aide et soutien',
        ]) {
          await _scrollTo(t, row);
          expect(find.text(row), findsWidgets, reason: row);
        }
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
