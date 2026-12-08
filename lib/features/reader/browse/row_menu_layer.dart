import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// How far right of its button a wide menu's right edge goes (still kept
/// on screen).
const _wideShift = 120.0;

/// A popover's open row menu, [child] ([size] in size), over a
/// tap-to-close scrim, for the panel's overlays: right-aligned under (or,
/// near the bottom, above) the button at [anchor] (screen rect). [box] is
/// the popover's render box, the overlays' frame; it reaches the screen's
/// right edge. A narrow menu stays inside the panel ([width]); a [wide]
/// one may reach past it toward the screen's edge, and sits further right
/// than its button, out over the space beside the panel, so less of the
/// list is covered. [height] is the panel's height.
List<Widget> rowMenuLayer({
  required Rect anchor,
  required RenderBox box,
  required double width,
  required double height,
  required Size size,
  required bool wide,
  required VoidCallback onClose,
  required Widget child,
}) {
  final topLeft = box.globalToLocal(anchor.topLeft);
  final bottomRight = box.globalToLocal(anchor.bottomRight);
  final below = bottomRight.dy + 8 + size.height <= height;
  final across = wide ? box.size.width : width;
  final right = bottomRight.dx + (wide ? _wideShift : 0);
  return [
    Positioned.fill(
      child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: onClose),
    ),
    Positioned(
      left: (right - size.width).clamp(8, math.max(8, across - size.width - 8)),
      top: below
          ? bottomRight.dy + 8
          // A wide one is never pushed off the top.
          : wide
          ? math.max(8, topLeft.dy - 8 - size.height)
          : null,
      bottom: below || wide ? null : height - topLeft.dy + 8,
      child: child,
    ),
  ];
}

/// Whether a wide menu of [size] fits the popover: its frame [box] (to
/// the screen's edge) and the panel's [height].
bool wideMenuFits(RenderBox box, double height, Size size) =>
    box.size.width >= size.width + 16 && height >= size.height + 16;
