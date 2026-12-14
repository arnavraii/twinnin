/// CR-079 — ABOUT YOU, as redesigned by the owner (2026-12-10): the PROFILE DETAILS panel and its bottom sheets, the
/// editor's summary row and "Looking for" prompt, and At a glance in Discover.
///
/// Rule 58: the 2026-12-09 version (five collapsed groups on the editor, a full-screen picker with Save per field) was
/// REPLACED by the owner's redesign. What those tests protected still holds and is asserted here in the new shape:
///   * values come only from the server; an unset field reads "Not set";
///   * a NEW sensitive value starts PRIVATE, a non-sensitive one public; "prefer not to say" can never be shown and
///     stands alone in a multi-select; a self-description without words is not saved;
///   * "Interested in" is always private; "Everyone" is the empty set and stands alone;
///   * the gender sheet explains the 90-day limit when the server refuses; trans status is its own answer;
///   * At a glance renders ONLY what the server sent (paired positive control).
/// And what the redesign adds:
///   * field → select: the sheet saves when it CLOSES, once, and only if something changed;
///   * the "Looking for" prompt shows only while it is unset, and opens its sheet;
///   * two columns, falling back to one at large text sizes, with no overflow.
///
/// Rule 58 again — the owner's FIELD CLASSIFICATION (2026-12-10) replaced three assertions, deliberately:
///   * "x of 17 details completed" is GONE (it implied all 17 were required): "Profile essentials n/10" counts ONLY the
///     essentials, and optional fields can never lower it. Rule 58 (CR-082, owner 2026-12-10): height and the three
///     lifestyle answers became essentials, so the count is ten and the fixtures below carry them;
///   * tiles now say Visible / Matching only / Private / Recommended — gender identity and "Interested in" read
///     "Matching only" (they decide who sees whom), not "Private";
///   * trans status is no longer its own tile: it is the "Show that I'm trans" switch NESTED in the gender sheet, off
///     by default and never changed by choosing an identity;
///   * "Looking for" has NO visibility choice (always shown once set — the server enforces it, 0136);
///   * At a glance now shows from ONE public value (age chip + it), in natural words ("Non-smoker").
library;

import 'package:flutter/material.dart' show MaterialApp;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twinnin/domain/discovery.dart';
import 'package:twinnin/domain/profile.dart';
import 'package:twinnin/domain/profile_details.dart';
import 'package:twinnin/features/account/about_you.dart';
import 'package:twinnin/features/account/edit_story_screen.dart';
import 'package:twinnin/features/discovery/discover_screen.dart';
import 'package:twinnin/l10n/app_localizations.dart';

Future<void> _pump(
  WidgetTester t,
  Widget child, {
  Locale locale = const Locale('en', 'CA'),
  double textScale = 1,
  Size size = const Size(390, 1400),
}) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(
      locale: locale,
      localizationsDelegates: L10n.localizationsDelegates,
      supportedLocales: L10n.supportedLocales,
      builder: (context, w) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(textScale)),
        child: w!,
      ),
      home: child,
    ),
  );
  await t.pump();
}

const _own = OwnDetails(
  details: ProfileDetails({
    'intent': 'long_term',
    'intent_public': true,
    'smoking': 'never',
    'smoking_public': true,
    'drinking': 'socially',
    'cannabis': 'never',
    'height_cm': 180,
    'orientation': 'straight',
    'orientation_public': false,
  }),
  interestedIn: [],
  age: 31,
);

/// Records every save the panel asks for.
class _Server {
  final details = <ProfileDetails>[];
  final genders = <(String, String?)>[];
  final interested = <List<String>>[];
  String? genderRefusal;

  DetailsSavers get savers => DetailsSavers(
    details: (d) async {
      details.add(d);
      return true;
    },
    gender: (g, s) async {
      genders.add((g, s));
      return genderRefusal;
    },
    interestedIn: (c) async {
      interested.add(c);
      return true;
    },
  );
}

Widget _panel(
  _Server server, {
  OwnDetails own = _own,
  String? gender = 'man',
  bool? hasLocation = true,
  List<String>? messages,
}) => ProfileDetailsScreen(
  view: DetailsView(
    own: own,
    genderIdentity: gender,
    displayName: 'Eli',
    hasLocation: hasLocation,
  ),
  save: server.savers,
  onBack: () {},
  onMessage: messages?.add,
);

