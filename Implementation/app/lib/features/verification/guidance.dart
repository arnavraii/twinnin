/// CR-086 (owner, 2026-12-11): the CAPTURE GUIDANCE for video verification — pure logic, no camera.
///
/// It reads what the on-device face detector saw in each frame ([FaceObservation]) and decides only one thing: what
/// the person should do next. **It never decides whether anyone is verified** (rule 6, CR-073): completing the
/// movements means the CAPTURE is complete; a human compares the selfie and the video with the person's photos.
///
///   * [frame] — lighting, exactly one face, size and position inside the oval, in a fixed order of what to fix first.
///   * [SelfieGuide] — a clear, frontal, eyes-open face, held briefly, triggers ONE automatic photo.
///   * [MovementGuide] — the head turns the SERVER asked for, each followed by a return to centre, measured RELATIVE to
///     the person's own straight-ahead baseline so modest, comfortable turns are enough and up/down work reliably. A
///     step advances only when the movement is held briefly; losing the face pauses the step.
///
/// Thresholds are tuned conservatively and live here, in one place; they are capture ergonomics, not a policy.
library;

/// The capture viewport's shape (width / height). The preview is cover-cropped into it, and every face position is
/// measured in THIS visible area — what the person actually sees — never the camera's full, partly hidden frame.
const double viewportAspect = 3 / 4;

/// Maps a face box from the camera's upright frame (normalised 0..1, `frameAspect` = width / height) into the VISIBLE
/// viewport the person sees: removes the part the cover-crop hides, and mirrors a front camera, whose preview is a
/// mirror while the detector reads the unmirrored image.
({double left, double top, double width, double height}) toViewport({
  required double left,
  required double top,
  required double width,
  required double height,
  required double frameAspect,
  required bool mirror,
}) {
  var l = left, t = top, w = width, h = height;
  if (frameAspect > viewportAspect) {
    // The frame is wider than the viewport: its sides are cropped.
    final visible = viewportAspect / frameAspect;
    final cut = (1 - visible) / 2;
    l = (l - cut) / visible;
    w = w / visible;
  } else if (frameAspect < viewportAspect) {
    // The frame is taller: its top and bottom are cropped.
    final visible = frameAspect / viewportAspect;
    final cut = (1 - visible) / 2;
    t = (t - cut) / visible;
    h = h / visible;
  }
  if (mirror) l = 1 - l - w;
  return (left: l, top: t, width: w, height: h);
}

/// What the detector saw in one frame. All geometry is NORMALISED to the VISIBLE viewport (0..1) — see [toViewport].
class FaceObservation {
  const FaceObservation({
    required this.faces,
    required this.luminance,
    this.left = 0,
    this.top = 0,
    this.width = 0,
    this.height = 0,
    this.yaw,
    this.pitch,
    this.leftEyeOpen,
    this.rightEyeOpen,
  });

  /// How many faces are in the frame.
  final int faces;

  /// Mean brightness of the frame, 0 (black) to 255 (white).
  final double luminance;
  final double left;
  final double top;
  final double width;
  final double height;

  /// Head rotation in degrees (the detector's Euler Y and X). Positive yaw = the person turned to THEIR left;
  /// positive pitch = tilted up.
  final double? yaw;
  final double? pitch;
  final double? leftEyeOpen;
  final double? rightEyeOpen;

  double get centreX => left + width / 2;
  double get centreY => top + height / 2;
}

/// The one thing to fix, most important first. [ok] means the face is well placed.
enum FrameHint {
  tooDark,
  tooBright,
  noFace,
  multipleFaces,
  moveCloser,
  moveBack,
  centre,
  ok,
}

const double _minLuminance = 55;
const double _maxLuminance = 215;
const double _minFaceWidth = 0.30;
const double _maxFaceWidth = 0.68;
const double _maxCentreOffset = 0.14;

FrameHint frame(FaceObservation o) {
  if (o.luminance < _minLuminance) return FrameHint.tooDark;
  if (o.luminance > _maxLuminance) return FrameHint.tooBright;
  if (o.faces == 0) return FrameHint.noFace;
  if (o.faces > 1) return FrameHint.multipleFaces;
  if (o.width < _minFaceWidth) return FrameHint.moveCloser;
  if (o.width > _maxFaceWidth) return FrameHint.moveBack;
  if ((o.centreX - 0.5).abs() > _maxCentreOffset ||
      (o.centreY - 0.47).abs() > _maxCentreOffset) {
    return FrameHint.centre;
  }
  return FrameHint.ok;
}

/// Why the selfie is not being taken yet, beyond framing.
enum SelfieHint { frame, lookStraight, openEyes, hold, done }

/// A clear, frontal, eyes-open face held for [hold] triggers exactly ONE photo.
class SelfieGuide {
  SelfieGuide({this.hold = const Duration(milliseconds: 900)});

  final Duration hold;
  DateTime? _since;
  bool _fired = false;
  FrameHint lastFrame = FrameHint.noFace;
  SelfieHint hint = SelfieHint.frame;

