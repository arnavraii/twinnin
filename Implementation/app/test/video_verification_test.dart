/// CR-085 / CR-086 / CR-087: video selfie verification — the person's side.
///
///   * CLOSED: "Not available yet", no consent asked, nothing negative;
///   * BOTH CONSENTS LIVE, as in production (CR-086): verification is required; AI training is OPTIONAL, UNCHECKED by
///     default, sent only when ticked, and never a condition; the reward is described beside it;
///   * the in-app CAMERA flow runs after consent (injected here), and BOTH parts — the selfie and the video — are sent;
///     then "Capture complete — checking your video", never "verified";
///   * kept captures are described plainly, with whether they are allowed for AI training (CR-087);
///   * the DEV-only ERASE (0144) is offered only where the server says so, confirmed once, and starts over;
///   * verified says nothing about age or identity (rule 64); a rejection reads as a sentence; withdrawal is offered
///     while a consent is live and confirmed once (rule 57);
///   * small screen, 200 % text, tap targets and checked semantics.
library;

import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twinnin/design/components/brand_gold.dart';
import 'package:twinnin/design/theme.dart';
import 'package:twinnin/domain/result.dart';
import 'package:twinnin/domain/verification.dart';
import 'package:twinnin/features/verification/capture_backend.dart';
import 'package:twinnin/features/verification/guided_capture_screen.dart';
import 'package:twinnin/features/verification/video_verification_screen.dart';
import 'package:twinnin/l10n/app_localizations.dart';

VerificationStatus _s({
  bool video = true,
  bool offered = true,
  bool reward = false,
  bool verified = false,
  VerificationState state = VerificationState.none,
  bool videoConsent = false,
  bool trainingConsent = false,
  String? reason,
  String? rewardState,
  int kept = 0,
  int allowed = 0,
  bool devErase = false,
}) => VerificationStatus(
  videoAvailable: video,
  trainingOffered: video && offered,
  trainingAvailable: false,
  rewardAvailable: reward,
  photoVerified: verified,
  state: state,
  videoConsent: videoConsent,
  trainingConsent: trainingConsent,
  captureSeconds: 6,
  videoNoticeVersion: 1,
  trainingNoticeVersion: 1,
  rejectReason: reason,
  reward: rewardState,
  capturesKept: kept,
  capturesTrainingAllowed: allowed,
  devErase: devErase,
);

class _Client implements VerificationClient {
  _Client(this.current, {this.startFailure, this.submitGate});

  VerificationStatus current;
  final String? startFailure;
  final Completer<void>? submitGate;
  final calls = <String>[];
  VerificationParts? sent;

  @override
  Future<Result<VerificationStatus>> status() async => Result.ok(current);

  @override
  Future<Result<void>> consent(
    VerificationConsent kind,
    int noticeVersion,
  ) async {
    calls.add('consent:${kind.wire}:$noticeVersion');
    return const Result.ok(null);
  }

  @override
  Future<Result<void>> withdraw(VerificationConsent kind) async {
    calls.add('withdraw:${kind.wire}');
    current = _s(video: current.videoAvailable);
    return const Result.ok(null);
  }

  @override
  Future<Result<VerificationAttempt>> start() async {
    calls.add('start');
    if (startFailure != null) {
      return Result.failure(
        DomainFailure(kind: FailureKind.rejected, code: startFailure!),
      );
    }
    return const Result.ok(
      VerificationAttempt(
        id: 'a1',
        prompts: ['centre', 'up', 'left', 'down', 'right'],
        captureSeconds: 6,
      ),
    );
  }

  @override
  Future<Result<void>> submit(String attemptId, VerificationParts parts) async {
    calls.add('submit:$attemptId');
    sent = parts;
    if (submitGate != null) await submitGate!.future;
    current = _s(
      state: VerificationState.captured,
      videoConsent: true,
      kept: 2,
    );
    return const Result.ok(null);
  }