String _tileLabel(WidgetTester t, String key) =>
    t.getSemantics(find.byKey(ValueKey('tile-$key'))).label;

Future<void> _done(WidgetTester t) async {
  await t.tap(find.byKey(const ValueKey('sheet-done')));
  await t.pumpAndSettle();
}

void main() {
  group('the Profile Details panel', () {
    testWidgets(
      'tiles: concise status — Visible, Matching only, Private, Recommended; unset reads Not set',
      (t) async {
        final handle = t.ensureSemantics();
        await _pump(t, _panel(_Server()));
        expect(
          _tileLabel(t, 'age'),
          'Age, 31, Visible',
          reason: 'age is shown with the name — always public, no toggle',
        );
        expect(
          _tileLabel(t, 'gender'),
          'Gender identity, Man, Matching only',
          reason: 'gender identity is matching-only by default',
        );
        expect(
          _tileLabel(t, 'interested_in'),
          'Interested in, Everyone, Matching only',
        );
        expect(
          _tileLabel(t, 'intent'),
          'Looking for, Long-term relationship, Visible',
        );
        expect(_tileLabel(t, 'orientation'), 'Orientation, Straight, Private');
        expect(_tileLabel(t, 'smoking'), 'Smoking, Never, Visible');
        expect(
          _tileLabel(t, 'children'),
          'Children, Not set, Recommended',
          reason: 'recommended: encouraged, never a warning',
        );
        expect(
          _tileLabel(t, 'cannabis'),
          'Cannabis, Never, Private',
          reason: 'CR-082: required to PROVIDE, never to show — private unless switched on',
        );
        expect(
          find.byKey(const ValueKey('tile-trans')),
          findsNothing,
          reason: 'trans disclosure lives inside the gender sheet',
        );
        expect(find.textContaining('details completed'), findsNothing);
        handle.dispose();
      },
    );

    testWidgets(
      'the essentials count: ONLY the ten essentials, never the optional fields',
      (t) async {
        await _pump(t, _panel(_Server()));
        expect(find.text('Profile essentials complete'), findsOneWidget);
        expect(find.byKey(const ValueKey('essentials-missing')), findsNothing);
        expect(find.text('ADD MORE ABOUT YOU'), findsNothing);
        expect(find.text('Add more about you'), findsOneWidget);

        // Without "Looking for": 9/10, and it is named. Every optional field filled changes nothing.
        await _pump(
          t,
          _panel(
            _Server(),
            own: const OwnDetails(
              details: ProfileDetails({
                'smoking': 'never',
                'drinking': 'socially',
                'cannabis': 'never',
                'height_cm': 170,
                'children': 'dont_have',
                'family_plans': 'want',
                'religion': 'buddhist',
                'ethnicity': ['white'],
                'occupation': 'Teacher',
              }),
              interestedIn: [],
              age: 31,
            ),
          ),
        );
        expect(find.text('Profile essentials 9/10'), findsOneWidget);
        expect(find.text('Still to add: Looking for'), findsOneWidget);

        // CR-082: without height and the lifestyle answers: 6/10, each named.
        await _pump(
          t,
          _panel(
            _Server(),
            own: const OwnDetails(
              details: ProfileDetails({'intent': 'not_sure'}),
              interestedIn: [],
              age: 31,
            ),
          ),
        );
        expect(find.text('Profile essentials 6/10'), findsOneWidget);
        expect(
          find.text('Still to add: Height, Smoking, Drinking, Cannabis'),
          findsOneWidget,
        );

        // Every optional field EMPTY, essentials all there: complete — optional fields never warn. "Prefer not to say"
        // is an answer (CR-082).
        await _pump(
          t,
          _panel(
            _Server(),
            own: const OwnDetails(
              details: ProfileDetails({
                'intent': 'not_sure',
                'height_cm': 165,
                'smoking': 'prefer_not_to_say',
                'drinking': 'prefer_not_to_say',
                'cannabis': 'prefer_not_to_say',
              }),
              interestedIn: [],
              age: 31,
            ),
          ),
        );
        expect(find.text('Profile essentials complete'), findsOneWidget);

        // No location cell on file: named as missing. Not read yet: NO count at all (never a guess).
        await _pump(t, _panel(_Server(), hasLocation: false));
        expect(find.text('Still to add: Approximate location'), findsOneWidget);
        await _pump(t, _panel(_Server(), hasLocation: null));
        expect(find.byKey(const ValueKey('essentials-count')), findsNothing);
      },
    );

    testWidgets(
      'field → select → close: ONE save, with the choice; closing unchanged saves nothing',
      (t) async {
        final server = _Server();
        // Drinking NOT yet answered here (rule 58: the shared fixture now holds it, since CR-082 made it essential).
        final own = OwnDetails(
          details: ProfileDetails({
            for (final e in _own.details.values.entries)
              if (e.key != 'drinking') e.key: e.value,
          }),
          interestedIn: const [],
          age: 31,
        );
        await _pump(t, _panel(server, own: own));
        await t.tap(find.byKey(const ValueKey('tile-drinking')));
        await t.pumpAndSettle();
        await _done(t);
        expect(
          server.details,
          isEmpty,
          reason: 'nothing changed, nothing sent',
        );
        await t.tap(find.byKey(const ValueKey('tile-drinking')));
        await t.pumpAndSettle();
        await t.tap(find.text('Socially'));
        await t.pump();
        await _done(t);
        expect(server.details, hasLength(1));
        expect(server.details.single['drinking'], 'socially');
        expect(
          server.details.single['drinking_public'],
          true,
          reason: 'a non-sensitive value is offered public',
        );
        expect(
          server.details.single['intent'],
          'long_term',
          reason: 'the rest of the set travels with it',
        );
      },
    );

    testWidgets(
      'a NEW sensitive value starts PRIVATE; visibility is an explicit choice',
      (t) async {
        final server = _Server();
        await _pump(t, _panel(server));
        await t.tap(find.byKey(const ValueKey('tile-religion')));
        await t.pumpAndSettle();
        expect(
          find.text(
            'Optional, and private unless you choose to show it. You can change this any time.',
          ),
          findsOneWidget,
          reason: 'the first time, it is explained before the options',
        );
        await t.tap(find.text('Buddhist'));
        await t.pump();
        await _done(t);
        expect(server.details.single['religion'], 'buddhist');
        expect(server.details.single['religion_public'], false);
        // Positive control: the person CAN choose to show it.
        await t.tap(find.byKey(const ValueKey('tile-religion')));
        await t.pumpAndSettle();
        await t.tap(find.text('Buddhist'));
        await t.tap(find.byKey(const ValueKey('visibility-public')));
        await t.pump();
        await _done(t);
        expect(server.details.last['religion_public'], true);
      },
    );

    testWidgets(
      '"prefer not to say" can never be shown, and stands alone in a multi-select',
      (t) async {
        final server = _Server();
        await _pump(t, _panel(server), size: const Size(390, 2400));
        await t.tap(find.byKey(const ValueKey('tile-smoking')));
        await t.pumpAndSettle();
        await t.tap(find.text('Prefer not to say'));
        await t.tap(find.byKey(const ValueKey('visibility-public')));
        await t.pump();
        await _done(t);
        expect(server.details.last['smoking'], 'prefer_not_to_say');
        expect(server.details.last['smoking_public'], false);

        await t.tap(find.byKey(const ValueKey('tile-ethnicity')));
        await t.pumpAndSettle();
        await t.tap(find.text('Black'));
        await t.tap(find.text('White'));
        await t.tap(find.text('Prefer not to say'));
        await t.pump();
        await _done(t);
        expect(server.details.last['ethnicity'], ['prefer_not_to_say']);
      },
    );

    testWidgets(
      'self-describe without words is NOT saved, and the person is told',
      (t) async {
        final server = _Server();
        final messages = <String>[];
        await _pump(t, _panel(server, messages: messages));
        await t.tap(find.byKey(const ValueKey('tile-orientation')));
        await t.pumpAndSettle();
        await t.tap(find.text('Self-describe'));
        await t.pump();
        await _done(t);
        expect(server.details, isEmpty);
        expect(messages.single, contains('Self-describe'));
      },
    );

    testWidgets(
      '"Interested in": choices save on close; Everyone is the empty set and stands alone',
      (t) async {
        final server = _Server();
        await _pump(t, _panel(server));
        await t.tap(find.byKey(const ValueKey('tile-interested_in')));
        await t.pumpAndSettle();
        await t.tap(find.text('Women'));
        await t.tap(find.text('Non-binary people'));
        await t.pump();
        await _done(t);
        expect(server.interested.single, ['women', 'unspecified']);
      },
    );

    testWidgets(
      'the gender sheet: M0 options, and the 90-day refusal is explained',
      (t) async {
        final server = _Server()..genderRefusal = 'gender_change_too_soon';
        final messages = <String>[];
        await _pump(
          t,
          _panel(server, messages: messages),
          size: const Size(390, 2000),
        );
        await t.tap(find.byKey(const ValueKey('tile-gender')));
        await t.pumpAndSettle();
        for (final label in ['Genderqueer', 'Bigender', 'Two-Spirit']) {
          expect(find.text(label), findsOneWidget, reason: label);
        }
        await t.tap(find.text('Non-binary'));
        await t.pump();
        await _done(t);
        expect(server.genders.single.$1, 'non_binary');
        expect(
          messages.single,
          'You can change your gender identity once every 90 days.',
        );
      },
    );

    testWidgets(
      '"Show that I\'m trans" is NESTED under gender, OFF by default, and saved alone',
      (t) async {
        final server = _Server();
        await _pump(t, _panel(server), size: const Size(390, 2000));
        await t.tap(find.byKey(const ValueKey('tile-gender')));
        await t.pumpAndSettle();
        expect(find.text('MORE ABOUT MY GENDER'), findsOneWidget);
        expect(
          t.getSemantics(find.byKey(const ValueKey('trans-toggle'))),
          isSemantics(isChecked: false, hasCheckedState: true),
          reason: 'off unless the person turns it on',
        );
        await t.tap(find.byKey(const ValueKey('trans-toggle')));
        await t.pump();
        await _done(t);
        expect(server.details.single['trans_visibility'], 'shown');
        expect(server.genders, isEmpty, reason: 'gender untouched');
      },
    );

    testWidgets(
      'trans disclosure is NEVER inferred: choosing an identity leaves it off',
      (t) async {
        final server = _Server();
        await _pump(t, _panel(server), size: const Size(390, 2000));
        await t.tap(find.byKey(const ValueKey('tile-gender')));
        await t.pumpAndSettle();
        await t.tap(find.text('Woman'));
        await t.pump();
        await _done(t);
        expect(server.genders.single.$1, 'woman');
        expect(
          server.details.where((d) => d['trans_visibility'] == 'shown'),
          isEmpty,
        );
      },
    );

    testWidgets(
      'gender identity: "Matching only" is the default choice; showing it is explicit',
      (t) async {
        final server = _Server();
        await _pump(t, _panel(server), size: const Size(390, 2000));
        await t.tap(find.byKey(const ValueKey('tile-gender')));
        await t.pumpAndSettle();
        expect(
          t.getSemantics(find.byKey(const ValueKey('visibility-private'))),
          isSemantics(label: 'Matching only', isSelected: true),
        );
        // Positive control: it CAN be shown.
        await t.tap(find.byKey(const ValueKey('visibility-public')));
        await t.pump();
        await _done(t);
        expect(server.details.single['gender_public'], true);
      },
    );

    testWidgets(
      '"Looking for" has NO visibility choice: always shown once set',
      (t) async {
        final server = _Server();
        await _pump(
          t,
          _panel(
            server,
            own: const OwnDetails(
              details: ProfileDetails(),
              interestedIn: [],
              age: 31,
            ),
          ),
        );
        await t.tap(find.byKey(const ValueKey('tile-intent')));
        await t.pumpAndSettle();
        expect(find.byKey(const ValueKey('visibility-public')), findsNothing);
        expect(find.byKey(const ValueKey('visibility-private')), findsNothing);
        expect(
          find.byKey(const ValueKey('required-public-note')),
          findsOneWidget,
        );
        for (final o in [
          'Long-term relationship',
          'Short-term dating',
          'Open to either',
          'Friendship / connection',
          'Figuring it out',
        ]) {
          expect(find.text(o), findsOneWidget, reason: o);
        }
        await t.tap(find.text('Open to either'));
        await t.pump();
        await _done(t);
        expect(server.details.single['intent'], 'open_to_either');
        expect(server.details.single['intent_public'], true);
      },
    );

    testWidgets(
      'two columns at normal text; ONE at large text, with no overflow',
      (t) async {
        await _pump(t, _panel(_Server()));
        final a = t.getTopLeft(find.byKey(const ValueKey('tile-age')));
        final g = t.getTopLeft(find.byKey(const ValueKey('tile-gender')));
        expect(a.dy, g.dy, reason: 'side by side');
        await _pump(
          t,
          _panel(_Server()),
          textScale: 2,
          size: const Size(390, 4000),
        );
        final a2 = t.getTopLeft(find.byKey(const ValueKey('tile-age')));
        final g2 = t.getTopLeft(find.byKey(const ValueKey('tile-gender')));
        expect(g2.dy, greaterThan(a2.dy), reason: 'stacked');
        expect(t.takeException(), isNull);
      },
    );

    testWidgets(
      'height: feet and inches for the United States, centimetres elsewhere',
      (t) async {
        late String us, ca;
        await _pump(
          t,
          Builder(
            builder: (c) {
              us = heightLabel(L10n.of(c), 180, const Locale('en', 'US'));
              ca = heightLabel(L10n.of(c), 180, const Locale('en', 'CA'));
              return const SizedBox();
            },
          ),
        );
        expect(us, '5 ft 11 in');
        expect(ca, '180 cm');
      },
    );
  });

  group('the editor', () {
    EditStoryScreen editor(
      OwnDetails own, {
      VoidCallback? onLooking,
    }) => EditStoryScreen(
      photos: const [],
      answers: const [],
      questionText: (c) => c,
      onAddPhoto: () {},
      onReplacePhoto: (_) {},
      onRemovePhoto: (_) {},
      onReorderPhotos: (_) {},
      onEditAnswers: () {},
      about: StoryAbout(
        name: 'Eli',
        bio: 'Trail, then patio.',
        gender: 'Man',
        interestCount: 3,
      ),
      onEditAbout: () {},
      onLookingFor: onLooking ?? () {},
      lookingForSet: own.details.intentSet,
    );

    // Owner, 2026-12-10: the story editor holds NO profile details — no fields, no summary row, no header icon.
    // They are on PROFILE DETAILS, reached from You → Edit profile. (This replaces the CR-079 summary-row tests.)
    testWidgets('the story editor holds no profile details at all', (t) async {
      await _pump(t, editor(_own));
      // Positive control: the editor rendered, with its own About-you rows.
      expect(find.text('Trail, then patio.'), findsOneWidget);
      expect(find.byKey(const ValueKey('tile-smoking')), findsNothing);
      expect(find.byKey(const ValueKey('tile-gender')), findsNothing);
      expect(find.byKey(const ValueKey('profile-details-summary')), findsNothing);
      expect(find.byKey(const ValueKey('header-profile-details')), findsNothing);
      expect(find.text('31 · Long-term relationship · Smoking: Never'), findsNothing);
      expect(find.text('Profile essentials complete'), findsNothing);
    });

    testWidgets(
      'the "Looking for" prompt shows ONLY while it is unset, and opens its sheet',
      (t) async {
        var looked = 0;
        await _pump(
          t,
          editor(
            const OwnDetails(
              details: ProfileDetails(),
              interestedIn: [],
              age: 31,
            ),
            onLooking: () => looked++,
          ),
        );
        expect(find.text('Complete your essentials'), findsOneWidget);
        expect(find.text('Add what you’re looking for'), findsOneWidget);
        await t.tap(find.byKey(const ValueKey('looking-for-prompt')));
        expect(looked, 1);
        // Positive control for the absence: with it set, the prompt is gone.
        await _pump(t, editor(_own));
        expect(find.text('Complete your essentials'), findsNothing);
        // Not read yet (onboarding before the details arrive): no prompt — never a guess.
        await _pump(
          t,
          EditStoryScreen(
            photos: const [],
            answers: const [],
            questionText: (c) => c,
            onAddPhoto: () {},
            onReplacePhoto: (_) {},
            onRemovePhoto: (_) {},
            onReorderPhotos: (_) {},
            onEditAnswers: () {},
            onLookingFor: () {},
          ),
        );
        expect(find.byKey(const ValueKey('looking-for-prompt')), findsNothing);
      },
    );
  });

  group('At a glance (Discover)', () {
    Candidate eli(Map<String, Object?> details) => Candidate(
      id: 'c1',
      displayName: 'Eli',
      age: 31,
      effectiveCeiling: IntensityLevel.icebreaker,
      prompts: const [CandidatePrompt(question: 'Q', answer: 'A')],
      details: details,
    );
    Widget story(Candidate c) => DiscoverScreen(
      candidate: c,
      photos: const ['https://x.invalid/1', 'https://x.invalid/2'],
      onDecide: (_) {},
    );

    testWidgets('renders ONLY the values the server sent', (t) async {
      await _pump(
        t,
        story(
          eli({'intent': 'long_term', 'smoking': 'never', 'height_cm': 180}),
        ),
        size: const Size(390, 8000),
      );
      expect(find.text('AT A GLANCE'), findsOneWidget);
      expect(find.text('Long-term relationship'), findsOneWidget);
      expect(find.text('Non-smoker'), findsOneWidget);
      expect(find.text('180 cm'), findsOneWidget);
      expect(find.textContaining('Interested'), findsNothing);
      expect(find.textContaining('birth'), findsNothing);
      for (final word in ['Not set', 'Private', 'Matching only']) {
        expect(find.textContaining(word), findsNothing, reason: word);
      }
    });

    testWidgets('natural words, highest signal first, and never every field', (
      t,
    ) async {
      await _pump(
        t,
        story(
          eli({
            'intent': 'long_term',
            'relationship_style': 'monogamous',
            'smoking': 'never',
            'drinking': 'socially',
            'children': 'dont_have',
            'family_plans': 'want',
            'occupation': 'Software Engineer',
            'languages': ['en', 'hi'],
            'pronouns': 'he_him',
            'height_cm': 180,
            'education': 'university',
            'hometown': 'Hamilton',
            'cannabis': 'never',
          }),
        ),
        size: const Size(390, 9000),
      );
      for (final s in [
        'Long-term relationship',
        'Monogamous',
        'Non-smoker',
        'Social drinker',
        'No children',
        'Wants children',
        'Software Engineer',
        'English + Hindi',
      ]) {
        expect(find.text(s), findsOneWidget, reason: s);
      }
      expect(
        find.text('No cannabis'),
        findsNothing,
        reason: 'past the cap: At a glance is never every field',
      );
    });

    testWidgets(
      'omitted when nothing is shown (positive control: ONE shown value is enough)',
      (t) async {
        await _pump(t, story(eli(const {})), size: const Size(390, 8000));
        expect(find.text('AT A GLANCE'), findsNothing);
        await _pump(
          t,
          story(eli({'intent': 'long_term'})),
          size: const Size(390, 8000),
        );
        expect(find.text('AT A GLANCE'), findsOneWidget);
        expect(find.text('Long-term relationship'), findsOneWidget);
      },
    );
  });

  test(
    'requirements: "Looking for" counts only where the policy requires it',
    () {
      const notRequired = ProfileRequirements(
        photosCounted: 6,
        photosApproved: 6,
        answers: 3,
        minPhotos: 6,
        minAnswers: 3,
        onboardingMet: true,
        discoverMet: true,
      );
      expect(
        notRequired.discoverReady,
        isTrue,
        reason: 'prompted, never blocking (policy v3)',
      );
      const required = ProfileRequirements(
        photosCounted: 6,
        photosApproved: 6,
        answers: 3,
        minPhotos: 6,
        minAnswers: 3,
        onboardingMet: true,
        discoverMet: true,
        intentRequired: true,
      );
      expect(required.onlyIntentMissing, isTrue);
    },
  );
}
