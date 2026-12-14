/// CR-086 (owner, 2026-12-11): the CAMERA behind video verification — opening a camera, the live preview, what the
/// on-device face detector sees, the automatic selfie, and the guided recording.
///
/// [CaptureBackend] is the seam: the screen talks only to it, so the guidance and every failure state are tested
/// with a fake. [CameraCaptureBackend] is the real one: the `camera` plugin plus Google ML Kit's ON-DEVICE face
/// detector (C17 X18 — frames never leave the device through ML Kit). The detector only GUIDES the capture; its
/// output is never sent and never decides anything (rule 6, CR-073).
///
/// Privacy of the captures themselves:
///   * the SELFIE is decoded and re-encoded on the device, so NONE of the camera's metadata (EXIF device, time,
///     orientation tags) is uploaded;
///   * the VIDEO is recorded WITHOUT AUDIO; its container keeps the platform's own technical fields (CR-086 notes it);
///   * every camera stream and controller is stopped on flip, retry, finish and leaving the screen.
library;

import 'dart:async';
import 'dart:io' show Platform;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:camera/camera.dart';
import 'package:flutter/widgets.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';

import 'guidance.dart';

/// A camera the device offers.
class CameraOption {
  const CameraOption({
    required this.id,
    required this.front,
    required this.label,
    this.raw,
  });

  final String id;
  final bool front;

  /// A plain description for the selector ("Front camera", "Back camera", or the system's name on a laptop).
  final String label;
  final Object? raw;
}

/// Why the camera could not be used — each is explained to the person, with a retry.
enum CaptureError {
  noCamera,
  permissionDenied,
  permissionBlocked,
  inUse,
  failed,
}

class CaptureFailure implements Exception {
  const CaptureFailure(this.kind, [this.code]);
  final CaptureError kind;

  /// The camera plugin's own error code — shown ONLY in debug builds, to diagnose a device (never logged).
  final String? code;
}

/// The recorded video.
class RecordedVideo {
  const RecordedVideo({
    required this.bytes,
    required this.contentType,
    required this.duration,
  });
  final Uint8List bytes;
  final String contentType;
  final Duration duration;
}

/// A selfie with its metadata already removed.
class CleanPhoto {
  const CleanPhoto({
    required this.bytes,
    required this.contentType,
    required this.width,
    required this.height,
  });
  final Uint8List bytes;
  final String contentType;
  final int width;
  final int height;
}

abstract interface class CaptureBackend {
  /// Whether on-device face guidance exists here (Android and iOS). Elsewhere the steps are confirmed by hand.
  bool get guided;

  /// DEBUG BUILDS ONLY: the camera's own numbers (preview size, sensor rotation, frame size, face box), to diagnose a
  /// device whose picture is displaced. Technical facts only — no image, nothing logged or sent.
  String get debugInfo;

  Future<List<CameraOption>> cameras();

  /// Opens [camera] and starts streaming observations. Throws [CaptureFailure].
  Future<void> open(CameraOption camera);

  /// The live preview (mirrored for a front camera, as a mirror is).
  Widget preview();

  /// What the face detector saw, frame by frame, while the camera is open.
  Stream<FaceObservation> get observations;

  Future<CleanPhoto> takeSelfie();
  Future<void> startRecording();
  Future<RecordedVideo> stopRecording();

  /// Stops every stream and releases the camera. Safe to call twice.
  Future<void> close();
}

class CameraCaptureBackend implements CaptureBackend {
  CameraController? _controller;
  FaceDetector? _detector;
  final _out = StreamController<FaceObservation>.broadcast();
  bool _busy = false;
  String _debug = 'no frame yet';

  @override
  String get debugInfo => _debug;
  DateTime _last = DateTime.fromMillisecondsSinceEpoch(0);
  DateTime? _recordingSince;
  CameraDescription? _description;

  @override
  bool get guided => !_isDesktopOrWeb;

  static bool get _isDesktopOrWeb {
    try {
      return !(Platform.isAndroid || Platform.isIOS);
    } catch (_) {
      return true; // web
    }
  }

  @override
  Stream<FaceObservation> get observations => _out.stream;

  @override
  Future<List<CameraOption>> cameras() async {
    try {
      final list = await availableCameras();
      return [
        for (final c in list)
          CameraOption(
            id: c.name,
            front: c.lensDirection == CameraLensDirection.front,
            label: switch (c.lensDirection) {
              CameraLensDirection.front => 'front',
              CameraLensDirection.back => 'back',
              CameraLensDirection.external => c.name,
            },
            raw: c,
          ),
      ];
    } on CameraException catch (e) {
      throw CaptureFailure(_kindOf(e), e.code);
    }
  }

