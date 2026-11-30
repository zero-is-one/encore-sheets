import 'dart:math' as math;

import '../reader/settings/app_prefs.dart';

/// A page step from a face gesture.
enum FaceStep { next, previous }

/// What the camera saw in one frame, already reduced to numbers (see
/// `MlKitFaceSource`). Everything is null when no face was found.
class FaceMeasurement {
  const FaceMeasurement({
    this.yaw,
    this.leftEyeOpen,
    this.rightEyeOpen,
    this.mouthOpen,
  });

  /// No face in the frame.
  static const none = FaceMeasurement();

  /// Head turn in degrees about the vertical axis, positive when the
  /// person turns to their own left (ML Kit's Euler Y on the front camera).
  final double? yaw;

  /// Probability, 0–1, that the person's left / right eye is open.
  final double? leftEyeOpen;
  final double? rightEyeOpen;

  /// Gap between the lips over the mouth's width (see [mouthOpenRatio]).
  final double? mouthOpen;

  bool get hasFace =>
      yaw != null ||
      leftEyeOpen != null ||
      rightEyeOpen != null ||
      mouthOpen != null;
}

/// Head turn, in degrees, that counts as a full-strength gesture.
const fullYaw = 40.0;

/// Lip gap over mouth width that counts as a fully open mouth.
const fullMouth = 0.6;

/// Gesture strength, 0–1, that the [FaceTurns.threshold] slider (0–1) asks
/// for: from a light 0.2 to a deliberate 0.9.
double triggerFor(double threshold) => 0.2 + 0.7 * threshold.clamp(0.0, 1.0);

/// How far into a gesture [m] is for [mode]: a signed strength from -1 to 1,
/// positive toward "next" before [FaceTurns.reverse] (head turned right,
/// right eye winked, mouth open). Null without a face or the measurement.
double? gestureStrength(FaceMode mode, FaceMeasurement m) {
  switch (mode) {
    case FaceMode.head:
      final yaw = m.yaw;
      // Positive yaw is a turn to the left: previous.
      return yaw == null ? null : (-yaw / fullYaw).clamp(-1.0, 1.0);
    case FaceMode.wink:
      final l = m.leftEyeOpen;
      final r = m.rightEyeOpen;
      if (l == null || r == null) return null;
      // One eye shut while the other stays open; a blink shuts both and
      // cancels out.
      return (l - r).clamp(-1.0, 1.0);
    case FaceMode.mouth:
      final o = m.mouthOpen;
      return o == null ? null : (o / fullMouth).clamp(0.0, 1.0);
  }
}

/// Lip gap over mouth width from ML Kit's lip contours: the middle of the
/// upper lip's bottom edge to the middle of the lower lip's top edge, over
/// the distance between the contour's ends (the mouth corners). About 0
/// when closed, 0.5 and up when wide open. Null if a contour is too short.
double? mouthOpenRatio(
  List<math.Point<num>> upperLipBottom,
  List<math.Point<num>> lowerLipTop,
) {
  if (upperLipBottom.length < 3 || lowerLipTop.length < 3) return null;
  final width = upperLipBottom.first.distanceTo(upperLipBottom.last);
  if (width <= 0) return null;
  final gap = upperLipBottom[upperLipBottom.length ~/ 2].distanceTo(
    lowerLipTop[lowerLipTop.length ~/ 2],
  );
  return gap / width;
}

/// Turns a stream of [FaceMeasurement]s into page steps: one step per
/// gesture, which must pass the trigger strength, then go back to neutral
/// (under half of it) before another counts, at least [minGap] apart.
class FaceGestureDecider {
  FaceGestureDecider({this.minGap = const Duration(milliseconds: 700)});

  final Duration minGap;

  bool _armed = true;
  Duration? _last;

  /// Signed strength of the last measured frame (see [gestureStrength]).
  double? strength;

  /// Feeds the frame [m] taken at [at] (a monotonic time) and returns the
  /// step it makes, if any.
  FaceStep? feed(
    FaceMeasurement m,
    Duration at, {
    required FaceMode mode,
    required double threshold,
    bool reverse = false,
  }) {
    final s = strength = gestureStrength(mode, m);
    if (s == null) return null;
    final trigger = triggerFor(threshold);
    if (s.abs() < trigger / 2) {
      _armed = true;
      return null;
    }
    if (!_armed || s.abs() < trigger) return null;
    if (_last case final last? when at - last < minGap) return null;
    _armed = false;
    _last = at;
    final forward = s > 0;
    // Open mouth only ever goes forward.
    if (mode == FaceMode.mouth) return FaceStep.next;
    return forward != reverse ? FaceStep.next : FaceStep.previous;
  }

  /// Forgets the last gesture (a new mode, the camera restarting).
  void reset() {
    _armed = true;
    _last = null;
    strength = null;
  }
}
