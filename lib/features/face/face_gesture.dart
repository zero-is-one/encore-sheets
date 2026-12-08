import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/l10n/l10n.dart';

/// The face movements the camera recognizes. Left and right are always the
/// user's own.
enum FaceGesture {
  smile(TablerIcons.mood_smile),
  winkLeft(TablerIcons.eye_closed),
  winkRight(TablerIcons.eye_closed),
  turnLeft(TablerIcons.arrow_left),
  turnRight(TablerIcons.arrow_right),
  tiltUp(TablerIcons.arrow_up),
  tiltDown(TablerIcons.arrow_down),
  raiseBrows(TablerIcons.chevrons_up),
  openMouth(TablerIcons.mood_surprised),
  lipsLeft(TablerIcons.arrow_bar_left),
  lipsRight(TablerIcons.arrow_bar_right);

  const FaceGesture(this.icon);

  final IconData icon;

  /// Head movements; the rest are expressions, which don't count while
  /// the head is turned or tilted.
  bool get isHead =>
      this == turnLeft ||
      this == turnRight ||
      this == tiltUp ||
      this == tiltDown;

  String label(AppLocalizations l10n) => switch (this) {
    smile => l10n.faceGestureSmile,
    winkLeft => l10n.faceGestureWinkLeft,
    winkRight => l10n.faceGestureWinkRight,
    turnLeft => l10n.faceGestureTurnLeft,
    turnRight => l10n.faceGestureTurnRight,
    tiltUp => l10n.faceGestureTiltUp,
    tiltDown => l10n.faceGestureTiltDown,
    raiseBrows => l10n.faceGestureRaiseBrows,
    openMouth => l10n.faceGestureOpenMouth,
    lipsLeft => l10n.faceGestureLipsLeft,
    lipsRight => l10n.faceGestureLipsRight,
  };
}