  static CaptureError _kindOf(CameraException e) => switch (e.code) {
    'CameraAccessDenied' => CaptureError.permissionDenied,
    'CameraAccessDeniedWithoutPrompt' ||
    'CameraAccessRestricted' => CaptureError.permissionBlocked,
    'cameraNotReadable' ||
    'CameraAccessInUse' ||
    'cameraInUse' => CaptureError.inUse,
    _ when e.description?.toLowerCase().contains('in use') ?? false =>
      CaptureError.inUse,
    _ => CaptureError.failed,
  };

  @override
  Future<void> open(CameraOption camera) async {
    await close();
    final d = camera.raw! as CameraDescription;
    _description = d;
    final c = CameraController(
      d,
      ResolutionPreset
          .medium, // ~480p: well inside the 25 MB limit for the whole guided sequence
      enableAudio: false, // never audio
      imageFormatGroup: _isDesktopOrWeb
          ? null
          : (Platform.isAndroid
                ? ImageFormatGroup.nv21
                : ImageFormatGroup.bgra8888),
    );
    try {
      await c.initialize();
    } on CameraException catch (e) {
      await c.dispose();
      throw CaptureFailure(_kindOf(e), e.code);
    }
    _controller = c;
    if (guided) {
      _detector = FaceDetector(
        options: FaceDetectorOptions(
          enableClassification: true, // eyes open
          performanceMode: FaceDetectorMode
              .accurate, // Euler Y is reliable only in accurate mode
          minFaceSize: 0.15,
        ),
      );
      await c.startImageStream(_onFrame);
    }
  }

  @override
  Widget preview() {
    final c = _controller;
    if (c == null || !c.value.isInitialized) return const SizedBox.shrink();
    // COVER the viewport, centred: CameraPreview lays itself out at the camera's own aspect (it knows the sensor's
    // orientation — a laptop webcam is landscape, a phone sensor is rotated), and is then scaled evenly from the
    // CENTRE until it fills the box. Sizing it by hand (swapping width and height) assumed a rotated phone sensor and
    // pushed a webcam picture off to one side.
    return LayoutBuilder(
      builder: (context, box) {
        final view = box.maxWidth / box.maxHeight;
        // The preview's shape on a portrait screen: the camera's aspect, inverted when the sensor is rotated.
        final rotated = (_description?.sensorOrientation ?? 0) % 180 != 0;
        final camera = rotated ? 1 / c.value.aspectRatio : c.value.aspectRatio;
        return ClipRect(
          child: OverflowBox(
            maxWidth: double.infinity,
            maxHeight: double.infinity,
            child: SizedBox(
              width: camera > view ? box.maxHeight * camera : box.maxWidth,
              height: camera > view ? box.maxHeight : box.maxWidth / camera,
              // NOT MIRRORED (owner, 2026-12-12): Android draws a front camera as a mirror; it is flipped back so
              // the person sees what the camera sees — the same picture the detector reads.
              child: _description?.lensDirection == CameraLensDirection.front
                  ? Transform.flip(flipX: true, child: CameraPreview(c))
                  : CameraPreview(c),
            ),
          ),
        );
      },
    );
  }

