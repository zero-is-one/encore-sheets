import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Lays [child] ([width] wide) beside [anchor], a point on screen: to its
/// right when there's room, else to its left, else centered over it; kept
/// inside [margin]. With no anchor it sits at the top end. Fills its
/// parent, which should cover the screen.
class BesidePopover extends StatelessWidget {
  const BesidePopover({
    required this.anchor,
    required this.margin,
    required this.child,
    this.width = 380,
    super.key,
  });

  final Offset? anchor;
  final EdgeInsets margin;
  final double width;
  final Widget child;

  @override
  Widget build(BuildContext context) => CustomSingleChildLayout(
    delegate: _Beside(
      anchor: anchor,
      margin: margin,
      width: width,
      rtl: Directionality.of(context) == TextDirection.rtl,
    ),
    child: child,
  );
}

class _Beside extends SingleChildLayoutDelegate {
  _Beside({
    required this.anchor,
    required this.margin,
    required this.width,
    required this.rtl,
  });

  final Offset? anchor;
  final EdgeInsets margin;
  final double width;
  final bool rtl;

  /// How far from the anchor the popover's edge sits, across and up.
  static const _gap = 28.0;
  static const _lift = 60.0;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints c) {
    final w = math.max(0.0, math.min(width, c.maxWidth - margin.horizontal));
    return BoxConstraints(
      minWidth: w,
      maxWidth: w,
      maxHeight: math.max(0.0, c.maxHeight - margin.vertical),
    );
  }

  @override
  Offset getPositionForChild(Size size, Size child) {
    final minX = margin.left;
    final maxX = math.max(minX, size.width - margin.right - child.width);
    final minY = margin.top;
    final maxY = math.max(minY, size.height - margin.bottom - child.height);
    final a = anchor;
    if (a == null) return Offset(rtl ? minX : maxX, minY);
    var x = a.dx + _gap;
    if (x > maxX) x = a.dx - _gap - child.width;
    if (x < minX) x = (a.dx - child.width / 2).clamp(minX, maxX);
    return Offset(x, (a.dy - _lift).clamp(minY, maxY));
  }

  @override
  bool shouldRelayout(_Beside old) =>
      old.anchor != anchor ||
      old.margin != margin ||
      old.width != width ||
      old.rtl != rtl;
}
