/// CR-086 (owner, 2026-12-11): the GUIDED CAPTURE — the in-app camera for video verification.
///
///   1. **Open camera** (the OS asks for permission only now, never at launch). The front camera is preferred; a
///      camera selector and **Flip camera** switch between every camera the device has (laptops included).
///   2. **The photo.** A face-sized oval and one plain instruction at a time — light, one face, closer/back, centre,
///      look straight, eyes open. When the face is placed and held the oval turns green and the photo is taken
///      AUTOMATICALLY, once. Its metadata is removed on the device.
///   3. **The video.** The person's straight-ahead pose becomes the baseline; then the SERVER's directions in the
///      server's order, each followed by a return to centre, one at a time, the current one highlighted. A step
///      advances only when the movement is detected and held; losing the face pauses it. The whole sequence is ONE
///      recording, without audio.
///   4. **Capture complete — checking your video.** The camera is stopped. Nothing here says the account is verified:
///      completing the movements completes the CAPTURE; a human decides (rule 6, CR-073).
///
/// No camera, permission denied, permission blocked, camera in use, more than one face, poor light and a lost face
/// each have their own plain explanation and a retry. Every camera stream is stopped on flip, retry, finish and
/// leaving. Where on-device guidance does not exist (desktop, web), each step is confirmed with a button instead.
library;

import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart' show Icons;
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/widgets.dart';

import '../../design/components/back.dart';
import '../../design/components/brand_gold.dart';
import '../../design/components/screen.dart';
import '../../design/components/text.dart';
import '../../design/tokens/motion.dart';
import '../../design/surface.dart';
import '../../design/theme.dart';
import '../../design/tokens/colours.dart';
import '../../design/tokens/space.dart';
import '../../design/tokens/typography.dart';
import '../../l10n/app_localizations.dart';
import 'capture_backend.dart';
import 'guidance.dart';

/// What the capture produced: the clean selfie, the guided video, and allow-listed technical facts.
class GuidedCaptureResult {
  const GuidedCaptureResult({
    required this.selfie,
    required this.video,
    required this.meta,
  });
  final CleanPhoto selfie;
  final RecordedVideo video;
  final Map<String, Object> meta;
}

/// The largest video the server accepts (the private bucket's limit).
const int maxVideoBytes = 25 * 1024 * 1024;

enum _Stage { intro, opening, error, selfie, between, video, finishing }

class GuidedCaptureScreen extends StatefulWidget {
  const GuidedCaptureScreen({
    required this.backend,
    required this.prompts,
    required this.onCancel,
    required this.onCaptured,
    super.key,
  });

  final CaptureBackend backend;

  /// The server's prompts: `centre` first, then the four directions in the server's order.
  final List<String> prompts;
  final VoidCallback onCancel;
  final ValueChanged<GuidedCaptureResult> onCaptured;

  @override
  State<GuidedCaptureScreen> createState() => _GuidedCaptureScreenState();
}

class _GuidedCaptureScreenState extends State<GuidedCaptureScreen> {
  _Stage _stage = _Stage.intro;
  CaptureError? _error;
  String? _errorCode; // debug builds only
  List<CameraOption> _cameras = const [];
  CameraOption? _camera;
  StreamSubscription<FaceObservation>? _sub;
  SelfieGuide _selfieGuide = SelfieGuide();
  late MovementGuide _moves = MovementGuide(movesFor(widget.prompts));
  CleanPhoto? _selfie;
  bool _taking = false;
  bool _recording = false;
  int _manualStep = 0; // manual mode only

  CaptureBackend get _b => widget.backend;

  @override
  void dispose() {
    _sub?.cancel();
    unawaited(_b.close()); // stop every stream when leaving
    super.dispose();
  }

  Future<void> _open({CameraOption? which}) async {
    setState(() {
      _stage = _Stage.opening;
      _error = null;
    });
    try {
      final list = await _b.cameras();
      if (list.isEmpty) throw const CaptureFailure(CaptureError.noCamera);
      final cam =
          which ?? list.firstWhere((c) => c.front, orElse: () => list.first);
      await _b.open(cam);
      await _sub?.cancel();
      _sub = _b.observations.listen(_onObservation);
      if (!mounted) return;
      setState(() {
        _cameras = list;
        _camera = cam;
        _selfieGuide = SelfieGuide();
        _stage = _selfie == null ? _Stage.selfie : _Stage.between;
      });
    } on CaptureFailure catch (f) {
      await _b.close();
      if (!mounted) return;
      setState(() {
        _stage = _Stage.error;
        _error = f.kind;
        _errorCode = f.code;
      });
    } catch (e) {
      // Anything the camera stack threw that is not a known failure is still explained, never a blank screen.
      await _b.close();
      if (!mounted) return;
      setState(() {
        _stage = _Stage.error;
        _error = CaptureError.failed;
        _errorCode = e.runtimeType.toString();
      });
    }
  }

