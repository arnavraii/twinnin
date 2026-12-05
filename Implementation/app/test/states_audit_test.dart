/// states_audit_test.dart — the navigation and states audit (product owner, 2026-11-26).
///
/// Found and fixed: Edit profile and Interests did NOTHING on a failed read, and edit profile, interests and dating
/// preferences said nothing when a save was refused. Each now states the failure (announced) beside its control, and
/// a failed read opens a screen with the sentence and a retry.
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twinnin/domain/discovery.dart';
import 'package:twinnin/features/account/account_screens.dart';
import 'package:twinnin/features/discovery/preferences_screen.dart';
import 'package:twinnin/features/onboarding/profile_screen.dart';
import 'package:twinnin/l10n/app_localizations.dart';

Widget _app(Widget child) => MaterialApp(
  locale: const Locale('en', 'CA'),
  localizationsDelegates: L10n.localizationsDelegates,
  supportedLocales: L10n.supportedLocales,
  home: child,
);

const _failed = 'That did not go through. Try again.';

bool _announced(WidgetTester t, String text) => find
    .ancestor(
      of: find.text(text),
      matching: find.byWidgetPredicate(
        (w) => w is Semantics && w.properties.liveRegion == true,
      ),
    )
    .evaluate()
    .isNotEmpty;

void main() {
  testWidgets(
    'edit profile: a refused save is stated and announced, beside Save',
    (t) async {
      await t.pumpWidget(
        _app(
          ProfileScreen(
            failure: _failed,
            onSave:
                ({
                  required displayName,
                  required genderIdentity,
                  bio,
                  selfDescribe,
                }) {},
          ),
        ),
      );
      expect(find.text(_failed), findsOneWidget);
      expect(_announced(t, _failed), isTrue);
      expect(find.text('Save'), findsOneWidget);
    },
  );

  testWidgets('edit profile: no failure line when nothing failed', (t) async {
    await t.pumpWidget(
      _app(
        ProfileScreen(
          onSave:
              ({
                required displayName,
                required genderIdentity,
                bio,
                selfDescribe,
              }) {},
        ),
      ),
    );
    expect(find.text(_failed), findsNothing);
  });

  testWidgets('dating preferences: a refused save is stated and announced', (
    t,
  ) async {
    await t.pumpWidget(
      _app(
        PreferencesScreen(
          initial: const DiscoveryPreferences(),
          failure: _failed,
          onSave: (_) {},
          onBack: () {},
        ),
      ),
    );
    expect(find.text(_failed), findsOneWidget);
    expect(_announced(t, _failed), isTrue);
  });

  testWidgets(
    'a row whose content could not be read says so, with a retry that works',
    (t) async {
      var retried = 0;
      await t.pumpWidget(
        _app(LoadFailedScreen(onBack: () {}, onRetry: () => retried++)),
      );
      expect(
        find.text(
          "This couldn't be loaded. Check your connection and try again.",
        ),
        findsOneWidget,
      );
      await t.tap(find.text('Try again'));
      await t.pump();
      expect(retried, 1);
    },
  );

  test('the You routes never return silently on a failed read', () {
    final src = File('lib/features/account/you_routes.dart').readAsStringSync();
    expect(src, isNot(contains('if (r is! Ok<AccountSettings>) return;')));
    expect(src, isNot(contains('if (catalogue == null) return;')));
    expect('_loadFailed('.allMatches(src).length, greaterThanOrEqualTo(3));
  });
}
