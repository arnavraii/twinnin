/// PROFILE EXPERIENCE REDESIGN (2026-12-10): the Profile Dashboard, Dating Preferences and Account Settings.
///
///   * the identity area shows ONLY real, stored content: the name, the Spark Line exactly as stored (or an invitation
///     to add one), the photo or a placeholder — never a verified badge, a metric or an invented trait;
///   * the photo's pencil opens EDIT STORY (and the header re-reads afterwards, so an edit shows at once);
///   * Dating Preferences shows STORED values, says plainly when a value could not be read, and offers nothing Twinnin
///     does not implement (no flexible switch, no subscriber-only filter, no sensitive attribute as a filter);
///   * every new screen lays out at 320×568, at 200 % text and on a tablet with no overflow, with 48 dp targets.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twinnin/design/theme.dart';
import 'package:twinnin/domain/account.dart';
import 'package:twinnin/domain/discovery.dart';
import 'package:twinnin/domain/eligibility.dart';
import 'package:twinnin/domain/profile.dart';
import 'package:twinnin/domain/result.dart';
import 'package:twinnin/features/account/dating_preferences_screen.dart';
import 'package:twinnin/features/account/verification_status_screen.dart';
import 'package:twinnin/features/account/you_header.dart';
import 'package:twinnin/l10n/app_localizations.dart';

const _eligible = EligibilityStatus(
  ageEligibility: AgeEligibilityState.eligible,
  accountVerified: true,
  photoVerification: Capability.unavailable('not_implemented_in_mvp'),
  identityVerification: Capability.unavailable('not_implemented_in_mvp'),
);

Future<void> _pump(
  WidgetTester t,
  Widget child, {
  Size size = const Size(412, 915),
  double textScale = 1,
  Locale locale = const Locale('en', 'CA'),
}) async {
  t.view.physicalSize = size * 3;
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(
      key: UniqueKey(),
      theme: TwinninTheme.of(Brightness.dark),
      locale: locale,
      localizationsDelegates: L10n.localizationsDelegates,
      supportedLocales: L10n.supportedLocales,
      builder: (context, c) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(textScale)),
        child: c!,
      ),
      home: child,
    ),
  );
  await t.pumpAndSettle();
}

AccountSettings _settings({String? bio = 'A long trail, then a patio.'}) =>
    AccountSettings(
      locale: 'en-CA',
      comfort: ComfortLevel.icebreaker,
      jurisdictionCode: 'CA-ON',
      jurisdictionNameEn: 'Ontario',
      jurisdictionNameFr: 'Ontario',
      releaseState: 'dev',
      profile: OwnProfile(displayName: 'Eli', bio: bio),
    );

YouProfileHeader _header({
  String? bio = 'A long trail, then a patio.',
  Future<void> Function()? onEdit,
  void Function()? onLoad,
}) => YouProfileHeader(
  loadSettings: () async {
    onLoad?.call();
    return Result.ok(_settings(bio: bio));
  },
  loadPhotos: () async => const Result.ok(<ProfilePhoto>[]),
  onEdit: onEdit,
);

VerificationStatusScreen _dashboard({
  Widget? header,
  VoidCallback? onEditStory,
  VoidCallback? onDatingPreferences,
}) {
  void noop() {}
  return VerificationStatusScreen(
    status: _eligible,
    header: header ?? _header(onEdit: () async {}),
    onEditStory: onEditStory ?? noop,
    onDatingPreferences: onDatingPreferences ?? noop,
    onPersonalDetails: noop,
    onMembership: noop,
    onNotifications: noop,
    onLanguage: noop,
    languageLabel: 'English (Canada)',
    onRegion: noop,
    onBlocked: noop,
    onSafetyResources: noop,
    onPrivacy: noop,
    onSignOut: noop,
    onHelp: noop,
  );
}

DatingPreferencesScreen _prefs({
  List<String>? interestedIn = const ['women'],
  DiscoveryPreferences? preferences = const DiscoveryPreferences(
    ageMin: 25,
    ageMax: 42,
    maxDistanceKm: 50,
  ),
  ComfortLevel? comfort = ComfortLevel.romantic,
  VoidCallback? onInterestedIn,
  VoidCallback? onAgeDistance,
  VoidCallback? onComfort,
}) => DatingPreferencesScreen(
  onBack: () {},
  interestedIn: interestedIn,
  preferences: preferences,
  comfort: comfort,
  onInterestedIn: onInterestedIn ?? () {},
  onAgeDistance: onAgeDistance ?? () {},
  onComfort: onComfort ?? () {},
);