  Future<void> _flip() async {
    if (_cameras.length < 2 || _camera == null) return;
    final i = _cameras.indexWhere((c) => c.id == _camera!.id);
    await _switchTo(_cameras[(i + 1) % _cameras.length]);
  }

  Future<void> _switchTo(CameraOption cam) async {
    // A recording in progress is discarded: the guided video is one continuous take from one camera.
    if (_recording) {
      try {
        await _b.stopRecording();
      } catch (_) {}
      _recording = false;
      _moves = MovementGuide(movesFor(widget.prompts));
    }
    await _sub?.cancel();
    await _b.close();
    await _open(which: cam);
  }

  void _onObservation(FaceObservation o) {
    if (!mounted) return;
    final now = DateTime.now();
    if (_stage == _Stage.selfie && !_taking) {
      if (_selfieGuide.observe(o, now)) {
        unawaited(_takeSelfie());
      }
      setState(() {});
    } else if (_stage == _Stage.video && _recording) {
      _moves.observe(o, now);
      if (_moves.phase == MovePhase.done) {
        unawaited(_finish());
      }
      setState(() {});
    }
  }

  Future<void> _takeSelfie() async {
    _taking = true;
    try {
      final photo = await _b.takeSelfie();
      if (!mounted) return;
      setState(() {
        _selfie = photo;
        _stage = _Stage.between;
      });
    } on CaptureFailure catch (f) {
      _fail(f.kind);
    } finally {
      _taking = false;
    }
  }

  Future<void> _startVideo() async {
    _moves = MovementGuide(movesFor(widget.prompts));
    _manualStep = 0;
    try {
      await _b.startRecording();
      if (!mounted) return;
      setState(() {
        _recording = true;
        _stage = _Stage.video;
      });
    } on CaptureFailure catch (f) {
      _fail(f.kind);
    }
  }

  Future<void> _finish() async {
    if (_stage == _Stage.finishing) return;
    setState(() => _stage = _Stage.finishing);
    try {
      final video = await _b.stopRecording();
      _recording = false;
      await _sub?.cancel();
      await _b.close(); // the camera stops as soon as the capture is complete
      if (video.bytes.length > maxVideoBytes) {
        _fail(CaptureError.failed, tooLarge: true);
        return;
      }
      final selfie = _selfie!;
      widget.onCaptured(
        GuidedCaptureResult(
          selfie: selfie,
          video: video,
          meta: {
            'lens': _camera?.front ?? true ? 'front' : 'back',
            'duration_ms': video.duration.inMilliseconds,
            'selfie_width': selfie.width,
            'selfie_height': selfie.height,
            'prompt_timings_ms': _b.guided
                ? List.of(_moves.timingsMs)
                : <int>[],
          },
        ),
      );
    } on CaptureFailure catch (f) {
      _fail(f.kind);
    }
  }

  bool _tooLarge = false;

  void _fail(CaptureError kind, {bool tooLarge = false}) {
    if (!mounted) return;
    unawaited(_b.close());
    setState(() {
      _recording = false;
      _tooLarge = tooLarge;
      _error = kind;
      _stage = _Stage.error;
    });
  }

  /// A full retry: a fresh photo and a fresh video.
  Future<void> _retry() async {
    _selfie = null;
    _tooLarge = false;
    await _open(which: _camera);
  }

  // ---------------------------------------------------------------- copy
  String _frameHint(L10n l10n, FrameHint h) => switch (h) {
    FrameHint.tooDark => l10n.capTooDark,
    FrameHint.tooBright => l10n.capTooBright,
    FrameHint.noFace => l10n.capNoFace,
    FrameHint.multipleFaces => l10n.capMultipleFaces,
    FrameHint.moveCloser => l10n.capMoveCloser,
    FrameHint.moveBack => l10n.capMoveBack,
    FrameHint.centre => l10n.capCentre,
    FrameHint.ok => l10n.capHold,
  };