  /// True exactly once: when the photo should be taken now.
  bool observe(FaceObservation o, DateTime at) {
    if (_fired) return false;
    lastFrame = frame(o);
    if (lastFrame != FrameHint.ok) {
      _since = null;
      hint = SelfieHint.frame;
      return false;
    }
    if ((o.yaw ?? 99).abs() > 10 || (o.pitch ?? 99).abs() > 10) {
      _since = null;
      hint = SelfieHint.lookStraight;
      return false;
    }
    if ((o.leftEyeOpen ?? 1) < 0.5 || (o.rightEyeOpen ?? 1) < 0.5) {
      _since = null;
      hint = SelfieHint.openEyes;
      return false;
    }
    _since ??= at;
    if (at.difference(_since!) < hold) {
      hint = SelfieHint.hold;
      return false;
    }
    _fired = true;
    hint = SelfieHint.done;
    return true;
  }

  /// The oval turns green while the face is placed and held.
  bool get positioned => hint == SelfieHint.hold || hint == SelfieHint.done;
}

/// One step of the guided movement.
enum Move { left, right, up, down, centre }

/// The guided sequence: the server's directions in the server's order, each followed by a return to centre —
/// e.g. `centre, up, left, down, right` → up, centre, left, centre, down, centre, right, centre.
List<Move> movesFor(List<String> serverPrompts) => [
  for (final p in serverPrompts.skip(1)) ...[
    switch (p) {
      'left' => Move.left,
      'right' => Move.right,
      'up' => Move.up,
      _ => Move.down,
    },
    Move.centre,
  ],
];

/// Where the guided movement stands.
enum MovePhase { calibrating, moving, paused, done }

class MovementGuide {
  MovementGuide(
    this.moves, {
    this.hold = const Duration(milliseconds: 450),
    this.baselineFor = const Duration(milliseconds: 700),
    this.lostAfter = const Duration(milliseconds: 600),
  });

  final List<Move> moves;
  final Duration hold;
  final Duration baselineFor;
  final Duration lostAfter;

  /// Modest, comfortable movements relative to the person's own baseline (degrees).
  static const double turn = 16;
  static const double tiltUp = 11;
  static const double tiltDown = 9;
  static const double centreWithin = 7;

  MovePhase phase = MovePhase.calibrating;
  int step = 0;
  double? baseYaw;
  double? basePitch;
  final List<double> _yaws = [];
  final List<double> _pitches = [];
  DateTime? _calibratingSince;
  DateTime? _holdSince;
  DateTime? _lastSeen;
  FrameHint lastFrame = FrameHint.noFace;

  /// When each step was completed, in milliseconds since the baseline was set (sent as capture metadata).
  final List<int> timingsMs = [];
  DateTime? _baselineAt;

  Move? get current =>
      phase == MovePhase.done || step >= moves.length ? null : moves[step];
  double get progress => moves.isEmpty ? 1 : step / moves.length;

  /// Whether the current target is being held right now (the oval turns green).
  bool holding = false;

  void observe(FaceObservation o, DateTime at) {
    if (phase == MovePhase.done) return;
    lastFrame = frame(o);
    // While moving, a turned head may sit off-centre: only a LOST or crowded face pauses the step.
    final tracked =
        o.faces == 1 &&
        o.yaw != null &&
        o.pitch != null &&
        lastFrame != FrameHint.tooDark &&
        lastFrame != FrameHint.tooBright;
    if (!tracked) {
      holding = false;
      _holdSince = null;
      if (phase == MovePhase.calibrating) {
        _calibratingSince = null;
        _yaws.clear();
        _pitches.clear();
      } else if (_lastSeen == null || at.difference(_lastSeen!) >= lostAfter) {
        phase = MovePhase.paused;
      }
      return;
    }
    _lastSeen = at;

    if (phase == MovePhase.calibrating) {
      // The baseline is the person's own straight-ahead pose, taken while they hold still inside the oval.
      if (lastFrame != FrameHint.ok) {
        _calibratingSince = null;
        _yaws.clear();
        _pitches.clear();
        holding = false;
        return;
      }
      _calibratingSince ??= at;
      _yaws.add(o.yaw!);
      _pitches.add(o.pitch!);
      holding = true;
      if (at.difference(_calibratingSince!) >= baselineFor) {
        baseYaw = _yaws.reduce((a, b) => a + b) / _yaws.length;
        basePitch = _pitches.reduce((a, b) => a + b) / _pitches.length;
        _baselineAt = at;
        phase = MovePhase.moving;
        holding = false;
      }
      return;
    }

    if (phase == MovePhase.paused) phase = MovePhase.moving;
    final dy = o.yaw! - baseYaw!;
    final dp = o.pitch! - basePitch!;
    final reached = switch (current!) {
      Move.left => dy >= turn,
      Move.right => dy <= -turn,
      Move.up => dp >= tiltUp,
      Move.down => dp <= -tiltDown,
      Move.centre => dy.abs() <= centreWithin && dp.abs() <= centreWithin,
    };
    if (!reached) {
      holding = false;
      _holdSince = null;
      return;
    }
    holding = true;
    _holdSince ??= at;
    if (at.difference(_holdSince!) >= hold) {
      timingsMs.add(at.difference(_baselineAt!).inMilliseconds);
      step++;
      _holdSince = null;
      holding = false;
      if (step >= moves.length) phase = MovePhase.done;
    }
  }
}
