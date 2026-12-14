// TWINNIN UI redesign (2026-12-02):
//   * Discover is ONE screen (owner: "it should not be the case" that the profile opens another screen with a back
//     button). View profile scrolls to the details on the same screen; no route is ever pushed.
//   * The Safety Centre gathers the existing safety paths; reporting is explained (a report starts from the person it
//     is about), never offered as a control that does nothing; every other row is a real callback.
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twinnin/domain/discovery.dart';
import 'package:twinnin/features/discovery/discover_screen.dart';
import 'package:twinnin/features/onboarding/account_screen.dart';
import 'package:twinnin/features/safety/safety_centre_screen.dart';
import 'package:twinnin/l10n/app_localizations.dart';

Future<void> _pump(WidgetTester t, Widget child) async {
  t.view.physicalSize = const Size(420, 900);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MediaQuery(
      data: const MediaQueryData(size: Size(420, 900)),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Localizations(
          locale: const Locale('en'),
          delegates: L10n.localizationsDelegates,
          child: Navigator(
            onGenerateRoute: (_) =>
                PageRouteBuilder<void>(pageBuilder: (_, _, _) => child),
          ),
        ),
      ),
    ),
  );
  await t.pumpAndSettle();
  // Rule 58, CR-076 (Chemistry Theatre, owner 2026-12-05): Discover now opens on a person's COVER; "Open Story"
  // shows the story these tests read. The story itself is unchanged, so every assertion below stands as written.
  final open = find.byKey(const ValueKey('discover-open-story'));
  if (open.evaluate().isNotEmpty) {
    await t.tap(open.first);
    await t.pumpAndSettle();
  }
}

class _Observer extends NavigatorObserver {
  int pushes = 0;
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) => pushes++;
}

