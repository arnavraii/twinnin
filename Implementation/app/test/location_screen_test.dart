/// CR-065 location step (owner's brief, 2026-11-28): `JurisdictionScreen` is ONE screen with two DEPENDENT selections,
/// country then province/territory or state, replacing the Screen 2 country step and the separate places step.
/// (Replaces `country_screen_test.dart`, whose two-step flow no longer exists — rule 58.)
///
///   * NOTHING IS PRESELECTED; the place field is DISABLED until a country is chosen; Continue is disabled until BOTH
///     are valid, and only Continue sends the code — the SAME catalogue code as before;
///   * BOTH PATHS: Canada lists 13 provinces and territories, the United States its states, each from the catalogue;
///   * CHANGING THE COUNTRY CLEARS the place; re-choosing the same country keeps it;
///   * the list SEARCHES, ignoring case and accents; the list's back (control or system gesture) changes nothing;
///   * RESTORATION only from the person's own earlier choice; an unknown value preselects nothing;
///   * KEYBOARD: Tab reaches the fields, Enter opens them; screen readers hear label + value, disabled and selected;
///   * fr-CA and en-CA at 200% text on a small phone: no overflow; fields, rows and Continue at least 48 dp.
library;

// Rule 58, CR-076 (Chemistry Theatre, owner 2026-12-05): copy renamed — the main photo is the "Opening scene"
// ("Set as opening scene"), and the country step's kicker is "Before we begin". The behaviour asserted is unchanged.
import 'dart:ui' show Tristate;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart' show SemanticsData;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twinnin/design/theme.dart';
import 'package:twinnin/features/onboarding/jurisdiction_screen.dart';
import 'package:twinnin/l10n/app_localizations.dart';

Future<void> _pump(
  WidgetTester t,
  Widget child, {
  Locale locale = const Locale('en', 'CA'),
  double scale = 1,
  Size size = const Size(390, 844),
}) async {
  t.view.physicalSize = size * 3;
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(
      key: UniqueKey(),
      theme: TwinninTheme.of(Brightness.light),
      locale: locale,
      localizationsDelegates: L10n.localizationsDelegates,
      supportedLocales: L10n.supportedLocales,
      builder: (c, w) => MediaQuery(
        data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(scale)),
        child: w!,
      ),
      home: child,
    ),
  );
  await t.pumpAndSettle();
}

SemanticsData _sem(WidgetTester t, String label) =>
    t.getSemantics(find.bySemanticsLabel(label)).getSemanticsData();

bool _enabled(WidgetTester t, String label) =>
    _sem(t, label).flagsCollection.isEnabled == Tristate.isTrue;

bool _continueEnabled(WidgetTester t) => _enabled(t, 'Continue');

/// The picker's list (the search line's EditableText carries a Scrollable of its own).
Finder get _list => find.descendant(
  of: find.byType(ListView),
  matching: find.byType(Scrollable),
);

Future<void> _choose(WidgetTester t, String field, String option) async {
  await t.tap(find.text(field));
  await t.pumpAndSettle();
  await t.scrollUntilVisible(find.text(option), 300, scrollable: _list);
  await t.tap(find.text(option));
  await t.pumpAndSettle();
}