  @override
  Future<Result<DateTime>> redeemReward() async {
    calls.add('redeem');
    return Result.ok(DateTime(2027, 1, 11));
  }

  @override
  Future<Result<void>> devErase() async {
    calls.add('erase');
    current = _s(devErase: true);
    return const Result.ok(null);
  }
}

/// The camera flow, replaced: it returns a fixed selfie and video (or null when the person backs out).
CaptureFlow _flow({bool cancel = false, List<List<String>>? seen}) =>
    (context, attempt) async {
      seen?.add(attempt.prompts);
      if (cancel) return null;
      return GuidedCaptureResult(
        selfie: CleanPhoto(
          bytes: Uint8List.fromList([1, 2]),
          contentType: 'image/png',
          width: 1,
          height: 1,
        ),
        video: RecordedVideo(
          bytes: Uint8List.fromList([3, 4, 5]),
          contentType: 'video/mp4',
          duration: const Duration(seconds: 14),
        ),
        meta: const {'lens': 'front', 'duration_ms': 14000},
      );
    };

Future<void> _pump(
  WidgetTester t,
  _Client c, {
  CaptureFlow? flow,
  Size size = const Size(412, 915),
  double scale = 1,
}) async {
  t.view.physicalSize = size * 3;
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(
      key: UniqueKey(),
      theme: TwinninTheme.of(Brightness.dark),
      localizationsDelegates: L10n.localizationsDelegates,
      supportedLocales: L10n.supportedLocales,
      locale: const Locale('en', 'CA'),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(scale)),
        child: child!,
      ),
      home: VideoVerificationScreen(
        client: c,
        captureFlow: flow ?? _flow(),
        onBack: () {},
      ),
    ),
  );
  await t.pumpAndSettle();
}

Future<void> _tap(WidgetTester t, Finder f) async {
  if (f.evaluate().isEmpty) {
    await t.scrollUntilVisible(
      f,
      200,
      scrollable: find.byType(Scrollable).first,
    );
  }
  await t.ensureVisible(f);
  await t.pumpAndSettle();
  await t.tap(f);
  await t.pumpAndSettle();
}

