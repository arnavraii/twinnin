/// The profile-building screens, and the rules they must not quietly relax.
///
/// These are the four screens the post-M7 prerequisite workstream added:
/// jurisdiction, profile, interests and photos. What is tested is not how they
/// look — that is the device checkpoint — but the handful of claims a future
/// edit could break without anybody noticing:
///
///   * the jurisdiction screen offers **geography**, and never a list of where
///     registration is open (that list is a launch schedule);
///   * a closed jurisdiction is an ordinary answer, not an error treatment;
///   * the interest bound is shown as a visible count, and the picker refuses
///     to exceed the maximum rather than silently swapping a choice out;
///   * an untranslated label is **marked as English** when the app is in
///     French, instead of being passed off as French (rule 9);
///   * the photos screen tells its owner that an unreviewed photo makes them
///     invisible, and never calls review "verification" (rule 64).
library;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twinnin/domain/profile.dart';
import 'package:twinnin/domain/profile_details.dart' show genderIdentities;
import 'package:twinnin/features/onboarding/interests_screen.dart';
import 'package:twinnin/features/onboarding/jurisdiction_screen.dart';
import 'package:twinnin/features/onboarding/photos_screen.dart';
import 'package:twinnin/features/onboarding/profile_screen.dart';
import 'package:twinnin/l10n/app_localizations.dart';

Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  Locale locale = const Locale('en'),
}) async {
  tester.view.physicalSize = const Size(420, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MediaQuery(
      data: const MediaQueryData(size: Size(420, 1400)),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Localizations(
          locale: locale,
          delegates: L10n.localizationsDelegates,
          child: child,
        ),
      ),
    ),
  );
  await tester.pump();
}

InterestCatalogue _catalogue({int count = 12, String labelLocale = 'en'}) =>
    InterestCatalogue(
      minimum: 3,
      maximum: 10,
      selected: const {},
      tags: [
        for (var i = 0; i < count; i++)
          InterestTag(
            code: 'tag_$i',
            category: i < 6 ? 'Going out' : 'Outdoors',
            label: 'Interest $i',
            labelLocale: labelLocale,
          ),
      ],
    );

/// RULE 58: the CR-065 location step (2026-11-28) opens its two lists as pages, so it needs a Navigator. The real app
/// always has one (MaterialApp, main.dart); this file's bare harness does not, so the jurisdiction tests give it one.
Widget _routed(Widget child) => Navigator(
  onGenerateRoute: (_) =>
      PageRouteBuilder<void>(pageBuilder: (_, _, _) => child),
);

