/// Loads the real typefaces before any test runs.
///
/// Without this the test harness falls back to its placeholder font and every
/// golden renders as black boxes — which would make the checkpoint images
/// worthless for reviewing typography, and typography is one of the eight
/// variation levers M3 relies on.
///
/// `flutter_test_config.dart` is picked up automatically by `flutter test`.
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  TestWidgetsFlutterBinding.ensureInitialized();

  await _load('Fraunces', 'assets/fonts/Fraunces.ttf');
  await _load('InstrumentSans', 'assets/fonts/InstrumentSans.ttf');

  // The icon font ships with the SDK rather than the project, so it is found
  // from the `flutter` on PATH. Without it every glyph renders as tofu, and the
  // ruled list's icons are part of what the checkpoint is reviewing.
  final icons = await _materialIcons();
  if (icons != null) await _load('MaterialIcons', icons);

  return testMain();
}

Future<String?> _materialIcons() async {
  final flutterBin = Platform.environment['PATH']
      ?.split(Platform.isWindows ? ';' : ':')
      .map((dir) => Directory(dir))
      .firstWhere(
        (dir) => File(
          '${dir.path}/cache/artifacts/material_fonts/'
          'materialicons-regular.otf',
        ).existsSync(),
        orElse: () => Directory(''),
      );
  if (flutterBin == null || flutterBin.path.isEmpty) return null;
  return '${flutterBin.path}/cache/artifacts/material_fonts/'
      'materialicons-regular.otf';
}

Future<void> _load(String family, String path) async {
  final bytes = await File(path).readAsBytes();
  final loader = FontLoader(family)
    ..addFont(Future.value(ByteData.sublistView(bytes)));
  await loader.load();
}
