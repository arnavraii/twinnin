/// edit_story_test.dart — the unified profile editor (owner's "Unified Profile Experience Redesign", 2026-12-05).
///
///   * EDIT: the shared photo grid (main photo, set as main = full order, remove asks first), answers open the existing
///     question editor, every About-you row opens its existing screen, and each says honestly whether it is SHOWN or
///     PRIVATE; Age is read-only;
///   * CR-075: "Photos: X/6" and "Questions: X/3" are the SERVER's counts; onboarding's Continue waits for the server's
///     "met"; removing a photo at the minimum explains that a replacement is needed; Done (from You) always works;
///   * PREVIEW: the real Discover story built from APPROVED photos only — a waiting photo is never shown as if public,
///     and the editor says how many are waiting; a Secret Spark is never an image there;
///   * the Secret Spark section is separate from the six public photos.
library;

// Rule 58, CR-076 (Chemistry Theatre, owner 2026-12-05): copy renamed — the main photo is the "Opening scene"
// ("Set as opening scene"), and the country step's kicker is "Before we begin". The behaviour asserted is unchanged.
import 'package:flutter/material.dart' show MaterialApp;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twinnin/domain/discovery.dart';
import 'package:twinnin/domain/profile.dart';
import 'package:twinnin/domain/result.dart';
import 'package:twinnin/domain/secret_spark.dart';
import 'package:twinnin/features/account/edit_story_screen.dart';
import 'package:twinnin/features/account/you_routes.dart' show storyPreview;
import 'package:twinnin/features/discovery/discover_screen.dart';
import 'package:twinnin/features/onboarding/profile_controller.dart';
import 'package:twinnin/l10n/app_localizations.dart';

ProfilePhoto _p(String id, MediaState s, int slot) => ProfilePhoto(
  id: id,
  slot: slot,
  url: 'https://example.invalid/$id',
  state: s,
);

final _photos = [
  _p('a', MediaState.approved, 0),
  _p('b', MediaState.approved, 1),
  _p('c', MediaState.pendingReview, 2),
];

const _answers = [PromptAnswer(question: 'ask_me_about', answer: 'Sourdough.')];

Future<void> _pump(WidgetTester t, Widget child) async {
  t.view.physicalSize = const Size(390, 6000);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(
      localizationsDelegates: L10n.localizationsDelegates,
      supportedLocales: L10n.supportedLocales,
      home: child,
    ),
  );
  await t.pump();
}

class _Calls {
  final log = <String>[];
  List<String>? order;
}

ProfileRequirements _req({
  int photos = 3,
  int answers = 1,
  bool finished = true,
}) => ProfileRequirements(
  photosCounted: photos,
  photosApproved: photos,
  answers: answers,
  minPhotos: 6,
  minAnswers: 3,
  onboardingMet: photos >= 6 && answers >= 3,
  discoverMet: photos >= 6 && answers >= 3,
  onboardingCompleted: finished,
);

EditStoryScreen _editor(
  _Calls c, {
  List<ProfilePhoto>? photos,
  WidgetBuilder? preview,
  SecretSparkStatus? secret,
  ProfileRequirements? requirements,
  VoidCallback? onContinue,
  bool canContinue = false,
}) => EditStoryScreen(
  requirements: requirements,
  onContinue: onContinue,
  canContinue: canContinue,
  photos: photos ?? _photos,
  answers: _answers,
  questionText: (_) => 'Ask me about',
  onAddPhoto: () => c.log.add('add'),
  onReplacePhoto: (id) => c.log.add('replace:$id'),
  onRemovePhoto: (id) => c.log.add('remove:$id'),
  onReorderPhotos: (o) => c.order = o,
  onEditAnswers: () => c.log.add('answers'),
  about: const StoryAbout(
    name: 'Alice',
    bio: 'Hi.',
    gender: 'Woman',
    interestCount: 3,
  ),
  onEditAbout: () => c.log.add('about'),
  onInterests: () => c.log.add('interests'),
  onPreferences: () => c.log.add('preferences'),
  onComfort: () => c.log.add('comfort'),
  secret: secret,
  preview: preview,
  onBack: () => c.log.add('back'),
  onDone: () => c.log.add('done'),
);

