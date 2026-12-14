/// CR-086: the GUIDED CAPTURE screen, driven by a fake camera.
///
///   * Open camera prefers the FRONT camera; Flip and the selector switch between every camera, stopping the old one;
///   * no camera, permission denied, permission blocked and camera in use are each explained, with a retry;
///   * the oval turns green only for a placed, held face, and the selfie is then taken AUTOMATICALLY, once;
///   * the video follows the server's directions, highlights the current one, pauses when the face is lost, and ends
///     with "Capture complete — checking your video" — never "verified" — handing over the selfie and the video;
///   * every camera is stopped when the screen is left; manual confirmation where guidance does not exist;
///   * small screen at 200 %: no overflow; tap targets and labels.
library;

import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twinnin/design/theme.dart';
import 'package:twinnin/features/verification/capture_backend.dart';
import 'package:twinnin/features/verification/guidance.dart';
import 'package:twinnin/features/verification/guided_capture_screen.dart';
import 'package:twinnin/l10n/app_localizations.dart';

const _front = CameraOption(id: 'f', front: true, label: 'front');
const _back = CameraOption(id: 'b', front: false, label: 'back');

class _Fake implements CaptureBackend {
  _Fake({
    this.list = const [_back, _front],
    this.openError,
    this.guidedHere = true,
  });

  final List<CameraOption> list;
  CaptureError? openError;
  final bool guidedHere;
  final calls = <String>[];
  var _out = StreamController<FaceObservation>.broadcast();

  void see(FaceObservation o) => _out.add(o);

  @override
  bool get guided => guidedHere;

  @override
  String get debugInfo => 'fake';

  @override
  Future<List<CameraOption>> cameras() async => list;

  @override
  Future<void> open(CameraOption camera) async {
    calls.add('open:${camera.id}');
    if (openError != null) throw CaptureFailure(openError!);
    if (_out.isClosed) _out = StreamController<FaceObservation>.broadcast();
  }

  @override
  Widget preview() =>
      const ColoredBox(key: ValueKey('fake-preview'), color: Color(0xFF333333));

  @override
  Stream<FaceObservation> get observations => _out.stream;

  @override
  Future<CleanPhoto> takeSelfie() async {
    calls.add('selfie');
    return CleanPhoto(
      bytes: Uint8List.fromList(_png),
      contentType: 'image/png',
      width: 1,
      height: 1,
    );
  }

  @override
  Future<void> startRecording() async => calls.add('record');

  @override
  Future<RecordedVideo> stopRecording() async {
    calls.add('stop');
    return RecordedVideo(
      bytes: Uint8List.fromList([1, 2, 3]),
      contentType: 'video/mp4',
      duration: const Duration(seconds: 12),
    );
  }

  @override
  Future<void> close() async => calls.add('close');
}

// A 1x1 transparent PNG, so Image.memory can decode the "selfie".
const _png = [
  0x89,
  0x50,
  0x4E,
  0x47,
  0x0D,
  0x0A,
  0x1A,
  0x0A,
  0x00,
  0x00,
  0x00,
  0x0D,
  0x49,
  0x48,
  0x44,
  0x52,
  0x00,
  0x00,
  0x00,
  0x02,
  0x00,
  0x00,
  0x00,
  0x02,
  0x08,
  0x02,
  0x00,
  0x00,
  0x00,
  0xFD,
  0xD4,
  0x9A,
  0x73,
  0x00,
  0x00,
  0x00,
  0x12,
  0x49,
  0x44,
  0x41,
  0x54,
  0x78,
  0x9C,
  0x63,
  0xAC,
  0x88,
  0xB2,
  0x61,
  0x60,
  0x60,
  0x60,
  0x62,
  0x00,
  0x03,
  0x00,
  0x0D,
  0x0E,
  0x01,
  0x12,
  0xA7,
  0xA5,
  0x59,
  0x93,
  0x00,
  0x00,
  0x00,
  0x00,
  0x49,
  0x45,
  0x4E,
  0x44,
  0xAE,
  0x42,
  0x60,
  0x82,
];

FaceObservation _ok({double yaw = 0, double pitch = 0}) => FaceObservation(
  faces: 1,
  luminance: 130,
  left: 0.3,
  top: 0.25,
  width: 0.4,
  height: 0.45,
  yaw: yaw,
  pitch: pitch,
  leftEyeOpen: 0.9,
  rightEyeOpen: 0.9,
);

