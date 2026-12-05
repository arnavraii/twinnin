/// PhotoGuard's moderation model on the device — CR-068. **The ONLY file that imports `tflite_flutter`.**
///
/// Model: PhotoGuard's pinned OpenNSFW2 weights (Yahoo open_nsfw, ResNet-50 "1by2"), converted UNCHANGED to
/// TensorFlow Lite with float16 weights by `tools/photoguard/export_tflite.py` (`assets/models/photoguard_nsfw_f16.tflite`).
/// Input `[1, 224, 224, 3]` float32, BGR, mean-subtracted; output `[1, 2]` softmax, index 1 = NSFW.
///
/// Preprocessing reproduces PhotoGuard's (`opennsfw2.preprocess_image`, `Preprocessing.YAHOO`): EXIF orientation applied,
/// RGB, resize to 256×256 (aspect not kept, as PIL's `resize` does), a JPEG round trip at quality 75 (PIL's default
/// save), centre crop 224, RGB→BGR, subtract [104, 117, 123]. The 256×256 resize is done BY THE ENGINE'S DECODER
/// (`instantiateImageCodec` with a target size): decoding a 12-megapixel photo at full size in Dart peaked at ~660 MB
/// on the emulator, while the native decoder scales during decode. Parity with the Keras model is checked on the emulator by
/// `integration_test/photoguard_test.dart` against fixtures the host model scored.
///
/// **Local only.** Nothing leaves the device; nothing is logged; the decoded pixels and the score are dropped when the
/// call returns (rule 50). Any failure is `unavailable`, never a block (see `photo_screening.dart`).
library;

import 'dart:isolate';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/services.dart' show rootBundle;
import 'package:image/image.dart' as img;
import 'package:tflite_flutter/tflite_flutter.dart';

import 'photo_screening.dart';

const _asset = 'assets/models/photoguard_nsfw_f16.tflite';
const _size = 224;
const _resize = 256;
const _meanBgr = [104.0, 117.0, 123.0];

class TflitePhotoScreening implements PhotoScreening {
  TflitePhotoScreening();

  Future<IsolateInterpreter>? _loading;

  Future<IsolateInterpreter> _interpreter() => _loading ??= () async {
    final model = await rootBundle.load(_asset);
    final interpreter = Interpreter.fromBuffer(
      model.buffer.asUint8List(model.offsetInBytes, model.lengthInBytes),
      options: InterpreterOptions()..threads = 2,
    );
    // Inference runs on its own isolate: the forward pass (~200 ms on the x86_64 emulator) never stalls the UI.
    return IsolateInterpreter.create(address: interpreter.address);
  }();

  /// The raw NSFW probability, for the emulator measurement only. The app uses [screen].
  Future<double?> score(List<int> bytes) async {
    final codec = await ui.instantiateImageCodec(
      Uint8List.fromList(bytes),
      targetWidth: _resize,
      targetHeight: _resize,
    );
    final ui.Image frame;
    try {
      frame = (await codec.getNextFrame()).image;
    } finally {
      codec.dispose();
    }
    final ByteData? rgba;
    try {
      rgba = await frame.toByteData(format: ui.ImageByteFormat.rawRgba);
    } finally {
      frame.dispose();
    }
    if (rgba == null) return null;
    final pixels = rgba.buffer.asUint8List(
      rgba.offsetInBytes,
      rgba.lengthInBytes,
    );
    final input = await Isolate.run(() => preprocessRgba256(pixels));
    if (input == null) return null;
    final interpreter = await _interpreter();
    final output = [List<double>.filled(2, 0)];
    await interpreter.run(input.reshape([1, _size, _size, 3]), output);
    final nsfw = output[0][1];
    return nsfw.isFinite && nsfw >= 0 && nsfw <= 1 ? nsfw : null;
  }

  @override
  Future<PhotoScreenOutcome> screen(List<int> bytes) async {
    try {
      final nsfw = await score(bytes);
      if (nsfw == null) return PhotoScreenOutcome.unavailable;
      return nsfw >= photoScreenAdvisoryThreshold
          ? PhotoScreenOutcome.mayNotMeetRules
          : PhotoScreenOutcome.clear;
    } catch (_) {
      // Never logged, never surfaced: the human review is the control (photo_screening.dart).
      return PhotoScreenOutcome.unavailable;
    }
  }
}

/// The rest of PhotoGuard's YAHOO preprocessing, from the engine's 256×256 RGBA decode: JPEG round trip (quality 75),
/// centre crop 224, BGR, mean subtracted. Returns a flat `224*224*3` float list, or null if the round trip fails.
Float32List? preprocessRgba256(Uint8List rgba) {
  if (rgba.length != _resize * _resize * 4) return null;
  final decoded = img.Image.fromBytes(
    width: _resize,
    height: _resize,
    bytes: rgba.buffer,
    bytesOffset: rgba.offsetInBytes,
    numChannels: 4,
  );
  final round = img.decodeJpg(
    img.encodeJpg(decoded.convert(numChannels: 3), quality: 75),
  );
  if (round == null) return null;
  const off = (_resize - _size) ~/ 2;
  final out = Float32List(_size * _size * 3);
  var i = 0;
  for (var y = 0; y < _size; y++) {
    for (var x = 0; x < _size; x++) {
      final p = round.getPixel(x + off, y + off);
      out[i++] = p.b.toDouble() - _meanBgr[0];
      out[i++] = p.g.toDouble() - _meanBgr[1];
      out[i++] = p.r.toDouble() - _meanBgr[2];
    }
  }
  return out;
}