AccountSettingsScreen _account() {
  void noop() {}
  return AccountSettingsScreen(
    onBack: noop,
    onPersonalDetails: noop,
    onNotifications: noop,
    onLanguage: noop,
    languageLabel: 'English (Canada)',
    onRegion: noop,
    onSafetyPrivacy: noop,
    onSignOut: noop,
  );
}

void main() {
  group('the identity area', () {
    testWidgets(
      'the name and the Spark Line EXACTLY as stored; no badge, no metric',
      (t) async {
        await _pump(t, _dashboard());
        expect(find.text('Eli'), findsOneWidget);
        expect(find.text('A long trail, then a patio.'), findsOneWidget);
        expect(find.byKey(const ValueKey('hub-spark-invite')), findsNothing);
        for (final fake in ['Verified', 'Chemistry', 'Signals', 'Matches']) {
          expect(find.textContaining(fake), findsNothing, reason: fake);
        }
        expect(find.byIcon(Icons.verified), findsNothing);
      },
    );

    testWidgets('no Spark Line: a small invitation, never a generated line', (
      t,
    ) async {
      var edits = 0;
      await _pump(
        t,
        _dashboard(header: _header(bio: null, onEdit: () async => edits++)),
      );
      expect(find.text('Add your Spark Line'), findsOneWidget);
      await t.tap(find.byKey(const ValueKey('hub-spark-invite')));
      await t.pumpAndSettle();
      expect(edits, 1, reason: 'the invitation opens Edit Story');
    });

    testWidgets(
      'the pencil opens EDIT STORY, and the header re-reads when it returns',
      (t) async {
        var edits = 0;
        var loads = 0;
        await _pump(
          t,
          _dashboard(
            header: _header(onEdit: () async => edits++, onLoad: () => loads++),
          ),
        );
        expect(loads, 1);
        // The pencil says what it opens (and, with no photo, that one can be added); the card says it too.
        expect(
          find.bySemanticsLabel(RegExp(r'^Edit Story\. Add a photo')),
          findsOneWidget,
        );
        await t.tap(find.byKey(const ValueKey('hub-avatar-edit')));
        await t.pumpAndSettle();
        expect(edits, 1);
        expect(loads, 2, reason: 'an edit shows at once');
      },
    );

    testWidgets(
      'no photo: the placeholder (never a fabricated photo), and the pencil says so',
      (t) async {
        await _pump(t, _dashboard());
        expect(
          find
              .byType(Image)
              .evaluate()
              .where((e) => (e.widget as Image).image is NetworkImage),
          isEmpty,
        );
        expect(find.text('E'), findsOneWidget, reason: 'the initial stands in');
        expect(
          find.bySemanticsLabel(RegExp(r'^Edit Story\. Add a photo')),
          findsOneWidget,
        );
      },
    );

    testWidgets('POSITIVE CONTROL: not eligible — no pencil, nothing to edit', (
      t,
    ) async {
      await _pump(t, _dashboard(header: _header(onEdit: null)));
      expect(find.byKey(const ValueKey('hub-avatar-edit')), findsNothing);
      expect(find.text('Eli'), findsOneWidget);
    });
  });

  group('Dating Preferences', () {
    testWidgets('every row shows the STORED value', (t) async {
      await _pump(t, _prefs());
      expect(find.text('Dating Preferences'), findsOneWidget);
      expect(find.text('Find your kind of connection'), findsOneWidget);
      expect(find.textContaining('Women'), findsOneWidget);
      expect(find.textContaining('25 – 42'), findsOneWidget);
      expect(find.textContaining('50 km'), findsOneWidget);
      expect(find.textContaining('Your distance is shown'), findsOneWidget);
      expect(find.textContaining('Romantic'), findsOneWidget);
    });

    testWidgets('no "Interested in" chosen reads Everyone', (t) async {
      await _pump(t, _prefs(interestedIn: const []));
      expect(find.textContaining('Everyone'), findsOneWidget);
    });

    testWidgets(
      'a value the server did not give is NEVER guessed: "Couldn\'t load"',
      (t) async {
        await _pump(
          t,
          _prefs(interestedIn: null, preferences: null, comfort: null),
        );
        expect(find.textContaining("Couldn't load"), findsNWidgets(5));
        expect(find.textContaining('18 – 99'), findsNothing);
        expect(find.textContaining('25 km'), findsNothing);
      },
    );

    testWidgets('each row opens its EXISTING editor', (t) async {
      var interested = 0;
      var ageDistance = 0;
      var comfort = 0;
      await _pump(
        t,
        _prefs(
          onInterestedIn: () => interested++,
          onAgeDistance: () => ageDistance++,
          onComfort: () => comfort++,
        ),
      );
      await t.tap(find.text('Interested in'));
      await t.tap(find.text('Age range'));
      await t.tap(find.text('Maximum distance'));
      await t.tap(find.text('Hide my distance'));
      await t.tap(find.text('Comfort level'));
      expect([interested, ageDistance, comfort], [1, 3, 1]);
    });

    testWidgets('nothing Twinnin does not implement', (t) async {
      await _pump(t, _prefs());
      for (final fake in [
        'Flexible',
        'Upgrade',
        'Subscriber',
        'Ethnicity',
        'Religion',
        'Politics',
      ]) {
        expect(find.textContaining(fake), findsNothing, reason: fake);
      }
    });
  });

  group('layout: small, large text, tablet — no overflow, 48 dp targets', () {
    final screens = <String, Widget Function()>{
      'dashboard': _dashboard,
      'dating preferences': _prefs,
      'account settings': _account,
    };
    final cases = <String, (Size, double)>{
      '320x568': (const Size(320, 568), 1),
      '320x568 at 200%': (const Size(320, 568), 2),
      '412x915 at 130%': (const Size(412, 915), 1.3),
      'tablet 820x1180': (const Size(820, 1180), 1),
    };
    for (final s in screens.entries) {
      for (final c in cases.entries) {
        testWidgets('${s.key} — ${c.key}', (t) async {
          await _pump(t, s.value(), size: c.value.$1, textScale: c.value.$2);
          // Scroll the whole list through so every row is laid out.
          for (var i = 0; i < 12; i++) {
            await t.drag(find.byType(Scrollable).first, const Offset(0, -300));
            await t.pumpAndSettle();
          }
          expect(t.takeException(), isNull);
        });
      }
    }

    testWidgets('fr-CA at 200% on a small phone: the dashboard holds', (
      t,
    ) async {
      await _pump(
        t,
        _dashboard(),
        size: const Size(320, 568),
        textScale: 2,
        locale: const Locale('fr', 'CA'),
      );
      expect(t.takeException(), isNull);
      expect(find.text('Gérer votre profil'), findsOneWidget);
    });

    testWidgets('the cards sit side by side on a phone, stacked when narrow', (
      t,
    ) async {
      await _pump(t, _dashboard());
      final story = t.getTopLeft(
        find.byKey(const ValueKey('hub-edit-story-card')),
      );
      final prefs = t.getTopLeft(
        find.byKey(const ValueKey('hub-dating-preferences-card')),
      );
      expect(story.dy, prefs.dy, reason: 'side by side at 412 dp');
      await _pump(t, _dashboard(), size: const Size(320, 568));
      final story2 = t.getTopLeft(
        find.byKey(const ValueKey('hub-edit-story-card')),
      );
      final prefs2 = t.getTopLeft(
        find.byKey(const ValueKey('hub-dating-preferences-card')),
      );
      expect(prefs2.dy, greaterThan(story2.dy), reason: 'stacked at 320 dp');
    });

    for (final s in screens.entries) {
      testWidgets('${s.key}: tap targets and labels', (t) async {
        final handle = t.ensureSemantics();
        await _pump(t, s.value());
        await expectLater(t, meetsGuideline(androidTapTargetGuideline));
        await expectLater(t, meetsGuideline(labeledTapTargetGuideline));
        handle.dispose();
      });
    }
  });
}