Future<void> _pump(
  WidgetTester t,
  _Fake b, {
  void Function(GuidedCaptureResult)? onCaptured,
  Size size = const Size(412, 915),
  double scale = 1,
  bool show = true,
  bool reduceMotion = false,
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
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(scale),
          disableAnimations: reduceMotion,
        ),
        child: child!,
      ),
      home: show
          ? GuidedCaptureScreen(
              backend: b,
              prompts: const ['centre', 'left', 'right', 'up', 'down'],
              onCancel: () {},
              onCaptured: onCaptured ?? (_) {},
            )
          : const SizedBox(),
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
  // A camera switch awaits a stream cancel whose future completes on the REAL event loop, which the test's fake clock
  // does not spin: yield to it briefly, then settle.
  for (var i = 0; i < 4; i++) {
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await t.pump();
  }
  await t.pumpAndSettle();
}

/// Feeds the same observation across [ms] milliseconds, frame by frame, with real time passing.
Future<void> _hold(WidgetTester t, _Fake b, FaceObservation o, int ms) async {
  for (var i = 0; i <= ms; i += 150) {
    await t.runAsync(() async {
      b.see(o);
      await Future<void>.delayed(const Duration(milliseconds: 150));
    });
    await t.pump();
  }
}

void main() {
  testWidgets(
    'Open camera prefers the FRONT camera and asks the person to place their face',
    (t) async {
      final b = _Fake();
      await _pump(t, b);
      expect(find.text('A photo, then a short video'), findsOneWidget);
      await _tap(t, find.byKey(const ValueKey('cap-open')));
      expect(
        b.calls,
        contains('open:f'),
        reason: 'front preferred although the back camera is listed first',
      );
      expect(find.text('Step 1 of 2: your photo'), findsOneWidget);
      expect(find.byKey(const ValueKey('fake-preview')), findsOneWidget);
      expect(find.byKey(const ValueKey('cap-oval-searching')), findsOneWidget);
    },
  );

  testWidgets('every failure is explained, with a retry', (t) async {
    for (final (err, text) in [
      (CaptureError.permissionDenied, 'permission to use the camera'),
      (CaptureError.permissionBlocked, 'device settings'),
      (CaptureError.inUse, 'Another app is using the camera'),
      (CaptureError.failed, "couldn't start"),
    ]) {
      final b = _Fake(openError: err);
      await _pump(t, b);
      await _tap(t, find.byKey(const ValueKey('cap-open')));
      expect(find.textContaining(text), findsOneWidget, reason: '$err');
      expect(find.byKey(const ValueKey('cap-retry')), findsOneWidget);
      expect(b.calls, contains('close'), reason: 'a failed camera is released');
    }
    final none = _Fake(list: const []);
    await _pump(t, none);
    await _tap(t, find.byKey(const ValueKey('cap-open')));
    expect(find.textContaining('No camera was found'), findsOneWidget);
    // Retry works once the cause is gone.
    final b = _Fake(openError: CaptureError.permissionDenied);
    await _pump(t, b);
    await _tap(t, find.byKey(const ValueKey('cap-open')));
    b.openError = null;
    await _tap(t, find.byKey(const ValueKey('cap-retry')));
    expect(find.text('Step 1 of 2: your photo'), findsOneWidget);
  });

  testWidgets(
    'Flip and the selector switch cameras, stopping the old one first',
    (t) async {
      final b = _Fake();
      await _pump(t, b);
      await _tap(t, find.byKey(const ValueKey('cap-open')));
      b.calls.clear();
      await _tap(t, find.byKey(const ValueKey('cap-flip')));
      expect(b.calls.first, 'close');
      expect(b.calls, contains('open:b'));
      expect(
        t.getSemantics(find.byKey(const ValueKey('cap-camera-b'))),
        isSemantics(isSelected: true, isButton: true),
      );
      b.calls.clear();
      await _tap(t, find.byKey(const ValueKey('cap-camera-f')));
      expect(b.calls, ['close', 'open:f']);
    },
  );

  testWidgets(
    'hints guide one thing at a time; a held, placed face turns the oval green and takes the photo ONCE',
    (t) async {
      final b = _Fake();
      await _pump(t, b);
      await _tap(t, find.byKey(const ValueKey('cap-open')));
      await _hold(t, b, const FaceObservation(faces: 0, luminance: 20), 150);
      expect(find.textContaining('Too dark'), findsOneWidget);
      await _hold(
        t,
        b,
        const FaceObservation(faces: 2, luminance: 130, width: 0.4),
        150,
      );
      expect(find.text('Only you should be in the frame'), findsOneWidget);
      await _hold(t, b, _ok(yaw: 25), 150);
      expect(find.text('Look straight at the camera'), findsOneWidget);
      await _hold(t, b, _ok(), 1200);
      await t.pumpAndSettle();
      expect(b.calls.where((c) => c == 'selfie'), hasLength(1));
      expect(find.text('Photo taken'), findsWidgets);
      expect(find.byKey(const ValueKey('cap-start-video')), findsOneWidget);
    },
  );

  testWidgets(
    'the video follows the server\'s directions, pauses when the face is lost, and ends with '
    '"Capture complete — checking your video", never "verified"',
    (t) async {
      final b = _Fake();
      GuidedCaptureResult? got;
      await _pump(t, b, onCaptured: (r) => got = r);
      await _tap(t, find.byKey(const ValueKey('cap-open')));
      await _hold(t, b, _ok(), 1200);
      await t.pumpAndSettle();
      await _tap(t, find.byKey(const ValueKey('cap-start-video')));
      expect(b.calls, contains('record'));
      expect(find.text('Step 2 of 2: your video'), findsOneWidget);
      await _hold(t, b, _ok(), 900); // baseline
      expect(find.text('Turn your head left'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('cap-arrow-left')),
        findsOneWidget,
        reason: 'only the current direction',
      );
      expect(find.byKey(const ValueKey('cap-arrow-right')), findsNothing);
      await _hold(t, b, const FaceObservation(faces: 0, luminance: 130), 900);
      expect(find.textContaining('We lost your face'), findsOneWidget);
      for (final (y, p) in [
        (20.0, 0.0),
        (0.0, 0.0),
        (-20.0, 0.0),
        (0.0, 0.0),
        (0.0, 14.0),
        (0.0, 0.0),
        (0.0, -12.0),
        (0.0, 0.0),
      ]) {
        await _hold(t, b, _ok(yaw: y, pitch: p), 600);
      }
      await t.pumpAndSettle();
      expect(
        b.calls,
        containsAllInOrder(['record', 'stop', 'close']),
        reason: 'the camera stops when complete',
      );
      expect(got, isNotNull);
      expect(got!.selfie.contentType, 'image/png');
      expect(got!.video.contentType, 'video/mp4');
      expect(got!.meta['lens'], 'front');
      expect((got!.meta['prompt_timings_ms'] as List).length, 8);
      expect(
        find.textContaining('verified'),
        findsNothing,
        reason: 'completing movements is not verification',
      );
    },
  );

  testWidgets('leaving the screen stops the camera', (t) async {
    final b = _Fake();
    await _pump(t, b);
    await _tap(t, find.byKey(const ValueKey('cap-open')));
    b.calls.clear();
    await _pump(t, b, show: false);
    expect(b.calls, contains('close'));
  });

  testWidgets('where guidance does not exist, each step is confirmed by hand', (
    t,
  ) async {
    final b = _Fake(guidedHere: false);
    GuidedCaptureResult? got;
    // Reduced motion: the current direction stands still instead of pulsing (and the screen can settle).
    await _pump(t, b, onCaptured: (r) => got = r, reduceMotion: true);
    await _tap(t, find.byKey(const ValueKey('cap-open')));
    expect(
      find.textContaining("Automatic guidance isn't available"),
      findsOneWidget,
    );
    await _tap(t, find.byKey(const ValueKey('cap-take')));
    await _tap(t, find.byKey(const ValueKey('cap-start-video')));
    for (var i = 0; i < 8; i++) {
      await _tap(t, find.byKey(const ValueKey('cap-manual-done')));
    }
    expect(got, isNotNull);
  });

  testWidgets('small screen at 200 %: no overflow; tap targets and labels', (
    t,
  ) async {
    final b = _Fake();
    await _pump(t, b, size: const Size(320, 568), scale: 2);
    await _tap(t, find.byKey(const ValueKey('cap-open')));
    for (var i = 0; i < 6; i++) {
      await t.drag(find.byType(Scrollable).first, const Offset(0, -300));
      await t.pumpAndSettle();
    }
    expect(t.takeException(), isNull);
    final handle = t.ensureSemantics();
    await _pump(t, _Fake());
    await _tap(t, find.byKey(const ValueKey('cap-open')));
    await expectLater(t, meetsGuideline(androidTapTargetGuideline));
    await expectLater(t, meetsGuideline(labeledTapTargetGuideline));
    handle.dispose();
  });
}
