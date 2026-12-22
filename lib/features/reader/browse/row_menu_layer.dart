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
/// list is covered; it is placed by the height it turns out to have, not
/// [size]'s. One that [fits] stays inside the panel but is placed by its
/// own height too, and is given no more than the panel's, so it must scroll.
/// [height] is the panel's height.
List<Widget> rowMenuLayer({
  required Rect anchor,
  required RenderBox box,
  required double width,
  required double height,
  required Size size,
  required bool wide,
  required VoidCallback onClose,
  required Widget child,
  bool fits = false,
}) {
  final topLeft = box.globalToLocal(anchor.topLeft);
  final bottomRight = box.globalToLocal(anchor.bottomRight);
  final scrim = Positioned.fill(
    child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: onClose),
  );
  if (wide || fits) {
    return [
      scrim,
      Positioned.fill(
        child: CustomSingleChildLayout(
          delegate: _WideMenuLayout(
            right: bottomRight.dx + (wide ? _wideShift : 0),
            buttonTop: topLeft.dy,
            buttonBottom: bottomRight.dy,
            frame: Size(wide ? box.size.width : width, height),
            margin: wide ? 0 : 8,
          ),
          child: child,
        ),
      ),
    ];
  }
  final below = bottomRight.dy + 8 + size.height <= height;
  // Near the bottom it goes above its button, if there is room there.
  final above = !below && topLeft.dy - 8 - size.height >= 0;
  return [
    scrim,
    Positioned(
      left: (bottomRight.dx - size.width).clamp(
        8,
        math.max(8, width - size.width - 8),
      ),
      top: below
          ? bottomRight.dy + 8
          : above
          ? null
          // Room on neither side: as low as it fits, over the button.
          : math.max(8, height - size.height - 8),
      bottom: above ? height - topLeft.dy + 8 : null,
      child: child,
    ),
  ];
}

/// Places a wide menu in [frame] by its own size: its right edge at
/// [right], under the button if it fits there, else above it, else as low
/// as it fits. It is given [frame] less [margin] above and below.
class _WideMenuLayout extends SingleChildLayoutDelegate {
  const _WideMenuLayout({
    required this.right,
    required this.buttonTop,
    required this.buttonBottom,
    required this.frame,
    this.margin = 0,
  });

  final double right;
  final double buttonTop;
  final double buttonBottom;
  final Size frame;
  final double margin;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      BoxConstraints(
        maxWidth: frame.width,
        maxHeight: math.max(0, frame.height - 2 * margin),
      );

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final under = buttonBottom + 8;
    final over = buttonTop - 8 - childSize.height;
    return Offset(
      (right - childSize.width).clamp(
        8,
        math.max(8, frame.width - childSize.width - 8),
      ),
      under + childSize.height <= frame.height
          ? under
          : over >= 0
          ? over
          : math.max(8, frame.height - childSize.height - 8),
    );
  }

  @override
  bool shouldRelayout(_WideMenuLayout old) =>
      right != old.right ||
      buttonTop != old.buttonTop ||
      buttonBottom != old.buttonBottom ||
      frame != old.frame ||
      margin != old.margin;
}

/// Whether a wide menu of [size] fits the popover: its frame [box] (to
/// the screen's edge) and the panel's [height].
bool wideMenuFits(RenderBox box, double height, Size size) =>
    box.size.width >= size.width + 16 && height >= size.height + 16;
