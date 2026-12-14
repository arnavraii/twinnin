/// CR-086: the capture GUIDANCE — pure logic, exact.
///
///   * framing: light first, then exactly one face, then size, then position;
///   * the selfie fires ONCE, only for a placed, frontal, eyes-open face held long enough;
///   * movements follow the SERVER's order with a return to centre after each, are measured RELATIVE to the person's
///     own baseline, advance only when held, never on the wrong direction, and pause when the face is lost.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:twinnin/features/verification/guidance.dart';

FaceObservation ok({
  double yaw = 0,
  double pitch = 0,
  double eyes = 0.9,
  double lum = 130,
}) => FaceObservation(
  faces: 1,
  luminance: lum,
  left: 0.3,
  top: 0.25,
  width: 0.4,
  height: 0.45,
  yaw: yaw,
  pitch: pitch,
  leftEyeOpen: eyes,
  rightEyeOpen: eyes,
);

void main() {
  final t0 = DateTime(2026, 12, 11, 12);
  DateTime at(int ms) => t0.add(Duration(milliseconds: ms));

  group('framing', () {
    test('light first, then one face, then size, then position', () {
      expect(frame(ok(lum: 30)), FrameHint.tooDark);
      expect(frame(ok(lum: 240)), FrameHint.tooBright);
      expect(
        frame(const FaceObservation(faces: 0, luminance: 130)),
        FrameHint.noFace,
      );
      expect(
        frame(const FaceObservation(faces: 2, luminance: 130, width: 0.4)),
        FrameHint.multipleFaces,
      );
      expect(
        frame(
          const FaceObservation(
            faces: 1,
            luminance: 130,
            left: 0.4,
            top: 0.4,
            width: 0.15,
            height: 0.2,
          ),
        ),
        FrameHint.moveCloser,
      );
      expect(
        frame(
          const FaceObservation(
            faces: 1,
            luminance: 130,
            left: 0.05,
            top: 0.05,
            width: 0.9,
            height: 0.9,
          ),
        ),
        FrameHint.moveBack,
      );
      expect(
        frame(
          const FaceObservation(
            faces: 1,
            luminance: 130,
            left: 0.55,
            top: 0.25,
            width: 0.4,
            height: 0.45,
          ),
        ),
        FrameHint.centre,
      );
      expect(frame(ok()), FrameHint.ok, reason: 'POSITIVE CONTROL');
    });
  });

  group('the automatic selfie', () {
    test(
      'fires ONCE, only after a placed, frontal, eyes-open face is held',
      () {
        final g = SelfieGuide(hold: const Duration(milliseconds: 900));
        expect(g.observe(ok(), at(0)), isFalse);
        expect(g.hint, SelfieHint.hold);
        expect(g.positioned, isTrue, reason: 'the oval turns green while held');
        expect(g.observe(ok(), at(500)), isFalse);
        expect(g.observe(ok(), at(950)), isTrue);
        expect(g.observe(ok(), at(2000)), isFalse, reason: 'never twice');
      },
    );

    test('looking away, closed eyes or poor framing resets the hold', () {
      final g = SelfieGuide(hold: const Duration(milliseconds: 900));
      g.observe(ok(), at(0));
      expect(g.observe(ok(yaw: 25), at(500)), isFalse);
      expect(g.hint, SelfieHint.lookStraight);
      expect(g.observe(ok(eyes: 0.1), at(600)), isFalse);
      expect(g.hint, SelfieHint.openEyes);
      expect(g.observe(ok(lum: 20), at(700)), isFalse);
      expect(g.hint, SelfieHint.frame);
      expect(g.lastFrame, FrameHint.tooDark);
      expect(
        g.observe(ok(), at(800)),
        isFalse,
        reason: 'the hold starts again',
      );
      expect(g.observe(ok(), at(1750)), isTrue);
    });
  });

  group('the guided movements', () {
    test('the SERVER\'s order, each followed by a return to centre', () {
      expect(movesFor(['centre', 'up', 'left', 'down', 'right']), [
        Move.up,
        Move.centre,
        Move.left,
        Move.centre,
        Move.down,
        Move.centre,
        Move.right,
        Move.centre,
      ]);
    });

    MovementGuide calibrated({double baseYaw = 6, double basePitch = -4}) {
      final g = MovementGuide(
        movesFor(['centre', 'left', 'right', 'up', 'down']),
      );
      g.observe(ok(yaw: baseYaw, pitch: basePitch), at(0));
      g.observe(ok(yaw: baseYaw, pitch: basePitch), at(800));
      return g;
    }

    test('the baseline is the person\'s own straight-ahead pose', () {
      final g = calibrated();
      expect(g.phase, MovePhase.moving);
      expect(g.baseYaw, 6);
      expect(g.basePitch, -4);
    });

    test('movement is RELATIVE to the baseline, and must be HELD', () {
      final g = calibrated(baseYaw: 6);
      g.observe(
        ok(yaw: 18, pitch: -4),
        at(1000),
      ); // +12 from baseline: not enough
      expect(g.step, 0);
      g.observe(ok(yaw: 23, pitch: -4), at(1100)); // +17: reached, not yet held
      expect(g.step, 0);
      expect(g.holding, isTrue);
      g.observe(ok(yaw: 23, pitch: -4), at(1600)); // held
      expect(g.step, 1);
      expect(g.current, Move.centre);
    });

    test('the WRONG direction never advances', () {
      final g = calibrated(baseYaw: 0);
      g.observe(ok(yaw: -30), at(1000));
      g.observe(ok(yaw: -30), at(2000));
      expect(g.step, 0, reason: 'asked for left, turned right');
    });

    test('the whole sequence completes, with a timing per step', () {
      final g = calibrated(baseYaw: 0, basePitch: 0);
      var t = 1000;
      void hold(double yaw, double pitch) {
        g.observe(ok(yaw: yaw, pitch: pitch), at(t));
        g.observe(ok(yaw: yaw, pitch: pitch), at(t + 500));
        t += 700;
      }

      hold(20, 0); // left
      hold(0, 0);
      hold(-20, 0); // right
      hold(0, 0);
      hold(0, 14); // up
      hold(0, 0);
      hold(0, -12); // down
      hold(0, 0);
      expect(g.phase, MovePhase.done);
      expect(g.timingsMs, hasLength(8));
      expect(g.progress, 1);
    });

    test('a lost face PAUSES the step; it resumes when the face returns', () {
      final g = calibrated(baseYaw: 0);
      g.observe(const FaceObservation(faces: 0, luminance: 130), at(1000));
      g.observe(const FaceObservation(faces: 0, luminance: 130), at(1700));
      expect(g.phase, MovePhase.paused);
      g.observe(ok(yaw: 0), at(1800));
      expect(g.phase, MovePhase.moving);
      expect(g.step, 0, reason: 'nothing was skipped');
    });

    test('a second face pauses tracking too', () {
      final g = calibrated(baseYaw: 0);
      g.observe(
        const FaceObservation(
          faces: 2,
          luminance: 130,
          yaw: 20,
          pitch: 0,
          width: 0.4,
        ),
        at(1000),
      );
      g.observe(
        const FaceObservation(
          faces: 2,
          luminance: 130,
          yaw: 20,
          pitch: 0,
          width: 0.4,
        ),
        at(1800),
      );
      expect(g.phase, MovePhase.paused);
      expect(g.step, 0);
    });
  });

  group(
    'positions are measured in the VISIBLE viewport (what the person sees)',
    () {
      test(
        'a face centred in the frame stays centred, mirrored or not, cropped or not',
        () {
          for (final aspect in [9 / 16, 3 / 4, 1.0]) {
            for (final mirror in [false, true]) {
              final b = toViewport(
                left: 0.4,
                top: 0.4,
                width: 0.2,
                height: 0.2,
                frameAspect: aspect,
                mirror: mirror,
              );
              expect(
                b.left + b.width / 2,
                closeTo(0.5, 1e-9),
                reason: 'aspect $aspect mirror $mirror',
              );
              expect(
                b.top + b.height / 2,
                closeTo(0.5, 1e-9),
                reason: 'aspect $aspect mirror $mirror',
              );
            }
          }
        },
      );

      test('a front camera is MIRRORED, as its preview is', () {
        final b = toViewport(
          left: 0.1,
          top: 0.4,
          width: 0.2,
          height: 0.2,
          frameAspect: 3 / 4,
          mirror: true,
        );
        expect(
          b.left,
          closeTo(0.7, 1e-9),
          reason: 'on the right of the raw frame = on the left of the mirror',
        );
      });

      test('the hidden part of a cover-cropped frame is removed', () {
        // A tall 9:16 frame in a 3:4 viewport hides the top and bottom: a face at the visible top edge is at 0.
        final visible = (9 / 16) / (3 / 4);
        final cut = (1 - visible) / 2;
        final b = toViewport(
          left: 0.4,
          top: cut,
          width: 0.2,
          height: 0.1,
          frameAspect: 9 / 16,
          mirror: false,
        );
        expect(b.top, closeTo(0, 1e-9));
        expect(
          b.height,
          closeTo(0.1 / visible, 1e-9),
          reason: 'the face looks bigger in the cropped view',
        );
        // A wide 1:1 frame hides the sides.
        final b2 = toViewport(
          left: 0.125,
          top: 0.4,
          width: 0.75,
          height: 0.2,
          frameAspect: 1,
          mirror: false,
        );
        expect(b2.left, closeTo(0, 1e-9));
        expect(b2.width, closeTo(1, 1e-9));
      });
    },
  );
}
