import 'dart:math' as math;

import 'face_gesture.dart';
import 'face_settings.dart';

/// What the camera saw in one frame, reduced to numbers (see
/// `MediaPipeFaceSource`). Everything but [turns] is null without a face.
/// Left and right are the user's own.
class FaceMeasurement {
  const FaceMeasurement({
    this.yaw,
    this.pitch,
    this.smile,
    this.blinkLeft,
    this.blinkRight,
    this.browsUp,
    this.jawOpen,
    this.mouthLeft,
    this.mouthRight,
    this.turns = 0,
  });

  /// No face in the frame.
  static const none = FaceMeasurement();

  /// Head turn in degrees, positive toward the user's left.
  final double? yaw;

  /// Head tilt in degrees, positive up.
  final double? pitch;

  /// Expression scores, 0–1.
  final double? smile;
  final double? blinkLeft;
  final double? blinkRight;
  final double? browsUp;
  final double? jawOpen;
  final double? mouthLeft;
  final double? mouthRight;

  /// Quarter turns the image was rotated to stand upright: it changes when
  /// the device is rotated, and the resting head is learned again.
  final int turns;

  /// The same face seen in a mirrored image, where MediaPipe takes left
  /// for right.
  FaceMeasurement get unmirrored => FaceMeasurement(
    yaw: switch (yaw) {
      final y? => -y,
      null => null,
    },
    pitch: pitch,
    smile: smile,
    blinkLeft: blinkRight,
    blinkRight: blinkLeft,
    browsUp: browsUp,
    jawOpen: jawOpen,
    mouthLeft: mouthRight,
    mouthRight: mouthLeft,
    turns: turns,
  );

  bool get hasFace => yaw != null || smile != null;
}

/// Head turn and tilt, in degrees from the resting head, that count as a
/// full-strength gesture.
const fullYaw = 40.0;
const fullPitch = 30.0;

/// Head movement, in degrees from rest, past which expressions don't count.
const quietYaw = 12.0;
const quietPitch = 10.0;

/// Strength, 0–1, a gesture of [size] (1–6) must reach: 0.20 to 0.85.
double thresholdFor(int size) =>
    0.2 +
    0.13 * (size.clamp(FaceGestureSetup.minSize, FaceGestureSetup.maxSize) - 1);

/// Below this share of its threshold a gesture is back at rest.
const restShare = 0.5;

/// How long the first frames are watched to learn the resting head.
const learnTime = Duration(milliseconds: 500);

/// A head held this long within [steadyRange] degrees of one place, away
/// from its resting one, rests there now (the player sat differently).
const settleTime = Duration(seconds: 3);
const steadyRange = 5.0;

/// How long after that the old resting place still counts: a head that only
/// looked away comes back to it without making the opposite gesture.
const returnTime = Duration(seconds: 30);

/// How far, 0–1, [m] is into gesture [g], with the head measured from the
/// resting [centerYaw] and [centerPitch]. Null without a face.
double? gestureStrength(
  FaceGesture g,
  FaceMeasurement m, {
  double centerYaw = 0,
  double centerPitch = 0,
}) {
  double? scaled(double? v, double full) =>
      v == null ? null : (v / full).clamp(0.0, 1.0);
  final yaw = m.yaw == null ? null : m.yaw! - centerYaw;
  final pitch = m.pitch == null ? null : m.pitch! - centerPitch;
  return switch (g) {
    FaceGesture.turnLeft => scaled(yaw, fullYaw),
    FaceGesture.turnRight => scaled(yaw == null ? null : -yaw, fullYaw),
    FaceGesture.tiltUp => scaled(pitch, fullPitch),
    FaceGesture.tiltDown => scaled(pitch == null ? null : -pitch, fullPitch),
    FaceGesture.smile => scaled(m.smile, 0.9),
    // One eye shut while the other stays open; a blink shuts both and
    // cancels out.
    FaceGesture.winkLeft => _wink(m.blinkLeft, m.blinkRight),
    FaceGesture.winkRight => _wink(m.blinkRight, m.blinkLeft),
    FaceGesture.raiseBrows => scaled(m.browsUp, 0.8),
    FaceGesture.openMouth => scaled(m.jawOpen, 0.8),
    FaceGesture.lipsLeft => scaled(m.mouthLeft, 0.6),
    FaceGesture.lipsRight => scaled(m.mouthRight, 0.6),
  };
}

double? _wink(double? shut, double? other) {
  if (shut == null || other == null) return null;
  if (other > 0.5) return 0;
  return ((shut - other) / 0.8).clamp(0.0, 1.0);
}

/// Turns a stream of [FaceMeasurement]s into gestures. A gesture counts
/// once it reaches its size's threshold and stays there for its hold time,
/// then must go back to rest before it can count again. A gesture already
/// being made when the camera starts doesn't count until it rests.
class FaceGestureDecider {
  final _armed = <FaceGesture, bool>{};
  final _since = <FaceGesture, Duration>{};
  final _strength = <FaceGesture, double>{};

  double? _centerYaw;
  double? _centerPitch;
  Duration? _learnStart;
  int? _turns;
  final _learnYaw = <double>[];
  final _learnPitch = <double>[];

  /// Where the head has been steady, away from rest, and since when.
  ({double yaw, double pitch, Duration since})? _steady;

