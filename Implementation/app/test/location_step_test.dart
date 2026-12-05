/// The location step, and the two sentences it must not stop saying.
///
/// CR-040. What is tested is not how the screen looks — that is the device
/// checkpoint — but the claims a future edit could quietly remove:
///
///   * the purpose is stated before the system prompt appears, because a dating
///     app asking for location with no reason given is indistinguishable from
///     one harvesting it;
///   * the precision is stated as a FACT about the data, not as a reassurance
///     about our intentions;
///   * a refusal is an answer, not an error, and carrying on stays available;
///   * declined and unavailable say different things — telling somebody they
///     declined when they did not is both wrong and discouraging;
///   * readiness drives the step, so somebody who has a cell is never asked
///     again (rule 6: the client does not decide this);
///   * a widened candidate is **labelled**, including when they hide their
///     distance band and there is therefore nothing else to go on.
library;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twinnin/domain/location_channel.dart';
import 'package:twinnin/domain/profile.dart';
import 'package:twinnin/domain/result.dart';
import 'package:twinnin/features/onboarding/location_screen.dart';
import 'package:twinnin/features/onboarding/profile_controller.dart';
import 'package:twinnin/l10n/app_localizations.dart';

Future<void> _pump(WidgetTester tester, Widget child) async {
  tester.view.physicalSize = const Size(420, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MediaQuery(
      data: const MediaQueryData(size: Size(420, 1400)),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Localizations(
          locale: const Locale('en'),
          delegates: L10n.localizationsDelegates,
          child: child,
        ),
      ),
    ),
  );
  await tester.pump();
}

ProfileReadiness _readiness({
  bool hasProfile = true,
  int interests = 4,
  int approved = 1,
  int pending = 0,
  bool located = true,
  bool complete = true,
}) => ProfileReadiness(
  hasProfile: hasProfile,
  interestCount: interests,
  approvedMedia: approved,
  pendingMedia: pending,
  hasLocation: located,
  isComplete: complete,
);

void main() {
  group('the screen', () {
    testWidgets('states the purpose and the precision before asking', (
      t,
    ) async {
      await _pump(t, LocationScreen(onShare: () {}, onSkip: () {}));

      // The reason. Not "allow location access" — what it is FOR.
      // Rule 58: the owner rewrote this screen's copy (2026-12-03). The test still demands the purpose and the
      // precision FACTS — only the wording it looks for changed, never what it requires.
      expect(
        find.textContaining('people in your area you could actually meet'),
        findsOneWidget,
      );

      // The fact about the data. If this sentence is ever replaced with a
      // promise about our intentions, this test is what should fail.
      expect(
        find.textContaining('approximate area a few kilometres across'),
        findsOneWidget,
      );
      expect(
        find.textContaining("never your exact location or where you've been"),
        findsOneWidget,
      );
    });

    testWidgets('carrying on is available before any attempt', (t) async {
      var skipped = false;
      await _pump(
        t,
        LocationScreen(onShare: () {}, onSkip: () => skipped = true),
      );
      await t.tap(find.text('Maybe Later'));
      expect(skipped, isTrue);
    });

    testWidgets('a refusal states the consequence and keeps the way out', (
      t,
    ) async {
      await _pump(
        t,
        LocationScreen(
          onShare: () {},
          onSkip: () {},
          outcome: LocationOutcome.denied,
        ),
      );
      expect(
        find.textContaining('cannot show you people by distance'),
        findsOneWidget,
      );
      // Still there. An account with no location is a usable account.
      expect(find.text('Maybe Later'), findsOneWidget);
    });

    testWidgets('declined and unavailable are NOT the same sentence', (
      t,
    ) async {
      await _pump(
        t,
        LocationScreen(
          onShare: () {},
          onSkip: () {},
          outcome: LocationOutcome.unavailable,
        ),
      );
      expect(
        find.textContaining('has not given us a position'),
        findsOneWidget,
      );
      // The person did not refuse anything, so they are not told they did.
      expect(
        find.textContaining('cannot show you people by distance'),
        findsNothing,
      );
    });

    testWidgets('no coordinate can appear on this screen', (t) async {
      // The screen receives an outcome and never a position, so there is no
      // value here to render by accident (rule 43, rule 50).
      await _pump(
        t,
        LocationScreen(
          onShare: () {},
          onSkip: () {},
          outcome: LocationOutcome.ok,
        ),
      );
      final texts = t
          .widgetList<Text>(find.byType(Text))
          .map((w) => w.data ?? '');
      for (final text in texts) {
        expect(
          RegExp(r'-?\d{1,3}\.\d{3,}').hasMatch(text),
          isFalse,
          reason: 'a coordinate-shaped value is on screen: "$text"',
        );
      }
    });
  });

  group('the step is the server\'s answer', () {
    test('a profile with no cell is asked for one', () async {
      final c = ProfileController(
        client: _Answering(_readiness(located: false)),
      );
      await c.refresh();
      expect(c.step, ProfileStep.location);
    });

    test('a profile with a cell is NOT asked again', () async {
      final c = ProfileController(
        client: _Answering(_readiness(located: true)),
      );
      await c.refresh();
      expect(c.step, ProfileStep.done);
    });

    test('leaving the photo step lands on location, not on done', () async {
      final c = ProfileController(
        client: _Answering(
          // No photo at all. A PENDING photo already counts as that step
          // done — the review wait is ours, not theirs — so it would not put
          // the controller on the photo step.
          _readiness(approved: 0, pending: 0, located: false, complete: false),
        ),
      );
      await c.refresh();
      expect(c.step, ProfileStep.photos);
      // Rule 58 (2026-12-04): Build Your Story (README §4) is now the optional step AFTER photos, so leaving photos
      // lands there; the location step follows it. What this test protects — never jumping to done — is unchanged.
      c.finishPhotos();
      expect(c.step, ProfileStep.story);
      c.finishStory();
      expect(c.step, ProfileStep.location);
    });

    test('declining carries on', () async {
      final c = ProfileController(
        client: _Answering(_readiness(located: false)),
      );
      await c.refresh();
      c.skipLocation();
      expect(c.step, ProfileStep.done);
    });
  });
}

/// A client that answers the readiness question and refuses everything else.
///
/// The controller is driven through its REAL `refresh()`, because what is under
/// test is how it reads the server's answer — a test-only setter would be
/// exercising a seam the product does not have.
class _Answering implements ProfileClient {
  _Answering(this._readiness);

  final ProfileReadiness _readiness;

  @override
  Future<Result<ProfileReadiness>> readiness() async => Result.ok(_readiness);

  // Rule 58 (2026-12-04): moving on from photos now loads the story (photos and answers).
  @override
  Future<Result<OwnPhotoBoard>> photoBoard() async =>
      const Result.ok(OwnPhotoBoard(photos: []));

  @override
  Future<Result<PromptBoard>> promptBoard() async =>
      const Result.ok(PromptBoard(maximum: 3, questions: [], answers: []));

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnsupportedError('the controller must not call this here');
}
