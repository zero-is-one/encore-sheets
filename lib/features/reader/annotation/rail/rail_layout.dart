import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// Places the annotation rail anywhere in the area, and its panels beside
/// it on the side with more room.
///
/// [at] is the rail's place as fractions of the room it can move in (the
/// area less [insets] and the rail's own size), so (0, 0) puts it in the
/// top-left corner and (1, 1) in the bottom-right.
class RailLayout extends MultiChildLayoutDelegate {
  RailLayout({required this.at, required this.insets, this.gap = 10});

  static const rail = 'rail';
  static const panels = 'panels';

  final Offset at;
  final EdgeInsets insets;
  final double gap;

  /// The room the rail's corner moves in, for a rail of [railSize].
  static Size room(Size area, EdgeInsets insets, Size railSize) => Size(
    math.max(0, area.width - insets.horizontal - railSize.width),
    math.max(0, area.height - insets.vertical - railSize.height),
  );

  /// The fractions for the edge nearest the rail at [at]: whichever of
  /// left, right, top and bottom is the shortest move.
  static Offset nearestEdge(Offset at, Size room) {
    final moves = <Offset, double>{
      Offset(0, at.dy): at.dx * room.width,
      Offset(1, at.dy): (1 - at.dx) * room.width,
      Offset(at.dx, 0): at.dy * room.height,
      Offset(at.dx, 1): (1 - at.dy) * room.height,
    };
    return moves.entries.reduce((a, b) => b.value < a.value ? b : a).key;
  }

  @override
  void performLayout(Size size) {
    final inner = insets.deflateSize(size);
    final free = Size(math.max(0, inner.width), math.max(0, inner.height));
    final r = layoutChild(rail, BoxConstraints.loose(free));
    final space = room(size, insets, r);
    final left = insets.left + space.width * at.dx;
    final top = insets.top + space.height * at.dy;
    positionChild(rail, Offset(left, top));
    if (!hasChild(panels)) return;

    final leftRoom = left - gap - insets.left;
    final rightRoom = size.width - insets.right - (left + r.width + gap);
    final toLeft = leftRoom > rightRoom;
    final p = layoutChild(
      panels,
      BoxConstraints.loose(
        Size(math.max(0, size.width - insets.horizontal), free.height),
      ),
    );
    // Beside the rail, its middle level with the rail's; where the side
    // is too narrow the panels stay on screen over the rail.
    final x = toLeft ? left - gap - p.width : left + r.width + gap;
    final y = top + r.height / 2 - p.height / 2;
    positionChild(
      panels,
      Offset(
        _fit(x, insets.left, size.width - insets.right - p.width),
        _fit(y, insets.top, size.height - insets.bottom - p.height),
      ),
    );
  }

  static double _fit(double v, double min, double max) =>
      max < min ? min : v.clamp(min, max);

  @override
  bool shouldRelayout(RailLayout old) =>
      old.at != at || old.insets != insets || old.gap != gap;
}
