/// CR-065 (2026-11-27): Screen 1 — the black-and-gold Welcome screen.
///
///   * NAVIGATION is preserved: "Create an account" is the registration entry, "I already have an account" the sign-in
///     entry — each calls its own callback, and only its own.
///   * THE LEGAL FOOTER is hidden while either destination is missing (owner decision: never ask anyone to agree to
///     documents that do not exist), and — positive control — shown when both exist, each name opening ITS OWN link.
///   * THE LOGO SLOT is empty and draws nothing until the official asset is supplied.
///   * Small screen, fr-CA, 200% text: no overflow; both actions stay at least 48 dp tall.
library;

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twinnin/domain/external_link.dart';
import 'package:twinnin/features/onboarding/welcome_screen.dart';
import 'package:twinnin/l10n/app_localizations.dart';

class _Launcher implements LinkLauncher {
  final opened = <String>[];
  @override
  Future<bool> open(ExternalLink link) async {
    opened.add(link.uri.toString());
    return true;
  }
}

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
      locale: locale,
      supportedLocales: L10n.supportedLocales,
      localizationsDelegates: const [
        L10n.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (c, w) => MediaQuery(
        data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(scale)),
        child: w!,
      ),
      home: child,
    ),
  );
  await t.pumpAndSettle();
}

final _terms = ExternalLink.parse('https://legal.twinnin.invalid/terms')!;
final _privacy = ExternalLink.parse('https://legal.twinnin.invalid/privacy')!;

void main() {
  testWidgets('each action calls ITS OWN entry point', (t) async {
    var created = 0, signedIn = 0;
    await _pump(
      t,
      WelcomeScreen(onContinue: () => created++, onSignIn: () => signedIn++),
    );
    await t.tap(find.text('Create an account'));
    expect((created, signedIn), (1, 0));
    await t.tap(find.text('I already have an account'));
    expect((created, signedIn), (1, 1));
  });

  testWidgets('the content of Screen 1 is on screen, and the old copy is gone', (
    t,
  ) async {
    await _pump(t, WelcomeScreen(onContinue: () {}, onSignIn: () {}));
    for (final s in [
      '18+ Only',
      'Twinnin',
      // Rule 58: the headline changed by owner decision (2026-12-02), "Play. Connect. Feel the Chemistry." ->
      // "Less Swiping." / "More Sparking." as two separately styled lines; the old line must be gone.
      'Less Swiping.',
    ]) {
      expect(find.text(s), findsOneWidget, reason: s);
    }
    // Line 2 is drawn twice by design: the gradient text, and a blurred copy beneath it that is the glow.
    expect(find.text('More Sparking.'), findsNWidgets(2));
    expect(find.text('Play. Connect. Feel the Chemistry.'), findsNothing);
    // Rule 58: CR-069 (owner, 2026-12-02) removed the sub-headline; it must stay gone.
    expect(
      find.text(
        'Meet someone through games, conversations and real connections.',
      ),
      findsNothing,
    );
    expect(find.text('Get started'), findsNothing);
    expect(find.text('PLACEHOLDER — not an M6 deliverable'), findsNothing);
  });

  testWidgets('NO legal footer while the destinations are not configured', (
    t,
  ) async {
    await _pump(t, WelcomeScreen(onContinue: () {}, onSignIn: () {}));
    expect(find.textContaining('By continuing'), findsNothing);
    expect(find.text('Terms of Service'), findsNothing);
  });

  testWidgets('...nor with only ONE of them', (t) async {
    await _pump(
      t,
      WelcomeScreen(onContinue: () {}, onSignIn: () {}, terms: _terms),
    );
    expect(find.text('Terms of Service'), findsNothing);
  });

  testWidgets('POSITIVE CONTROL: with both, each name opens its OWN document', (
    t,
  ) async {
    final launcher = _Launcher();
    await _pump(
      t,
      WelcomeScreen(
        onContinue: () {},
        onSignIn: () {},
        terms: _terms,
        privacy: _privacy,
        launcher: launcher,
      ),
    );
    await t.tap(find.text('Terms of Service'));
    await t.tap(find.text('Privacy Policy'));
    expect(launcher.opened, [_terms.uri.toString(), _privacy.uri.toString()]);
    expect(
      t.getSize(find.text('Terms of Service').hitTestable()).height,
      greaterThan(0),
    );
  });

  testWidgets(
    'the logo slot is empty: nothing is drawn or announced in place of the official logo',
    (t) async {
      await _pump(t, WelcomeScreen(onContinue: () {}, onSignIn: () {}));
      expect(find.byType(Image), findsNothing);
      // The visible wordmark is read once; the EMPTY slot adds no second announcement (the first draft of this check
      // expected none at all, forgetting the wordmark is real text — the test was wrong, not the screen).
      expect(find.bySemanticsLabel('Twinnin'), findsOneWidget);
    },
  );

  for (final (name, locale) in [
    ('en-CA', const Locale('en', 'CA')),
    ('fr-CA', const Locale('fr', 'CA')),
  ]) {
    testWidgets(
      '$name, small phone, 200% text, legal footer on: no overflow, actions >= 48 dp',
      (t) async {
        await _pump(
          t,
          WelcomeScreen(
            onContinue: () {},
            onSignIn: () {},
            terms: _terms,
            privacy: _privacy,
            launcher: _Launcher(),
          ),
          locale: locale,
          scale: 2,
          size: const Size(320, 568),
        );
        expect(t.takeException(), isNull);
        final create = locale.languageCode == 'fr'
            ? 'Créer un compte'
            : 'Create an account';
        await t.ensureVisible(find.text(create));
        expect(
          t
              .getSize(
                find
                    .ancestor(
                      of: find.text(create),
                      matching: find.byType(GestureDetector),
                    )
                    .first,
              )
              .height,
          greaterThanOrEqualTo(48),
        );
      },
    );
  }
}
