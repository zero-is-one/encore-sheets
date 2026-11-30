import 'package:material_ui/material_ui.dart';

import '../reader_models.dart';

/// Where a tap landed: its zone's [action], which [edge] (-1 left, 0
/// centre, 1 right) and, for a top corner shortcut, its [corner] action.
typedef ZoneHit = ({ZoneAction action, int edge, CornerAction? corner});

/// Corner shortcut size, as fractions of the width and height.
const cornerWidth = 0.16;
const cornerHeight = 0.18;

/// The zone of [prefs] under [at] (fractions of the page area). With tap
/// zones off, the edges act like the centre. Corners count only when
/// [cornersActive] and [ReaderPrefs.corners] are on.
ZoneHit hitZone(ReaderPrefs prefs, Offset at, {bool cornersActive = false}) {
  if (cornersActive && prefs.corners && at.dy < cornerHeight) {
    if (at.dx < cornerWidth) {
      return (action: ZoneAction.nothing, edge: -1, corner: prefs.topLeft);
    }
    if (at.dx > 1 - cornerWidth) {
      return (action: ZoneAction.nothing, edge: 1, corner: prefs.topRight);
    }
  }
  final edge = !prefs.tapZones
      ? 0
      : at.dx < prefs.leftEdge
      ? -1
      : at.dx > prefs.rightEdge
      ? 1
      : 0;
  final action = switch (edge) {
    < 0 => prefs.left,
    > 0 => prefs.right,
    _ => prefs.centre,
  };
  return (action: action, edge: edge, corner: null);
}