  String _selfieInstruction(L10n l10n) => switch (_selfieGuide.hint) {
    SelfieHint.frame => _frameHint(l10n, _selfieGuide.lastFrame),
    SelfieHint.lookStraight => l10n.capLookStraight,
    SelfieHint.openEyes => l10n.capOpenEyes,
    SelfieHint.hold || SelfieHint.done => l10n.capHold,
  };

  String _moveText(L10n l10n, Move m) => switch (m) {
    Move.left => l10n.capTurnLeft,
    Move.right => l10n.capTurnRight,
    Move.up => l10n.capTiltUp,
    Move.down => l10n.capTiltDown,
    Move.centre => l10n.capBackToCentre,
  };

  String _videoInstruction(L10n l10n) {
    if (!_b.guided) {
      return _moveText(
        l10n,
        _moves.moves[_manualStep.clamp(0, _moves.moves.length - 1)],
      );
    }
    return switch (_moves.phase) {
      MovePhase.calibrating =>
        _moves.lastFrame == FrameHint.ok
            ? l10n.capCalibrating
            : _frameHint(l10n, _moves.lastFrame),
      MovePhase.paused => l10n.capLost,
      MovePhase.moving => _moveText(l10n, _moves.current!),
      MovePhase.done => l10n.capComplete,
    };
  }

  String _errorText(L10n l10n) {
    if (_tooLarge) return l10n.capErrTooLarge;
    return switch (_error) {
      CaptureError.noCamera => l10n.capErrNoCamera,
      CaptureError.permissionDenied => l10n.capErrDenied,
      CaptureError.permissionBlocked => l10n.capErrBlocked,
      CaptureError.inUse => l10n.capErrInUse,
      _ => l10n.capErrFailed,
    };
  }

  String _cameraLabel(L10n l10n, CameraOption c) => switch (c.label) {
    'front' => l10n.capCameraFront,
    'back' => l10n.capCameraBack,
    final other => other,
  };