void main() {
  testWidgets('the copy is on screen, and NOTHING is preselected', (t) async {
    await _pump(t, JurisdictionScreen(onChoose: (_) {}));
    for (final s in [
      'BEFORE WE BEGIN',
      'Where do you live?',
      'Your location helps us apply the right age requirements, safety resources and local rules.',
      'Country',
      'Select country',
      'Province / State',
      'Choose a country first',
      'Continue',
    ]) {
      expect(find.text(s), findsOneWidget, reason: s);
    }
    expect(_sem(t, 'Country').value, 'Select country');
  });

  testWidgets(
    'the place field is DISABLED until a country is chosen; Continue until BOTH are',
    (t) async {
      String? sent;
      await _pump(t, JurisdictionScreen(onChoose: (c) => sent = c));
      expect(_enabled(t, 'Province / State'), isFalse);
      expect(_continueEnabled(t), isFalse);
      await t.tap(find.text('Choose a country first'));
      await t.pumpAndSettle();
      expect(find.text('Ontario'), findsNothing, reason: 'no list opens');
      await t.tap(find.text('Continue'));
      expect(sent, isNull);

      await _choose(t, 'Select country', 'Canada');
      expect(_enabled(t, 'Province or territory'), isTrue);
      expect(find.text('Select province or territory'), findsOneWidget);
      expect(
        _continueEnabled(t),
        isFalse,
        reason: 'a country alone is not valid',
      );
      await t.tap(find.text('Continue'));
      expect(sent, isNull);
    },
  );

  testWidgets(
    'CANADA path: 13 provinces and territories from the catalogue; Continue sends the code',
    (t) async {
      String? sent;
      await _pump(t, JurisdictionScreen(onChoose: (c) => sent = c));
      await _choose(t, 'Select country', 'Canada');
      await t.tap(find.text('Select province or territory'));
      await t.pumpAndSettle();
      expect(
        find.text('Province or territory'),
        findsOneWidget,
        reason: 'list title',
      );
      for (final p in canadianPlaces) {
        await t.scrollUntilVisible(find.text(p.name), 200, scrollable: _list);
        expect(find.text(p.name), findsOneWidget, reason: p.name);
      }
      expect(find.text('New York'), findsNothing);
      await t.tap(find.text('Yukon'));
      await t.pumpAndSettle();
      expect(sent, isNull, reason: 'choosing is not sending');
      expect(_sem(t, 'Province or territory').value, 'Yukon');
      expect(_continueEnabled(t), isTrue);
      await t.tap(find.text('Continue'));
      expect(sent, 'CA-YT');
    },
  );

  testWidgets('UNITED STATES path: the states; Continue sends the code', (
    t,
  ) async {
    String? sent;
    await _pump(t, JurisdictionScreen(onChoose: (c) => sent = c));
    await _choose(t, 'Select country', 'United States');
    expect(find.text('Select state'), findsOneWidget);
    await t.tap(find.text('Select state'));
    await t.pumpAndSettle();
    expect(find.text('Ontario'), findsNothing);
    await t.scrollUntilVisible(find.text('Wyoming'), 300, scrollable: _list);
    expect(
      find.text('Wyoming'),
      findsOneWidget,
      reason: 'the last state is reachable',
    );
    await t.tap(find.text('Wyoming'));
    await t.pumpAndSettle();
    await t.tap(find.text('Continue'));
    expect(sent, 'US-WY');
  });

  testWidgets(
    'CHANGING THE COUNTRY clears the place; re-choosing the SAME country keeps it',
    (t) async {
      String? sent;
      await _pump(t, JurisdictionScreen(onChoose: (c) => sent = c));
      await _choose(t, 'Select country', 'Canada');
      await _choose(t, 'Select province or territory', 'Ontario');
      expect(_continueEnabled(t), isTrue);

      await _choose(t, 'Canada', 'Canada');
      expect(
        find.text('Ontario'),
        findsOneWidget,
        reason: 'same country: kept',
      );

      await _choose(t, 'Canada', 'United States');
      expect(find.text('Ontario'), findsNothing);
      expect(find.text('Select state'), findsOneWidget);
      expect(_continueEnabled(t), isFalse);
      await t.tap(find.text('Continue'));
      expect(sent, isNull, reason: 'a cleared place can never be sent');
    },
  );

  testWidgets('the list SEARCHES, ignoring case and accents', (t) async {
    await _pump(
      t,
      JurisdictionScreen(onChoose: (_) {}),
      locale: const Locale('fr', 'CA'),
    );
    await _choose(t, 'Choisir un pays', 'Canada');
    await t.tap(find.text('Choisir une province ou un territoire'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(EditableText), 'quebec');
    await t.pumpAndSettle();
    expect(find.text('Québec'), findsOneWidget);
    expect(find.text('Ontario'), findsNothing);
    await t.enterText(find.byType(EditableText), 'ÎLE');
    await t.pumpAndSettle();
    expect(find.text('Île-du-Prince-Édouard'), findsOneWidget);
    await t.enterText(find.byType(EditableText), 'zzz');
    await t.pumpAndSettle();
    expect(find.text('Aucun résultat'), findsOneWidget);
  });

  testWidgets('the US list searches too, and only the country has no search', (
    t,
  ) async {
    await _pump(t, JurisdictionScreen(onChoose: (_) {}));
    await t.tap(find.text('Select country'));
    await t.pumpAndSettle();
    expect(
      find.byType(EditableText),
      findsNothing,
      reason: 'two options need no search',
    );
    await t.tap(find.text('United States'));
    await t.pumpAndSettle();
    await t.tap(find.text('Select state'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(EditableText), 'new');
    await t.pumpAndSettle();
    for (final s in ['New Hampshire', 'New Jersey', 'New Mexico', 'New York']) {
      expect(find.text(s), findsOneWidget, reason: s);
    }
    expect(find.text('Texas'), findsNothing);
  });

  testWidgets(
    'BACK on a list (control or SYSTEM gesture) closes it and changes nothing',
    (t) async {
      await _pump(t, JurisdictionScreen(onChoose: (_) {}));
      await _choose(t, 'Select country', 'Canada');
      await _choose(t, 'Select province or territory', 'Quebec');

      await t.tap(find.text('Quebec'));
      await t.pumpAndSettle();
      await t.tap(find.bySemanticsLabel('Back'));
      await t.pumpAndSettle();
      expect(find.text('Where do you live?'), findsOneWidget);
      expect(_sem(t, 'Province or territory').value, 'Quebec');

      await t.tap(find.text('Canada'));
      await t.pumpAndSettle();
      await t.binding.handlePopRoute(); // the Android system back
      await t.pumpAndSettle();
      expect(find.text('Where do you live?'), findsOneWidget);
      expect(_sem(t, 'Country').value, 'Canada');
      expect(_sem(t, 'Province or territory').value, 'Quebec');
    },
  );

  testWidgets('BACK on the screen calls onBack (to Welcome)', (t) async {
    var back = 0;
    await _pump(t, JurisdictionScreen(onChoose: (_) {}, onBack: () => back++));
    await t.tap(find.bySemanticsLabel('Back'));
    expect(back, 1);
  });

  testWidgets(
    'RESTORATION: the person\'s own earlier choice restores BOTH selections',
    (t) async {
      String? sent;
      await _pump(
        t,
        JurisdictionScreen(onChoose: (c) => sent = c, restoredPlace: 'Quebec'),
      );
      expect(_sem(t, 'Country').value, 'Canada');
      expect(_sem(t, 'Province or territory').value, 'Quebec');
      await t.tap(find.text('Continue'));
      expect(sent, 'CA-QC');

      await _pump(
        t,
        JurisdictionScreen(onChoose: (_) {}, restoredPlace: 'US-TX'),
      );
      expect(_sem(t, 'Country').value, 'United States');
      expect(_sem(t, 'State').value, 'Texas');
    },
  );

  testWidgets('an INVALID restored value preselects nothing', (t) async {
    for (final bad in ['Atlantis', 'CA', 'US-ZZ', '']) {
      await _pump(t, JurisdictionScreen(onChoose: (_) {}, restoredPlace: bad));
      expect(_sem(t, 'Country').value, 'Select country', reason: bad);
      expect(_enabled(t, 'Province / State'), isFalse, reason: bad);
      expect(_continueEnabled(t), isFalse, reason: bad);
    }
  });

  testWidgets('a closed place is stated plainly, with the choice restored', (
    t,
  ) async {
    await _pump(
      t,
      JurisdictionScreen(
        onChoose: (_) {},
        closedPlace: 'Yukon',
        restoredPlace: 'Yukon',
      ),
    );
    expect(find.textContaining('not open in Yukon'), findsOneWidget);
    expect(_sem(t, 'Province or territory').value, 'Yukon');
  });

  testWidgets('busy: nothing can be opened or sent', (t) async {
    String? sent;
    await _pump(
      t,
      JurisdictionScreen(
        onChoose: (c) => sent = c,
        busy: true,
        restoredPlace: 'Ontario',
      ),
    );
    expect(_enabled(t, 'Country'), isFalse);
    expect(_continueEnabled(t), isFalse);
    await t.tap(find.text('Continue'));
    expect(sent, isNull);
  });

  testWidgets('KEYBOARD: Tab reaches the country field and Enter opens it', (
    t,
  ) async {
    await _pump(t, JurisdictionScreen(onChoose: (_) {}));
    // Back is first in order, then the country field.
    await t.sendKeyEvent(LogicalKeyboardKey.tab);
    await t.sendKeyEvent(LogicalKeyboardKey.tab);
    await t.pump();
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    await t.pumpAndSettle();
    expect(
      find.text('United States'),
      findsOneWidget,
      reason: 'the list opened',
    );
    expect(find.text('Where do you live?'), findsNothing);
  });

  for (final (name, locale, country, place) in [
    (
      'en-CA',
      const Locale('en', 'CA'),
      'Select country',
      'Choose a country first',
    ),
    (
      'fr-CA',
      const Locale('fr', 'CA'),
      'Choisir un pays',
      'Choisissez d’abord un pays',
    ),
  ]) {
    testWidgets(
      '$name, small phone, 200% text: no overflow; fields, rows and Continue >= 48 dp',
      (t) async {
        await _pump(
          t,
          JurisdictionScreen(onChoose: (_) {}),
          locale: locale,
          scale: 2,
          size: const Size(320, 568),
        );
        expect(t.takeException(), isNull);
        for (final label in [country, place]) {
          await t.ensureVisible(find.text(label));
          final field = find
              .ancestor(
                of: find.text(label),
                matching: find.byType(GestureDetector),
              )
              .first;
          expect(
            t.getSize(field).height,
            greaterThanOrEqualTo(48),
            reason: label,
          );
        }
        final cont = locale.languageCode == 'fr' ? 'Continuer' : 'Continue';
        final button = find
            .ancestor(
              of: find.text(cont),
              matching: find.byType(GestureDetector),
            )
            .first;
        expect(t.getSize(button).height, greaterThanOrEqualTo(48));

        // The list too, at 200%: opened, scrolled to the end, no overflow.
        await t.tap(find.text(country));
        await t.pumpAndSettle();
        await t.tap(find.text('Canada'));
        await t.pumpAndSettle();
        await t.tap(
          find.text(
            locale.languageCode == 'fr'
                ? 'Choisir une province ou un territoire'
                : 'Select province or territory',
          ),
        );
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
        await t.scrollUntilVisible(find.text('Yukon'), 300, scrollable: _list);
        final row = find
            .ancestor(
              of: find.text('Yukon'),
              matching: find.byType(GestureDetector),
            )
            .first;
        expect(t.getSize(row).height, greaterThanOrEqualTo(48));
        expect(t.takeException(), isNull);
      },
    );
  }
}