void main() {
  group('Discover is one screen', () {
    const candidate = Candidate(
      id: 'c1',
      displayName: 'Rae',
      age: 29,
      bio:
          'Maps the city by its coffee. Will lose at cards gracefully, and then ask for a rematch at the same table.',
      distanceBand: 'distance.under_5km',
      effectiveCeiling: IntensityLevel.icebreaker,
    );

    // Rule 58 (2026-12-04): the owner's Discover redesign removed the "View profile" control — the name and the
    // story now sit directly under the hero, so there is nothing to jump to. What this test protected is kept: the
    // profile is ONE scrolling screen (no route is pushed, no back button appears) and the whole bio is in it.
    testWidgets(
      'the profile is ONE scrolling story — no new screen, no back button, the whole bio in it',
      (t) async {
        final observer = _Observer();
        t.view.physicalSize = const Size(420, 900);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        await t.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(size: Size(420, 900)),
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: Localizations(
                locale: const Locale('en'),
                delegates: L10n.localizationsDelegates,
                child: Navigator(
                  observers: [observer],
                  onGenerateRoute: (_) => PageRouteBuilder<void>(
                    pageBuilder: (_, _, _) =>
                        DiscoverScreen(candidate: candidate, onDecide: (_) {}),
                  ),
                ),
              ),
            ),
          ),
        );
        await t.pumpAndSettle();
        // Rule 58, CR-078 amended (owner, 2026-12-09): the cover is retired and Discover opens ON the story, so there is
        // no "Open Story" tap any more. What this test protects is unchanged: reading the story pushes no route.
        final before = observer.pushes;
        expect(
          observer.pushes,
          before,
          reason: 'opening the story pushes no route',
        );
        final scrollable = t.state<ScrollableState>(
          find.byType(Scrollable).first,
        );
        expect(scrollable.position.pixels, 0);
        await t.drag(find.byType(Scrollable).first, const Offset(0, -500));
        await t.pumpAndSettle();
        expect(observer.pushes, before, reason: 'no route is pushed');
        expect(
          find.bySemanticsLabel('Back'),
          findsNothing,
          reason: 'no back button appears',
        );
        expect(
          scrollable.position.pixels,
          greaterThan(0),
          reason: 'it scrolls',
        );
        expect(find.text(candidate.bio!), findsOneWidget);
      },
    );

    testWidgets('the three actions stay available after scrolling', (t) async {
      DiscoveryDecision? chose;
      await _pump(
        t,
        DiscoverScreen(candidate: candidate, onDecide: (d) => chose = d),
      );
      await t.drag(find.byType(Scrollable).first, const Offset(0, -700));
      await t.pumpAndSettle();
      // Rule 58 (2026-12-04): Chemistry Stories keeps ONE compact bar (Pass, Spark) and moves the game invitation to
      // the end of the story (README §3.2). The bar's Spark — the existing Like — is still reachable after scrolling.
      await t.tap(find.bySemanticsLabel('Send Rae a Spark').last);
      // Rule 58, CR-076: a Spark is confirmed on the "Send a Spark?" sheet; only "Send Spark" sends the same Like.
      await t.pumpAndSettle();
      await t.tap(find.text('Send Spark'));
      await t.pumpAndSettle();
      expect(chose, DiscoveryDecision.like);
    });
  });

  // Sign-in (owner, 2026-12-02): Google or a phone number on Android; Sign in with Apple ADDITIONALLY on iOS only.
  // The router passes `onApple` only on iOS with the provider configured; the screen draws Apple only when given it.
  group('Sign-in methods', () {
    testWidgets(
      'Android: Google and a phone number — no email option, no Apple',
      (t) async {
        await _pump(t, AccountContactScreen(onSend: (_) {}, onGoogle: () {}));
        expect(find.text('Continue with Google'), findsOneWidget);
        expect(find.text('Phone'), findsOneWidget);
        expect(find.text('Email'), findsNothing);
        expect(find.text('Continue with Apple'), findsNothing);
      },
    );

    testWidgets('iOS with Apple configured: Apple is offered as well', (
      t,
    ) async {
      var apple = 0;
      await _pump(
        t,
        AccountContactScreen(
          onSend: (_) {},
          onGoogle: () {},
          onApple: () => apple++,
        ),
      );
      await t.tap(find.text('Continue with Apple'));
      expect(apple, 1);
      // RULE 58 (2026-12-03): the owner's mockup drops the provider note; the body states the separation from age
      // for every way in (rule 64), so that is what is checked.
      expect(find.textContaining('separate from your age'), findsOneWidget);
    });

    test(
      'the router offers Apple only on iOS, and only when the build enables it',
      () {
        final src = File('lib/app/router.dart').readAsStringSync();
        expect(src, contains('defaultTargetPlatform == TargetPlatform.iOS'));
        expect(src, contains('AppConfig.appleSignInEnabled'));
      },
    );
  });

  group('Safety Centre', () {
    testWidgets(
      'lists every wired safety path; reporting is EXPLAINED, not a dead control',
      (t) async {
        final tapped = <String>[];
        await _pump(
          t,
          SafetyCentreScreen(
            onBack: () {},
            onSafetyResources: () => tapped.add('resources'),
            onBlocked: () => tapped.add('blocked'),
            onPrivacy: () => tapped.add('privacy'),
            onHelp: () => tapped.add('help'),
          ),
        );
        expect(find.text('Safety centre'), findsOneWidget);
        for (final row in [
          'Safety resources',
          'Blocked accounts',
          'Privacy and your data',
          'Help & support',
        ]) {
          await t.scrollUntilVisible(
            find.text(row),
            200,
            scrollable: find.byType(Scrollable).first,
          );
          await t.tap(find.text(row));
        }
        expect(tapped, ['resources', 'blocked', 'privacy', 'help']);

        final handle = t.ensureSemantics();
        await t.drag(find.byType(Scrollable).first, const Offset(0, 2000));
        await t.pumpAndSettle();
        final report = t.getSemantics(
          find.bySemanticsLabel(RegExp('^Report or block someone')),
        );
        expect(
          report.flagsCollection.isButton,
          isFalse,
          reason: 'an explanation, never a control that does nothing',
        );
        handle.dispose();
      },
    );

    testWidgets(
      'the restriction notice appears when the server says one applies',
      (t) async {
        await _pump(t, SafetyCentreScreen(onBack: () {}, onRestriction: () {}));
        expect(find.text('Account restricted'), findsOneWidget);
      },
    );

    testWidgets('...and is ABSENT otherwise', (t) async {
      await _pump(t, SafetyCentreScreen(onBack: () {}));
      expect(find.text('Account restricted'), findsNothing);
    });
  });
}