void main() {
  test(
    'the server\'s status: read fact by fact; anything unread is CLOSED',
    () {
      final s = VerificationStatus.fromJson({
        'video_available': true,
        'training_offered': true,
        'state': 'captured',
        'video_consent': true,
        'captures_kept': 2,
        'captures_training_allowed': 2,
        'dev_erase': true,
      });
      expect(s.videoAvailable, isTrue);
      expect(s.trainingOffered, isTrue);
      expect(
        s.trainingAvailable,
        isFalse,
        reason: 'offering a consent is not collecting',
      );
      expect(s.pending, isTrue);
      expect(s.capturesTrainingAllowed, 2);
      expect(s.devErase, isTrue);
      expect(
        VerificationStatus.fromJson({'state': 'nonsense'}).state,
        VerificationState.none,
      );
      expect(VerificationStatus.closed.videoAvailable, isFalse);
      expect(VerificationStatus.closed.devErase, isFalse);
    },
  );

  testWidgets('CLOSED: "Not available yet", and no consent is asked', (
    t,
  ) async {
    await _pump(t, _Client(_s(video: false)));
    expect(find.text('Not available yet'), findsOneWidget);
    expect(find.byKey(const ValueKey('consent-video')), findsNothing);
    expect(find.byKey(const ValueKey('verify-continue')), findsNothing);
  });

  testWidgets(
    'BOTH consents live: verification required; training optional, UNCHECKED, never a condition',
    (t) async {
      final c = _Client(_s());
      await _pump(t, c);
      final video = find.byKey(const ValueKey('consent-video'));
      final training = find.byKey(const ValueKey('consent-training'));
      expect(video, findsOneWidget);
      await t.scrollUntilVisible(
        training,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(
        training,
        findsOneWidget,
        reason: 'offered as in production — nothing "for later"',
      );
      expect(
        t.getSemantics(training),
        isSemantics(isChecked: false, hasCheckedState: true),
      );
      await t.scrollUntilVisible(
        find.byKey(const ValueKey('reward-note')),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.byKey(const ValueKey('reward-note')), findsOneWidget);
      await _tap(t, find.byKey(const ValueKey('verify-continue')));
      expect(
        c.calls,
        isEmpty,
        reason: 'nothing is sent before the required consent is ticked',
      );
      await _tap(t, video);
      await _tap(t, find.byKey(const ValueKey('verify-continue')));
      expect(c.calls.first, 'consent:video_verification:1');
      expect(
        c.calls,
        isNot(contains('consent:ai_training:1')),
        reason: 'declining training sends nothing',
      );
      expect(c.calls, contains('start'));
    },
  );

  testWidgets(
    'ticking training sends it SEPARATELY, after the verification consent',
    (t) async {
      final c = _Client(_s());
      await _pump(t, c);
      await _tap(t, find.byKey(const ValueKey('consent-video')));
      await _tap(t, find.byKey(const ValueKey('consent-training')));
      await _tap(t, find.byKey(const ValueKey('verify-continue')));
      expect(c.calls.take(3), [
        'consent:video_verification:1',
        'consent:ai_training:1',
        'start',
      ]);
    },
  );

  testWidgets(
    'the CAMERA flow runs with the server\'s prompts; BOTH parts are sent; never "verified"',
    (t) async {
      final gate = Completer<void>();
      final c = _Client(_s(videoConsent: true), submitGate: gate);
      final seen = <List<String>>[];
      await _pump(t, c, flow: _flow(seen: seen));
      await _tap(t, find.byKey(const ValueKey('verify-continue')));
      expect(seen.single, ['centre', 'up', 'left', 'down', 'right']);
      expect(
        find.text('Capture complete — checking your video'),
        findsOneWidget,
      );
      expect(
        find.textContaining("doesn't verify your account on its own"),
        findsOneWidget,
      );
      gate.complete();
      await t.pumpAndSettle();
      expect(c.calls.last, 'submit:a1');
      expect(c.sent!.selfieType, 'image/png');
      expect(c.sent!.videoType, 'video/mp4');
      expect(c.sent!.video.length, 3);
      expect(find.text("We're reviewing your video"), findsOneWidget);
      expect(find.byKey(const ValueKey('verify-kept')), findsOneWidget);
      expect(find.textContaining('not used for AI training'), findsOneWidget);
    },
  );

  testWidgets(
    'backing out of the camera sends nothing and keeps the consent screen',
    (t) async {
      final c = _Client(_s(videoConsent: true));
      await _pump(t, c, flow: _flow(cancel: true));
      await _tap(t, find.byKey(const ValueKey('verify-continue')));
      expect(c.calls, ['start']);
      expect(find.byKey(const ValueKey('verify-continue')), findsOneWidget);
    },
  );

  testWidgets('kept captures say whether they are allowed for AI training', (
    t,
  ) async {
    await _pump(
      t,
      _Client(
        _s(
          verified: true,
          videoConsent: true,
          trainingConsent: true,
          kept: 2,
          allowed: 2,
        ),
      ),
    );
    expect(
      find.textContaining('you allow them for AI training'),
      findsOneWidget,
    );
  });

  testWidgets(
    'the DEV-only ERASE: offered only where the server says so; confirmed once; starts over',
    (t) async {
      await _pump(
        t,
        _Client(
          _s(state: VerificationState.captured, videoConsent: true, kept: 2),
        ),
      );
      expect(
        find.byKey(const ValueKey('verify-dev-erase')),
        findsNothing,
        reason: 'not offered outside DEV',
      );
      final c = _Client(
        _s(
          state: VerificationState.captured,
          videoConsent: true,
          kept: 2,
          devErase: true,
        ),
      );
      await _pump(t, c);
      await _tap(t, find.byKey(const ValueKey('verify-dev-erase')));
      expect(find.text('Erase your verification?'), findsOneWidget);
      await _tap(t, find.text('Erase'));
      expect(c.calls, ['erase']);
      expect(find.text('Erased. You can verify again.'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('consent-video')),
        findsOneWidget,
        reason: 'back to the start',
      );
    },
  );

  testWidgets(
    'verified says NOTHING about age or identity; withdrawal is confirmed once and sent',
    (t) async {
      final c = _Client(
        _s(
          verified: true,
          videoConsent: true,
          trainingConsent: true,
          state: VerificationState.approved,
        ),
      );
      await _pump(t, c);
      expect(
        find.textContaining('nothing about your age or identity'),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('verify-withdraw-training')),
        findsOneWidget,
      );
      await _tap(t, find.byKey(const ValueKey('verify-withdraw-video')));
      expect(find.text('Withdraw your consent?'), findsOneWidget);
      await _tap(t, find.text('Withdraw'));
      expect(c.calls, ['withdraw:video_verification']);
      expect(find.text('Your consent is withdrawn.'), findsOneWidget);
    },
  );

  testWidgets('an earned reward is offered only while the server offers it', (
    t,
  ) async {
    final c = _Client(
      _s(
        verified: true,
        videoConsent: true,
        reward: true,
        rewardState: 'eligible',
      ),
    );
    await _pump(t, c);
    await _tap(t, find.byKey(const ValueKey('verify-redeem')));
    expect(c.calls, ['redeem']);
    await _pump(
      t,
      _Client(_s(verified: true, videoConsent: true, rewardState: 'eligible')),
    );
    expect(
      find.byKey(const ValueKey('verify-redeem')),
      findsNothing,
      reason: 'reward gate closed',
    );
  });

  testWidgets('a rejection reads as a sentence; a refusal is explained', (
    t,
  ) async {
    await _pump(
      t,
      _Client(
        _s(
          state: VerificationState.rejected,
          reason: 'not_matching',
          videoConsent: true,
        ),
      ),
    );
    expect(find.text("We couldn't verify you this time"), findsOneWidget);
    expect(find.text("The video didn't match your photos."), findsOneWidget);
    await _pump(
      t,
      _Client(_s(videoConsent: true), startFailure: 'no_approved_photo'),
    );
    await _tap(t, find.byKey(const ValueKey('verify-continue')));
    // The refusal is said at the top of the screen.
    await t.scrollUntilVisible(
      find.textContaining('Add an approved photo first'),
      -200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.textContaining('Add an approved photo first'), findsOneWidget);
  });

  for (final (size, scale) in [
    (const Size(320, 568), 1.0),
    (const Size(320, 568), 2.0),
  ]) {
    testWidgets(
      'layout ${size.width.toInt()}x${size.height.toInt()} at ${(scale * 100).toInt()}%: no overflow',
      (t) async {
        await _pump(
          t,
          _Client(_s(reward: true, devErase: true, videoConsent: true)),
          size: size,
          scale: scale,
        );
        for (var i = 0; i < 10; i++) {
          await t.drag(find.byType(Scrollable).first, const Offset(0, -300));
          await t.pumpAndSettle();
        }
        expect(t.takeException(), isNull);
      },
    );
  }

  // REDESIGN (owner, 2026-12-12): a short main screen; every disclosure kept, behind two sheets.
  testWidgets(
    'the main screen is SHORT: no disclosure paragraph on it, and it fits a typical phone',
    (t) async {
      await _pump(t, _Client(_s()));
      for (final long in [
        'A Twinnin reviewer compares it',
        'sensitive personal information',
        'Withdrawing removes Photo verified',
        'marked as allowed for training',
        "can't forget what it learned",
      ]) {
        expect(find.textContaining(long), findsNothing, reason: long);
      }
      expect(
        find.text(
          'Record a short guided video to confirm you match your profile photos.',
        ),
        findsOneWidget,
      );
      expect(find.text('Required'), findsOneWidget);
      expect(
        find.text(
          'Optional · Get 1 month Premium after an approved contribution',
        ),
        findsOneWidget,
      );
      // POSITIVE CONTROL for "fits": Continue is on screen without scrolling on a 412 x 915 phone.
      final cont = t.getRect(find.byKey(const ValueKey('verify-continue')));
      expect(cont.bottom, lessThan(915));
    },
  );

  testWidgets(
    'each link opens ITS disclosure, and closing it leaves the choices as they were',
    (t) async {
      final c = _Client(_s());
      await _pump(t, c);
      await _tap(t, find.byKey(const ValueKey('consent-training')));
      await _tap(t, find.byKey(const ValueKey('disclosure-video')));
      expect(find.byKey(const ValueKey('verify-sheet')), findsOneWidget);
      expect(
        find.textContaining('A Twinnin reviewer compares it'),
        findsOneWidget,
      );
      expect(find.text('What happens to your video'), findsOneWidget);
      expect(
        find.textContaining('Withdrawing removes Photo verified'),
        findsOneWidget,
      );
      expect(
        find.textContaining('marked as allowed for training'),
        findsNothing,
      );
      await _tap(t, find.byKey(const ValueKey('verify-sheet-done')));
      expect(find.byKey(const ValueKey('verify-sheet')), findsNothing);

      await _tap(t, find.byKey(const ValueKey('disclosure-training')));
      expect(
        find.textContaining('marked as allowed for training'),
        findsOneWidget,
      );
      expect(
        find.textContaining("can't forget what it learned"),
        findsOneWidget,
        reason: 'the limit on trained models stays disclosed',
      );
      expect(
        find.textContaining('contributing an approved capture'),
        findsOneWidget,
      );
      expect(find.textContaining('A Twinnin reviewer'), findsNothing);
      await _tap(t, find.byKey(const ValueKey('verify-sheet-done')));

      expect(
        t.getSemantics(find.byKey(const ValueKey('consent-training'))),
        isSemantics(isChecked: true, hasCheckedState: true),
        reason: 'the optional tick survived both sheets',
      );
      expect(
        t.getSemantics(find.byKey(const ValueKey('consent-video'))),
        isSemantics(isChecked: false, hasCheckedState: true),
      );
      expect(c.calls, isEmpty, reason: 'reading a disclosure sends nothing');
    },
  );

  testWidgets(
    'Continue is DISABLED only by the required choice — never by the optional one',
    (t) async {
      await _pump(t, _Client(_s()));
      BrandButton cont() =>
          t.widget<BrandButton>(find.byKey(const ValueKey('verify-continue')));
      expect(cont().onPressed, isNull);
      await _tap(t, find.byKey(const ValueKey('consent-video')));
      expect(cont().onPressed, isNotNull, reason: 'optional left unticked');
      await _tap(t, find.byKey(const ValueKey('consent-training')));
      expect(cont().onPressed, isNotNull);
      await _tap(t, find.byKey(const ValueKey('consent-training')));
      expect(cont().onPressed, isNotNull);
    },
  );

  testWidgets(
    'a consent already recorded is shown TICKED and cannot be unticked here (withdraw is its own button)',
    (t) async {
      await _pump(t, _Client(_s(videoConsent: true, trainingConsent: true)));
      for (final k in ['consent-video', 'consent-training']) {
        expect(
          t.getSemantics(find.byKey(ValueKey(k))),
          isSemantics(
            isChecked: true,
            hasCheckedState: true,
            isEnabled: false,
            hasEnabledState: true,
          ),
          reason: k,
        );
      }
      expect(
        find.byKey(const ValueKey('verify-withdraw-training')),
        findsOneWidget,
      );
    },
  );

  testWidgets('tap targets and labels', (t) async {
    final handle = t.ensureSemantics();
    await _pump(t, _Client(_s()));
    await expectLater(t, meetsGuideline(androidTapTargetGuideline));
    await expectLater(t, meetsGuideline(labeledTapTargetGuideline));
    handle.dispose();
  });
}