  /// The resting place before the head settled in another, and when it did.
  ({double yaw, double pitch, Duration at})? _before;

  /// The last frame's strength of [g], 0–1 (0 without a face).
  double strength(FaceGesture g) => _strength[g] ?? 0;

  /// The resting head is known (it is learned from the first frames).
  bool get centered => _centerYaw != null;

  /// Feeds the frame [m] taken at [at] (a monotonic time) and returns the
  /// gestures it completes.
  List<FaceGesture> feed(
    FaceMeasurement m,
    Duration at,
    FaceSettings settings,
  ) {
    if (_turns != null && m.turns != _turns) reset();
    _turns = m.turns;
    if (!m.hasFace) {
      _strength.clear();
      _since.clear();
      return const [];
    }
    if (!_learn(m, at)) return const [];
    final yaw = m.yaw ?? _centerYaw!;
    final pitch = m.pitch ?? _centerPitch!;
    _settle(yaw, pitch, at);
    final headQuiet = _near(yaw, pitch, _centerYaw!, _centerPitch!);
    if (headQuiet) {
      // Follow slow changes in how the head is held.
      _centerYaw = _centerYaw! + (yaw - _centerYaw!) * 0.02;
      _centerPitch = _centerPitch! + (pitch - _centerPitch!) * 0.02;
    }
    final out = <FaceGesture>[];
    for (final g in FaceGesture.values) {
      final s =
          gestureStrength(
            g,
            m,
            centerYaw: _centerYaw!,
            centerPitch: _centerPitch!,
          ) ??
          0;
      _strength[g] = s;
      // A turned or tilted head freezes the expressions: no progress,
      // and no return to rest.
      if (!g.isHead && !headQuiet) {
        _since.remove(g);
        continue;
      }
      final setup = settings[g];
      final threshold = thresholdFor(setup.size);
      if (s < threshold * restShare) {
        _armed[g] = true;
        _since.remove(g);
        continue;
      }
      if (!(_armed[g] ?? false) || s < threshold) {
        _since.remove(g);
        continue;
      }
      final since = _since[g] ??= at;
      final hold = Duration(milliseconds: (setup.hold * 1000).round());
      if (at - since >= hold) {
        _armed[g] = false;
        _since.remove(g);
        out.add(g);
      }
    }
    return out;
  }

  static bool _near(double yaw, double pitch, double toYaw, double toPitch) =>
      (yaw - toYaw).abs() < quietYaw && (pitch - toPitch).abs() < quietPitch;

  /// Moves the resting place to where the head has settled ([settleTime]),
  /// or back to where it was before when it returns there ([returnTime]).
  /// No gesture counts until it has rested again.
  void _settle(double yaw, double pitch, Duration at) {
    if (_near(yaw, pitch, _centerYaw!, _centerPitch!)) {
      _steady = null;
      return;
    }
    final b = _before;
    if (b != null && at - b.at >= returnTime) {
      _before = null;
    } else if (b != null && _near(yaw, pitch, b.yaw, b.pitch)) {
      _before = null;
      return _restAt(b.yaw, b.pitch);
    }
    final s = _steady;
    if (s == null ||
        (yaw - s.yaw).abs() > steadyRange ||
        (pitch - s.pitch).abs() > steadyRange) {
      _steady = (yaw: yaw, pitch: pitch, since: at);
    } else if (at - s.since >= settleTime) {
      _before ??= (yaw: _centerYaw!, pitch: _centerPitch!, at: at);
      _restAt(yaw, pitch);
    }
  }

  void _restAt(double yaw, double pitch) {
    _centerYaw = yaw;
    _centerPitch = pitch;
    _steady = null;
    _armed.clear();
    _since.clear();
  }

  /// Learns the resting head from the first [learnTime] of frames. False
  /// while still learning.
  bool _learn(FaceMeasurement m, Duration at) {
    if (_centerYaw != null) return true;
    final start = _learnStart ??= at;
    if (m.yaw != null) _learnYaw.add(m.yaw!);
    if (m.pitch != null) _learnPitch.add(m.pitch!);
    if (at - start < learnTime) return false;
    double median(List<double> v) {
      if (v.isEmpty) return 0;
      final s = [...v]..sort();
      return s[s.length ~/ 2];
    }

    _centerYaw = median(_learnYaw);
    _centerPitch = median(_learnPitch);
    return true;
  }

  /// Forgets everything: the resting head is learned again and no gesture
  /// counts until it has rested (the camera restarting, a rotation).
  void reset() {
    _armed.clear();
    _since.clear();
    _strength.clear();
    _centerYaw = null;
    _centerPitch = null;
    _learnStart = null;
    _learnYaw.clear();
    _learnPitch.clear();
    _steady = null;
    _before = null;
  }
}

/// Yaw and pitch, in degrees, from a face's 4×4 transformation matrix
/// (column-major), for an image that is not mirrored: yaw is positive
/// toward the user's left and pitch positive up.
({double yaw, double pitch}) headAngles(List<double> m) {
  // The face's forward axis in camera space is the matrix's third column.
  final fx = m[8], fy = m[9], fz = m[10];
  const deg = 180 / math.pi;
  return (
    yaw: math.atan2(fx, fz) * deg,
    pitch: math.atan2(fy, math.sqrt(fx * fx + fz * fz)) * deg,
  );
}