  // ---------------------------------------------------------------- build
  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    return TwinninScreen(
      surfaceClass: SurfaceClass.workshop,
      chrome: BackChrome(onBack: widget.onCancel),
      child: ContentColumn(
        child: ListView(
          children: [
            const SizedBox(height: Space.s3),
            ..._content(context, l10n),
            const SizedBox(height: Space.s10),
          ],
        ),
      ),
    );
  }

  List<Widget> _content(BuildContext context, L10n l10n) {
    switch (_stage) {
      case _Stage.intro:
        return [
          Semantics(
            header: true,
            child: TwinninText.displayM(l10n.capIntroTitle),
          ),
          const SizedBox(height: Space.s3),
          BrandText(l10n.capIntroBody, TypeScale.body, BrandGold.textSecondary),
          const SizedBox(height: Space.s6),
          BrandButton(
            key: const ValueKey('cap-open'),
            label: l10n.capOpenCamera,
            onPressed: _open,
          ),
        ];
      case _Stage.opening:
        return [
          Semantics(
            header: true,
            child: TwinninText.displayM(l10n.capIntroTitle),
          ),
        ];
      case _Stage.error:
        return [
          Semantics(
            header: true,
            child: TwinninText.displayM(l10n.capIntroTitle),
          ),
          const SizedBox(height: Space.s4),
          Semantics(
            liveRegion: true,
            child: BrandText(
              _errorText(l10n),
              TypeScale.bodyL,
              BrandGold.light,
              key: const ValueKey('cap-error'),
            ),
          ),
          if (kDebugMode && _errorCode != null) ...[
            const SizedBox(height: Space.s2),
            BrandText(
              'Debug: $_errorCode',
              TypeScale.caption,
              BrandGold.textSecondary,
            ),
          ],
          const SizedBox(height: Space.s5),
          BrandButton(
            key: const ValueKey('cap-retry'),
            label: l10n.capRetry,
            onPressed: _retry,
          ),
        ];
      case _Stage.selfie:
        return [
          Semantics(
            header: true,
            child: TwinninText.title(l10n.capSelfieTitle),
          ),
          const SizedBox(height: Space.s3),
          _viewport(green: _selfieGuide.positioned, direction: null),
          if (kDebugMode) ...[
            const SizedBox(height: Space.s1),
            BrandText(
              _b.debugInfo,
              TypeScale.caption,
              BrandGold.textSecondary,
              key: const ValueKey('cap-debug'),
            ),
          ],
          const SizedBox(height: Space.s3),
          _instruction(
            _b.guided ? _selfieInstruction(l10n) : l10n.capManualHint,
          ),
          if (!_b.guided) ...[
            const SizedBox(height: Space.s3),
            BrandButton(
              key: const ValueKey('cap-take'),
              label: l10n.capTakePhoto,
              onPressed: _taking ? null : _takeSelfie,
            ),
          ],
          ..._cameraControls(l10n),
        ];
      case _Stage.between:
        return [
          Semantics(
            header: true,
            child: TwinninText.title(l10n.capSelfieTaken),
          ),
          const SizedBox(height: Space.s3),
          if (_selfie case final s?)
            Center(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Image.memory(
                  s.bytes,
                  height: 200,
                  fit: BoxFit.cover,
                  semanticLabel: l10n.capSelfieTaken,
                  gaplessPlayback: true,
                ),
              ),
            ),
          const SizedBox(height: Space.s4),
          BrandText(
            l10n.capSelfieNext,
            TypeScale.body,
            BrandGold.textSecondary,
          ),
          const SizedBox(height: Space.s5),
          BrandButton(
            key: const ValueKey('cap-start-video'),
            label: l10n.capStartVideo,
            onPressed: _startVideo,
          ),
          ..._cameraControls(l10n),
        ];
      case _Stage.video:
        final total = _moves.moves.length;
        final done = _b.guided ? _moves.step : _manualStep;
        final current = _b.guided
            ? _moves.current
            : _moves.moves[_manualStep.clamp(0, total - 1)];
        return [
          Semantics(header: true, child: TwinninText.title(l10n.capVideoTitle)),
          const SizedBox(height: Space.s3),
          _viewport(
            green: _b.guided ? _moves.holding : false,
            direction: _b.guided && _moves.phase != MovePhase.moving
                ? null
                : current,
          ),
          const SizedBox(height: Space.s3),
          _instruction(_videoInstruction(l10n)),
          const SizedBox(height: Space.s2),
          _Progress(
            done: done,
            total: total,
            label: l10n.capStepOf(done, total),
          ),
          if (!_b.guided) ...[
            const SizedBox(height: Space.s3),
            BrandButton(
              key: const ValueKey('cap-manual-done'),
              label: l10n.capManualDone,
              onPressed: () {
                if (_manualStep + 1 >= total) {
                  unawaited(_finish());
                } else {
                  setState(() => _manualStep++);
                }
              },
            ),
          ],
          ..._cameraControls(l10n),
        ];
      case _Stage.finishing:
        return [
          Semantics(
            header: true,
            liveRegion: true,
            child: TwinninText.title(
              l10n.capComplete,
              key: const ValueKey('cap-complete'),
            ),
          ),
          const SizedBox(height: Space.s3),
          BrandText(
            l10n.capCompleteBody,
            TypeScale.body,
            BrandGold.textSecondary,
          ),
        ];
    }
  }

  Widget _instruction(String text) => Semantics(
    liveRegion: true,
    child: BrandText(
      text,
      TypeScale.bodyL.copyWith(fontWeight: FontWeight.w600),
      BrandGold.textPrimary,
      align: TextAlign.center,
      key: const ValueKey('cap-instruction'),
    ),
  );

  List<Widget> _cameraControls(L10n l10n) => [
    if (_cameras.length > 1) ...[
      const SizedBox(height: Space.s5),
      BrandButton(
        key: const ValueKey('cap-flip'),
        label: l10n.capFlip,
        kind: BrandButtonKind.outline,
        leading: const Icon(
          Icons.cameraswitch_outlined,
          size: 20,
          color: BrandGold.light,
        ),
        onPressed: _flip,
      ),
      const SizedBox(height: Space.s3),
      // The selector: every camera the device has, the current one marked (shape and word, never colour alone).
      Semantics(
        header: true,
        child: BrandText(
          l10n.capChooseCamera,
          TypeScale.label,
          BrandGold.textSecondary,
        ),
      ),
      const SizedBox(height: Space.s2),
      Wrap(
        spacing: Space.s2,
        runSpacing: Space.s2,
        children: [
          for (final c in _cameras)
            Semantics(
              selected: c.id == _camera?.id,
              button: true,
              label: _cameraLabel(l10n, c),
              excludeSemantics: true,
              child: BrandTap(
                key: ValueKey('cap-camera-${c.id}'),
                radius: BorderRadius.circular(24),
                onTap: c.id == _camera?.id ? null : () => _switchTo(c),
                child: Container(
                  constraints: const BoxConstraints(minHeight: 48),
                  padding: const EdgeInsets.symmetric(
                    horizontal: Space.s4,
                    vertical: Space.s2,
                  ),
                  decoration: BoxDecoration(
                    color: BrandGold.card,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(
                      color: c.id == _camera?.id
                          ? BrandGold.light
                          : BrandGold.cardEdge,
                      width: c.id == _camera?.id ? 2 : 1,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (c.id == _camera?.id) ...[
                        const Icon(
                          Icons.check,
                          size: 18,
                          color: BrandGold.light,
                        ),
                        const SizedBox(width: Space.s1),
                      ],
                      Flexible(
                        child: BrandText(
                          _cameraLabel(l10n, c),
                          TypeScale.label,
                          BrandGold.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    ],
  ];

  Widget _viewport({required bool green, required Move? direction}) {
    final reduce = MotionPolicy.of(context).reduced;
    return AspectRatio(
      aspectRatio: viewportAspect,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Stack(
          fit: StackFit.expand,
          children: [
            const ColoredBox(color: BrandGold.black),
            ExcludeSemantics(child: _b.preview()),
            ExcludeSemantics(
              child: CustomPaint(
                key: ValueKey('cap-oval-${green ? 'green' : 'searching'}'),
                painter: _OvalPainter(green: green),
              ),
            ),
            if (direction != null && direction != Move.centre)
              Align(
                alignment: switch (direction) {
                  Move.left => const Alignment(-0.85, 0),
                  Move.right => const Alignment(0.85, 0),
                  Move.up => const Alignment(0, -0.88),
                  _ => const Alignment(0, 0.88),
                },
                child: ExcludeSemantics(
                  child: _Pulse(
                    still: reduce,
                    child: Icon(
                      switch (direction) {
                        Move.left => Icons.arrow_back_rounded,
                        Move.right => Icons.arrow_forward_rounded,
                        Move.up => Icons.arrow_upward_rounded,
                        _ => Icons.arrow_downward_rounded,
                      },
                      key: ValueKey('cap-arrow-${direction.name}'),
                      size: 44,
                      color: BrandGold.light,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// The face-sized oval: gold while searching, green once the face is placed and held (with a heavier stroke, so the
/// change is not carried by colour alone).
class _OvalPainter extends CustomPainter {
  const _OvalPainter({required this.green});
  final bool green;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromCenter(
      center: Offset(size.width / 2, size.height * 0.47),
      width: size.width * 0.62,
      height: size.height * 0.66,
    );
    canvas.drawOval(
      rect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = green ? 5 : 3
        ..color = green ? States.success.dark : BrandGold.light,
    );
  }

  @override
  bool shouldRepaint(_OvalPainter old) => old.green != green;
}

/// The current direction pulses gently; under reduced motion it simply stands still.
class _Pulse extends StatefulWidget {
  const _Pulse({required this.child, required this.still});
  final Widget child;
  final bool still;

  @override
  State<_Pulse> createState() => _PulseState();
}

class _PulseState extends State<_Pulse> with SingleTickerProviderStateMixin {
  // Created ONLY when it will pulse: under reduced motion there is no controller at all.
  AnimationController? _c;

  @override
  void initState() {
    super.initState();
    if (!widget.still) {
      _c = AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 900),
      )..repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _c?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _c == null
      ? widget.child
      : ScaleTransition(
          scale: Tween(begin: 0.9, end: 1.12).animate(_c!),
          child: widget.child,
        );
}

class _Progress extends StatelessWidget {
  const _Progress({
    required this.done,
    required this.total,
    required this.label,
  });
  final int done;
  final int total;
  final String label;

  @override
  Widget build(BuildContext context) => Semantics(
    label: label,
    excludeSemantics: true,
    child: Row(
      children: [
        for (var i = 0; i < total; i++)
          Expanded(
            child: Container(
              height: 6,
              margin: const EdgeInsets.symmetric(horizontal: 2),
              decoration: BoxDecoration(
                color: i < done ? BrandGold.mid : BrandGold.card,
                borderRadius: BorderRadius.circular(3),
                border: Border.all(color: BrandGold.cardEdge),
              ),
            ),
          ),
        const SizedBox(width: Space.s2),
        BrandText(label, TypeScale.caption, BrandGold.textSecondary),
      ],
    ),
  );
}

/// Bytes helper for tests and fakes.
Uint8List bytesOf(List<int> b) => Uint8List.fromList(b);
