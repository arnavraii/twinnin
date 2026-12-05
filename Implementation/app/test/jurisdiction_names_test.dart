/// M11-D: the jurisdiction picker's names are the APPROVED policy names, in both languages.
///
/// The picker runs before an account exists, so it carries the list itself — and a list in code
/// drifts from the policy table it copies unless something holds them together. This holds them: every
/// place's English and French must equal `policy.jurisdictions` as recorded in the fr-CA review
/// inventory (`l10n/fr-review/inventory.json`, rebuilt from DEV by `tests/l10n/fr_review.py`).
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twinnin/design/theme.dart';
import 'package:twinnin/features/onboarding/jurisdiction_screen.dart';
import 'package:twinnin/l10n/app_localizations.dart';

void main() {
  final items =
      (jsonDecode(File('../l10n/fr-review/inventory.json').readAsStringSync())
              as Map<String, dynamic>)['items']
          as List<dynamic>;
  final policy = {
    for (final i in items.cast<Map<String, dynamic>>())
      if ((i['id'] as String).startsWith('jurisdiction:'))
        (i['id'] as String).substring('jurisdiction:'.length): i,
  };

  test('every place matches the approved policy names, English and French', () {
    final places = [...canadianPlaces, ...unitedStatesPlaces];
    expect(places, isNotEmpty);
    for (final p in places) {
      final row = policy[p.code];
      expect(row, isNotNull, reason: '${p.code} has no policy row');
      expect(p.name, row!['en'], reason: '${p.code} English');
      expect(p.nameFr, row['fr'], reason: '${p.code} French');
    }
  });

  Future<void> pump(WidgetTester t, Locale locale, {String? closed}) async {
    // A tall phone, as profile_building_test uses: the list is lazily built, so rows below the
    // fold of the default 800 x 600 surface would not exist to find.
    t.view.physicalSize = const Size(420, 1400);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        key:
            UniqueKey(), // fresh state per pump: the chosen country must not carry over
        theme: TwinninTheme.of(Brightness.light),
        locale: locale,
        localizationsDelegates: L10n.localizationsDelegates,
        supportedLocales: L10n.supportedLocales,
        home: JurisdictionScreen(onChoose: (_) {}, closedPlace: closed),
      ),
    );
    await t.pumpAndSettle();
  }

  testWidgets('French shows the French names; English shows the English', (
    t,
  ) async {
    // RULE 58: CR-065 location step (2026-11-28) put the country and the province/state on ONE screen as two
    // dependent selections, each opening its own list. These tests open the country list, choose, then open the
    // places list; what they prove about the names is unchanged.
    await pump(t, const Locale('fr', 'CA'));
    await t.tap(find.text('Choisir un pays'));
    await t.pumpAndSettle();
    await t.tap(find.text('Canada'));
    await t.pumpAndSettle();
    await t.tap(find.text('Choisir une province ou un territoire'));
    await t.pumpAndSettle();
    expect(find.text('Colombie-Britannique'), findsOneWidget);
    expect(find.text('British Columbia'), findsNothing);

    await pump(t, const Locale('en', 'CA'));
    await t.tap(find.text('Select country'));
    await t.pumpAndSettle();
    await t.tap(find.text('Canada'));
    await t.pumpAndSettle();
    await t.tap(find.text('Select province or territory'));
    await t.pumpAndSettle();
    expect(
      find.text('British Columbia'),
      findsOneWidget,
      reason: 'positive control',
    );
  });

  testWidgets(
    'the not-open sentence names the place in the reader\'s language',
    (t) async {
      await pump(t, const Locale('fr', 'CA'), closed: 'Prince Edward Island');
      expect(find.textContaining('Île-du-Prince-Édouard'), findsOneWidget);
      expect(find.textContaining('Prince Edward Island'), findsNothing);
    },
  );
}