/// A profile client whose board holds two approved photos and one waiting one.
class _Client implements ProfileClient {
  @override
  Future<Result<OwnPhotoBoard>> photoBoard() async =>
      Result.ok(OwnPhotoBoard(photos: _photos));

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnsupportedError('not used here');
}

void main() {
  testWidgets(
    'photos: Set as main sends the FULL order; Remove asks before anything is removed',
    (t) async {
      final c = _Calls();
      await _pump(t, _editor(c));
      expect(find.text('Opening scene'), findsOneWidget);
      await t.tap(find.bySemanticsLabel(RegExp(r'^Photo 2\.')));
      await t.pumpAndSettle();
      await t.tap(find.text('Set as opening scene'));
      await t.pumpAndSettle();
      expect(c.order, ['b', 'a', 'c']);
      await t.tap(find.bySemanticsLabel(RegExp(r'^Photo 3\.')));
      await t.pumpAndSettle();
      await t.tap(find.text('Remove'));
      await t.pumpAndSettle();
      expect(c.log, isNot(contains('remove:c')));
      expect(find.text('Update your photo?'), findsOneWidget);
      await t.tap(find.text('Remove').last);
      await t.pumpAndSettle();
      expect(c.log, contains('remove:c'));
    },
  );

  testWidgets('answers open the existing question editor', (t) async {
    final c = _Calls();
    await _pump(t, _editor(c));
    await t.tap(find.text('Sourdough.'));
    await t.tap(find.text('Edit, reorder or remove answers'));
    expect(c.log.where((e) => e == 'answers').length, 2);
  });

  testWidgets(
    'About you: each row opens its screen and says honestly whether it is shown or private',
    (t) async {
      final c = _Calls();
      await _pump(t, _editor(c));
      // Rule 58, CR-076 (Chemistry Theatre): About You and What You're Looking For are now EXPANDABLE chapters with a
      // summary; they are opened first. Every row, its screen and its shown/private label are asserted as before.
      // Rule 58, CR-079 Profile Details redesign (owner, 2026-12-10): the structured fields — gender and age among
      // them — moved to the Profile Details panel (tested in about_you_test.dart). The editor keeps the story's own
      // words: Name, About me and Interests, each still opening its screen and saying honestly that it is shown.
      await t.tap(find.text('WHAT YOU’RE LOOKING FOR'));
      await t.pumpAndSettle();
      for (final (row, call) in [
        ('Dating preferences', 'preferences'),
        ('Comfort level', 'comfort'),
        ('Interests', 'interests'),
        ('Name', 'about'),
        ('About me', 'about'),
        ('Approximate distance', 'preferences'),
      ]) {
        c.log.clear();
        await t.tap(find.text(row));
        expect(c.log, [call], reason: row);
      }
      // Preferences and comfort are never served to anyone: PRIVATE. Name, bio and interests are: SHOWN.
      expect(find.text('Private — used for matching'), findsNWidgets(2));
      expect(find.text('Shown on your story'), findsNWidgets(3));
      expect(find.textContaining('never a location'), findsOneWidget);
    },
  );

  // Rule 58, CR-075 (2026-12-05): completion was a SUGGESTION ("x of 7 suggested"). The product owner made six photos and
  // three answers REQUIRED; these tests replace that one. Done from You still works with anything (the server takes an
  // incomplete profile out of Discover; the editor never traps anybody).
  testWidgets(
    "CR-075: the counts are the SERVER's — Photos: X/6, Questions: X/3",
    (t) async {
      final c = _Calls();
      await _pump(t, _editor(c, requirements: _req(photos: 3, answers: 1)));
      expect(find.text('Photos: 3/6'), findsOneWidget);
      expect(find.text('Questions: 1/3'), findsOneWidget);
      expect(find.textContaining('hidden from Discover'), findsOneWidget);
      await t.tap(find.text('Done'));
      expect(c.log, ['done'], reason: 'Done from You always works');
    },
  );

  testWidgets("CR-075: without the server's answer nothing counts as met", (
    t,
  ) async {
    await _pump(t, _editor(_Calls(), photos: const []));
    expect(find.text('Checking your profile…'), findsOneWidget);
    expect(find.textContaining('Photos:'), findsNothing);
  });

  testWidgets(
    'CR-075 ONBOARDING: Continue waits for the server; then it moves on',
    (t) async {
      var moved = 0;
      await _pump(
        t,
        _editor(
          _Calls(),
          requirements: _req(photos: 6, answers: 2, finished: false),
          onContinue: () => moved++,
        ),
      );
      expect(
        find.textContaining('answer 3 questions to finish'),
        findsOneWidget,
      );
      await t.tap(find.text('Continue'), warnIfMissed: false);
      expect(moved, 0, reason: 'two answers: held');
      await _pump(
        t,
        _editor(
          _Calls(),
          requirements: _req(photos: 6, answers: 3, finished: false),
          onContinue: () => moved++,
          canContinue: true,
        ),
      );
      await t.tap(find.text('Continue'));
      expect(moved, 1, reason: 'POSITIVE CONTROL: met, it moves on');
    },
  );

  testWidgets(
    'CR-075: removing a photo at the minimum explains a replacement is needed',
    (t) async {
      final c = _Calls();
      await _pump(
        t,
        _editor(
          c,
          photos: [
            for (var i = 0; i < 6; i++) _p('p$i', MediaState.approved, i),
          ],
          requirements: _req(photos: 6, answers: 3),
        ),
      );
      await t.tap(find.bySemanticsLabel(RegExp(r'^Photo 2\.')));
      await t.pumpAndSettle();
      await t.tap(find.text('Remove'));
      await t.pumpAndSettle();
      expect(
        find.text(
          'Your profile needs 6 photos. Add a replacement to stay in Discover.',
        ),
        findsOneWidget,
      );
      await t.tap(find.text('Remove').last);
      await t.pumpAndSettle();
      expect(c.log, contains('remove:p1'), reason: 'explained, never blocked');
    },
  );

  testWidgets(
    'PREVIEW: approved photos only, and the editor says how many are waiting',
    (t) async {
      final profile = ProfileController(client: _Client());
      await profile.loadPhotos();
      final c = _Calls();
      await _pump(
        t,
        _editor(c, preview: (_) => storyPreview(profile, name: 'Alice')),
      );
      await t.tap(find.text('Preview'));
      await t.pumpAndSettle();
      final discover = t.widget<DiscoverScreen>(find.byType(DiscoverScreen));
      expect(discover.photos, [
        'https://example.invalid/a',
        'https://example.invalid/b',
      ], reason: 'the waiting photo is never shown as if public');
      expect(discover.preview, isTrue, reason: 'nothing can be sparked');
      expect(
        find.text("One photo waiting for review isn't shown here."),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'POSITIVE CONTROL: with no preview builder there is no Preview tab',
    (t) async {
      await _pump(t, _editor(_Calls()));
      expect(find.text('Preview'), findsNothing);
    },
  );

  testWidgets(
    'the Secret Spark section is separate, and never an image in the preview',
    (t) async {
      final c = _Calls();
      await _pump(
        t,
        _editor(
          c,
          secret: const SecretSparkStatus(
            state: SecretSparkState.approved,
            shares: [],
          ),
          preview: (_) => DiscoverScreen(
            candidate: const Candidate(
              id: 'p',
              displayName: 'Alice',
              age: 0,
              effectiveCeiling: IntensityLevel.icebreaker,
              secretSpark: true,
            ),
            photos: const [],
            preview: true,
            embedded: true,
            onDecide: (_) {},
          ),
        ),
      );
      expect(find.text('Secret Spark'), findsOneWidget);
      expect(
        find.text('Opening scene'),
        findsOneWidget,
        reason: 'public photos stay in their own grid',
      );
      await t.tap(find.text('Preview'));
      await t.pumpAndSettle();
      final teaser = find
          .ancestor(
            of: find.text('Secret Spark'),
            matching: find.byType(Container),
          )
          .first;
      expect(
        find.descendant(of: teaser, matching: find.byType(Image)),
        findsNothing,
      );
    },
  );
}