  Future<void> _onFrame(CameraImage image) async {
    final now = DateTime.now();
    if (_busy || now.difference(_last) < const Duration(milliseconds: 120)) {
      return;
    }
    _busy = true;
    _last = now;
    try {
      final input = _inputImage(image);
      if (input == null || _detector == null) return;
      final faces = await _detector!.processImage(input);
      final rotated = (_description?.sensorOrientation ?? 0) % 180 != 0;
      final w = (rotated ? image.height : image.width).toDouble();
      final h = (rotated ? image.width : image.height).toDouble();
      final f = faces.isEmpty ? null : faces.first;
      final ps = _controller?.value.previewSize;
      _debug =
          'preview ${ps?.width.toInt()}x${ps?.height.toInt()} '
          'aspect ${_controller?.value.aspectRatio.toStringAsFixed(3)} '
          'sensor ${_description?.sensorOrientation} ${_description?.lensDirection.name} | '
          'frame ${image.width}x${image.height} fmt ${image.format.group.name} '
          'upright ${w.toInt()}x${h.toInt()} '
          'device ${_controller?.value.deviceOrientation.name} | '
          'face ${f == null ? '-' : '${(f.boundingBox.left / w).toStringAsFixed(2)},${(f.boundingBox.top / h).toStringAsFixed(2)} '
                    '${(f.boundingBox.width / w).toStringAsFixed(2)}x${(f.boundingBox.height / h).toStringAsFixed(2)}'}';
      if (_out.isClosed) return;
      // Measured in the VISIBLE, mirrored-for-front viewport — exactly the picture the person sees.
      final box = f == null
          ? (left: 0.0, top: 0.0, width: 0.0, height: 0.0)
          : toViewport(
              left: f.boundingBox.left / w,
              top: f.boundingBox.top / h,
              width: f.boundingBox.width / w,
              height: f.boundingBox.height / h,
              frameAspect: w / h,
              // The preview is never mirrored (owner, 2026-12-12), so neither are the positions.
              mirror: false,
            );
      _out.add(
        FaceObservation(
          faces: faces.length,
          luminance: _luminance(image),
          left: box.left,
          top: box.top,
          width: box.width,
          height: box.height,
          yaw: f?.headEulerAngleY,
          pitch: f?.headEulerAngleX,
          leftEyeOpen: f?.leftEyeOpenProbability,
          rightEyeOpen: f?.rightEyeOpenProbability,
        ),
      );
    } catch (_) {
      // A frame the detector could not read is skipped; the next one is tried.
    } finally {
      _busy = false;
    }
  }

  InputImage? _inputImage(CameraImage image) {
    final d = _description;
    if (d == null || image.planes.isEmpty) return null;
    final rotation =
        InputImageRotationValue.fromRawValue(d.sensorOrientation) ??
        InputImageRotation.rotation0deg;
    final format = InputImageFormatValue.fromRawValue(image.format.raw);
    if (format == null) return null;
    final plane = image.planes.first;
    return InputImage.fromBytes(
      bytes: plane.bytes,
      metadata: InputImageMetadata(
        size: Size(image.width.toDouble(), image.height.toDouble()),
        rotation: rotation,
        format: format,
        bytesPerRow: plane.bytesPerRow,
      ),
    );
  }

  /// Mean brightness from a sparse sample of the frame (the luma plane on Android; BGRA on iOS).
  double _luminance(CameraImage image) {
    final bytes = image.planes.first.bytes;
    if (bytes.isEmpty) return 128;
    final bgra = image.format.group == ImageFormatGroup.bgra8888;
    var sum = 0.0;
    var n = 0;
    final step = bgra ? 4 * 97 : 97;
    final limit = bgra ? bytes.length - 3 : image.width * image.height;
    for (var i = 0; i < limit && i < bytes.length; i += step) {
      sum += bgra
          ? (0.114 * bytes[i] + 0.587 * bytes[i + 1] + 0.299 * bytes[i + 2])
          : bytes[i];
      n++;
    }
    return n == 0 ? 128 : sum / n;
  }

  @override
  Future<CleanPhoto> takeSelfie() async {
    final c = _controller;
    if (c == null) throw const CaptureFailure(CaptureError.failed);
    try {
      if (c.value.isStreamingImages) await c.stopImageStream();
      final file = await c.takePicture();
      final photo = await _clean(await file.readAsBytes());
      if (guided) await c.startImageStream(_onFrame);
      return photo;
    } on CameraException catch (e) {
      throw CaptureFailure(_kindOf(e), e.code);
    }
  }

  /// Decodes (the decoder applies the orientation) and re-encodes: none of the camera's metadata survives.
  static Future<CleanPhoto> _clean(Uint8List jpeg) async {
    final codec = await ui.instantiateImageCodec(jpeg, targetWidth: 1080);
    final frame = await codec.getNextFrame();
    final img = frame.image;
    final data = await img.toByteData(format: ui.ImageByteFormat.png);
    final out = CleanPhoto(
      bytes: data!.buffer.asUint8List(),
      contentType: 'image/png',
      width: img.width,
      height: img.height,
    );
    img.dispose();
    return out;
  }

  @override
  Future<void> startRecording() async {
    final c = _controller;
    if (c == null) throw const CaptureFailure(CaptureError.failed);
    try {
      if (c.value.isStreamingImages) await c.stopImageStream();
      // The detector keeps guiding from the recording's own frames.
      await c.startVideoRecording(onAvailable: guided ? _onFrame : null);
      _recordingSince = DateTime.now();
    } on CameraException catch (e) {
      throw CaptureFailure(_kindOf(e), e.code);
    }
  }

  @override
  Future<RecordedVideo> stopRecording() async {
    final c = _controller;
    if (c == null) throw const CaptureFailure(CaptureError.failed);
    try {
      final file = await c.stopVideoRecording();
      final bytes = await file.readAsBytes();
      return RecordedVideo(
        bytes: bytes,
        contentType: 'video/mp4',
        duration: DateTime.now().difference(_recordingSince ?? DateTime.now()),
      );
    } on CameraException catch (e) {
      throw CaptureFailure(_kindOf(e), e.code);
    }
  }

  @override
  Future<void> close() async {
    final c = _controller;
    _controller = null;
    if (c != null) {
      try {
        if (c.value.isStreamingImages) await c.stopImageStream();
        if (c.value.isRecordingVideo) await c.stopVideoRecording();
      } catch (_) {}
      await c.dispose();
    }
    await _detector?.close();
    _detector = null;
  }
}
