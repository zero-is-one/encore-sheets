import 'dart:math' as math;

import 'package:flutter/gestures.dart';

import '../../settings/app_prefs.dart';

/// Pencil tilt shading: the stylus laid over draws wider and lighter, like
/// shading with the side of the lead. Tilts are stored 0–1 (0 upright,
/// 1 flat on the glass).

/// Tilt below this (about 30°, how a pen is normally held) draws the
/// normal line.
const tiltDeadZone = 0.35;

/// Widest a fully tilted stroke gets, times the pen width.
const tiltMaxWidth = 3.0;

/// Opacity a fully tilted stroke keeps, times the pen opacity.
const tiltMinOpacity = 0.55;

/// How much shading tilt [t] (0–1) gives, 0–1.
double tiltShade(double t) =>
    ((t - tiltDeadZone) / (1 - tiltDeadZone)).clamp(0.0, 1.0);

/// Width multiplier for tilt [t].
double tiltWidthFactor(double t) => 1 + (tiltMaxWidth - 1) * tiltShade(t);

/// Opacity multiplier for tilt [t].
double tiltOpacityFactor(double t) => 1 - (1 - tiltMinOpacity) * tiltShade(t);

/// The stylus tilt of [e] as 0–1, or null when it isn't a stylus or
/// Settings › Stylus › Tilt is off.
double? stylusTilt(PointerEvent e) {
  if (e.kind != PointerDeviceKind.stylus || !StylusPrefs.shared.tilt) {
    return null;
  }
  return (e.tilt / (math.pi / 2)).clamp(0.0, 1.0);
}

/// The stylus pressure of [e] as 0–1 (0.5 when it isn't a stylus). How
/// much it changes the width is Settings › Annotation › Variable width,
/// and each saved pen can ignore it.
double stylusPressure(PointerEvent e) {
  if (e.kind != PointerDeviceKind.stylus) {
    return 0.5;
  }
  final range = e.pressureMax - e.pressureMin;
  return range <= 0
      ? 0.5
      : ((e.pressure - e.pressureMin) / range).clamp(0.0, 1.0);
}