void main() {
  // RULE 58: CR-065 location step (owner's brief, 2026-11-28) put the country and the province/state on ONE screen
  // as two dependent selections, each opening its own list. These tests now open the country list, choose, then open
  // the places list; what they prove about the places, the codes and the names is unchanged. The code reaches
  // onChoose on Continue.
  group('jurisdiction', () {
    testWidgets('offers countries, then that country\'s places', (t) async {
      await _pump(t, _routed(JurisdictionScreen(onChoose: (_) {})));
      await t.tap(find.text('Select country'));
      await t.pumpAndSettle();
      expect(find.text('Canada'), findsOneWidget);
      expect(find.text('United States'), findsOneWidget);
      await t.tap(find.bySemanticsLabel('Back'));
      await t.pumpAndSettle();
      // No province is shown before a country is chosen: sixty-four places in
      // one list is a scroll nobody should do to find their own home.
      expect(find.text('Ontario'), findsNothing);

      await t.tap(find.text('Select country'));
      await t.pumpAndSettle();
      await t.tap(find.text('Canada'));
      await t.pumpAndSettle();
      // The places are in their own list, opened from the second field.
      expect(find.text('Ontario'), findsNothing);
      await t.tap(find.text('Select province or territory'));
      await t.pumpAndSettle();
      expect(find.text('Ontario'), findsOneWidget);
      expect(find.text('Quebec'), findsOneWidget);
    });

    testWidgets('offers EVERY place, not only the open ones', (t) async {
      // The server answers about one place at a time BECAUSE a list of open
      // jurisdictions is a launch schedule. The screen must therefore not be
      // filtered — if it were, it would be that list.
      await _pump(t, _routed(JurisdictionScreen(onChoose: (_) {})));
      await t.tap(find.text('Select country'));
      await t.pumpAndSettle();
      await t.tap(find.text('Canada'));
      await t.pumpAndSettle();
      await t.tap(find.text('Select province or territory'));
      await t.pumpAndSettle();
      for (final place in canadianPlaces) {
        expect(
          find.text(place.name),
          findsOneWidget,
          reason: '${place.name} is missing from the picker',
        );
      }
      expect(canadianPlaces.length, 13);
      expect(unitedStatesPlaces.length, 51);
    });

    testWidgets('a closed jurisdiction is stated, not treated as an error', (
      t,
    ) async {
      await _pump(
        t,
        _routed(JurisdictionScreen(onChoose: (_) {}, closedPlace: 'Yukon')),
      );
      expect(find.textContaining('Yukon'), findsOneWidget);
      // Said plainly. Nothing here promotes it to a severity surface — the
      // product working correctly is what produced the sentence.
      expect(find.textContaining('not open'), findsOneWidget);
    });

    testWidgets('the chosen code is what reaches the server', (t) async {
      String? chosen;
      await _pump(t, _routed(JurisdictionScreen(onChoose: (c) => chosen = c)));
      await t.tap(find.text('Select country'));
      await t.pumpAndSettle();
      await t.tap(find.text('Canada'));
      await t.pumpAndSettle();
      await t.tap(find.text('Select province or territory'));
      await t.pumpAndSettle();
      await t.tap(find.text('Quebec'));
      await t.pumpAndSettle();
      expect(chosen, isNull, reason: 'choosing is not sending');
      await t.tap(find.text('Continue'));
      expect(chosen, 'CA-QC');
    });
  });

  group('profile', () {
    testWidgets('cannot be saved without a name and an identity', (t) async {
      var saved = false;
      await _pump(
        t,
        ProfileScreen(
          onSave:
              ({
                required String displayName,
                required String genderIdentity,
                String? bio,
                String? selfDescribe,
              }) => saved = true,
        ),
      );
      await t.tap(find.text('Save'));
      await t.pump();
      expect(saved, isFalse);
    });

    testWidgets('offers the approved identity set and no more', (t) async {
      await _pump(
        t,
        ProfileScreen(
          onSave:
              ({
                required String displayName,
                required String genderIdentity,
                String? bio,
                String? selfDescribe,
              }) {},
        ),
      );
      // Rule 58, CR-079 (owner, 2026-12-09: "keep M0's 9"): M0 10.1's Genderqueer and Bigender joined the list, which
      // is now ONE shared list (domain/profile_details.dart). Still no folded trans option (asserted below).
      expect(genderIdentities.length, 10);
      // RULE 58: CR-065 About You (owner's brief, 2026-11-28) puts the identities in a DROPDOWN, so the list is opened
      // first. What this proves — exactly these eight, in this order, and no folded trans option — is unchanged.
      expect(
        find.text('Woman'),
        findsNothing,
        reason: 'collapsed until opened',
      );
      // Rule 58 note (Spark Profile, 2026-12-10): the dropdown's prompt reads "Select your gender"; the list it opens is
      // unchanged.
      await t.tap(find.text('Select your gender'));
      await t.pump();
      for (final label in [
        'Woman',
        'Man',
        'Non-binary',
        'Genderqueer',
        'Genderfluid',
        'Agender',
        'Bigender',
        'Two-Spirit',
        "I'll describe it myself",
        'Prefer not to say',
      ]) {
        expect(find.text(label), findsOneWidget, reason: '$label is missing');
      }
      // F2 IS REJECTED (rule 20): trans visibility is never an option folded
      // into this list. Named here so a future addition has to argue with the
      // decision rather than slip past it.
      expect(find.textContaining('Trans'), findsNothing);
    });

    testWidgets(
      'the gender DROPDOWN: in order; choosing closes it; tapping the field again or outside closes it unchanged',
      (t) async {
        String? identity;
        await _pump(
          t,
          ProfileScreen(
            onSave:
                ({
                  required String displayName,
                  required String genderIdentity,
                  String? bio,
                  String? selfDescribe,
                }) => identity = genderIdentity,
          ),
        );
        await t.tap(find.text('Select your gender'));
        // Settled, not one frame (rule 58 note, 2026-12-03): the About You redesign put the logo header and the live
        // preview above the fields, so the opened list now starts low on this 1400 px view and the page SCROLLS it
        // into view (the owner's 2026-11-28 behaviour). One frame tapped the options mid-scroll; the assertions are
        // unchanged.
        await t.pumpAndSettle();
        final ys = [
          for (final l in ['Woman', 'Man', 'Non-binary', 'Agender'])
            t.getTopLeft(find.text(l)).dy,
        ];
        expect(
          ys,
          orderedEquals([...ys]..sort()),
          reason: 'existing order kept',
        );
        await t.tap(find.text('Non-binary'));
        await t.pump();
        expect(find.text('Woman'), findsNothing, reason: 'choosing closes it');
        expect(
          find.text('Non-binary'),
          findsOneWidget,
          reason: 'shown in the field',
        );

        await t.tap(find.text('Non-binary'));
        await t
            .pumpAndSettle(); // the page scrolls the reopened list into view (see the note above)
        expect(find.text('Agender'), findsOneWidget, reason: 'reopened');
        await t.tap(find.text('Non-binary').first);
        await t.pumpAndSettle();
        expect(find.text('Agender'), findsNothing);
        expect(find.text('Non-binary'), findsOneWidget, reason: 'unchanged');

        await t.enterText(find.byType(EditableText).first, 'Sam');
        await t.pump();
        await t.tap(find.text('Save'));
        expect(
          identity,
          'non_binary',
          reason: 'the SAME stored value as before',
        );
      },
    );

    testWidgets(
      'the open dropdown survives SCROLLING the page; only a TAP outside closes it (owner, 2026-11-28)',
      (t) async {
        // The app's WidgetsApp supplies the tap-region surface; this harness does not, so it is added here.
        await _pump(
          t,
          TapRegionSurface(
            child: ProfileScreen(
              onSave:
                  ({
                    required String displayName,
                    required String genderIdentity,
                    String? bio,
                    String? selfDescribe,
                  }) {},
            ),
          ),
        );
        await t.tap(find.text('Select your gender'));
        await t.pumpAndSettle();
        // A drag starting OUTSIDE the list (the left gutter) scrolls the page and leaves the list open.
        await t.dragFrom(const Offset(4, 200), const Offset(0, -400));
        await t.pumpAndSettle();
        expect(
          find.text('Agender'),
          findsOneWidget,
          reason: 'a drag is not a tap outside',
        );
        expect(
          find.text('Prefer not to say'),
          findsOneWidget,
          reason: 'every option is reachable',
        );
        await t.tapAt(const Offset(4, 200));
        await t.pumpAndSettle();
        expect(
          find.text('Agender'),
          findsNothing,
          reason: 'a tap outside closes it',
        );
        expect(find.text('Select your gender'), findsOneWidget, reason: 'unchanged');
      },
    );

    testWidgets('the bio limit is enforced and counted', (t) async {
      await _pump(
        t,
        ProfileScreen(
          onSave:
              ({
                required String displayName,
                required String genderIdentity,
                String? bio,
                String? selfDescribe,
              }) {},
        ),
      );
      expect(find.text('0/500'), findsOneWidget);
      await t.enterText(find.byType(EditableText).at(1), 'x' * 600);
      await t.pump();
      expect(find.text('500/500'), findsOneWidget);
    });
  });

  group('interests', () {
    testWidgets('shows the count and the bound, always', (t) async {
      await _pump(t, InterestsScreen(catalogue: _catalogue(), onSave: (_) {}));
      // Rule 58 note (2026-12-03): the owner's Interests mockup states the bound in the intro, "(3 – 10)", and the
      // count above Continue, "N interests selected". The property is unchanged — both always visible.
      expect(find.text('No interests selected'), findsOneWidget);
      expect(find.textContaining('(3 – 10)'), findsOneWidget);
    });

    testWidgets('refuses to exceed the maximum, and does not swap silently', (
      t,
    ) async {
      await _pump(
        t,
        InterestsScreen(catalogue: _catalogue(count: 12), onSave: (_) {}),
      );
      for (var i = 0; i < 10; i++) {
        await t.tap(find.text('Interest $i'));
        await t.pump();
      }
      expect(
        find.text('10 interests selected'),
        findsOneWidget,
      ); // wording: see the rule 58 note above

      // The eleventh does nothing — and crucially does not replace one of the
      // ten the person already chose.
      await t.tap(find.text('Interest 10'));
      await t.pump();
      expect(
        find.text('10 interests selected'),
        findsOneWidget,
      ); // wording: see the rule 58 note above
    });

    testWidgets('an untranslated label is MARKED when the app is in French', (
      t,
    ) async {
      await _pump(
        t,
        InterestsScreen(
          catalogue: _catalogue(count: 2, labelLocale: 'en'),
          onSave: (_) {},
        ),
        locale: const Locale('fr'),
      );
      // A French speaker should be able to tell a missing translation from our
      // idea of French (rule 9).
      expect(find.text('(EN)'), findsNWidgets(2));
    });

    testWidgets('and is NOT marked when the app is in English', (t) async {
      await _pump(
        t,
        InterestsScreen(
          catalogue: _catalogue(count: 2, labelLocale: 'en'),
          onSave: (_) {},
        ),
      );
      expect(find.text('(EN)'), findsNothing);
    });
  });

  group('photos', () {
    testWidgets('says an unreviewed photo leaves you invisible', (t) async {
      await _pump(
        t,
        PhotosScreen(
          photos: const [
            ProfilePhoto(
              id: 'a',
              slot: 0,
              url: 'https://example.invalid/a',
              state: MediaState.pendingReview,
            ),
          ],
          onAdd: () {},
          onRemove: (_) {},
          onDone: () {},
        ),
      );
      // Rule 58 (2026-12-04): the owner's photo redesign shows the state TWICE by design — under the large featured
      // photo and on its tile in the grid. The assertion still requires the real state to be shown.
      expect(find.text('Waiting for review'), findsWidgets);
      expect(
        find.textContaining('will not be shown to anyone'),
        findsOneWidget,
        reason:
            'somebody who uploaded and moved on must know they are not live',
      );
    });

    testWidgets('an approved photo drops that warning', (t) async {
      await _pump(
        t,
        PhotosScreen(
          photos: const [
            ProfilePhoto(
              id: 'a',
              slot: 0,
              url: 'https://example.invalid/a',
              state: MediaState.approved,
            ),
          ],
          onAdd: () {},
          onRemove: (_) {},
          onDone: () {},
        ),
      );
      // Rule 58 (2026-12-04): shown under the featured photo and on its tile (see above).
      expect(find.text('Visible to others'), findsWidgets);
      expect(find.textContaining('will not be shown to anyone'), findsNothing);
    });

    testWidgets('never calls review "verification"', (t) async {
      // There is no Photo Verified in MVP (CR-027 decision C, rule 64). The
      // word would imply a concept that does not exist and that nothing here
      // establishes.
      await _pump(
        t,
        PhotosScreen(
          photos: const [],
          onAdd: () {},
          onRemove: (_) {},
          onDone: () {},
        ),
      );
      final texts = t
          .widgetList<Text>(find.byType(Text))
          .map((w) => (w.data ?? '').toLowerCase());
      for (final text in texts) {
        expect(
          text.contains('verif'),
          isFalse,
          reason: 'photo review is not verification: "$text"',
        );
      }
    });

    testWidgets('hides the add control where the platform has no picker', (
      t,
    ) async {
      await _pump(
        t,
        PhotosScreen(
          photos: const [],
          onAdd: () {},
          onRemove: (_) {},
          onDone: () {},
          canAdd: false,
        ),
      );
      // Rule 72: an affordance that cannot work is not drawn.
      expect(find.text('Add a photo'), findsNothing);
    });
  });
}
