import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Places the annotation rail anywhere in the area, and its panels beside
/// it on the side with more room, level with [anchor] (the control that
/// opened them) when it's on the rail, else with the rail's middle.
///
/// [at] is the rail's place as fractions of the room it can move in (the
/// area less [insets] and the rail's own size), so (0, 0) puts it in the
/// top-left corner and (1, 1) in the bottom-right.
class RailLayout extends MultiChildLayoutDelegate {
  RailLayout({
    required this.at,
    required this.insets,
    this.anchor,
    this.gap = 10,
  });

  static const rail = 'rail';
  static const panels = 'panels';

  final Offset at;
  final EdgeInsets insets;
  final double gap;

  /// Joined to the [RailAnchor] on the control the panels open from.
  final RailAnchorLink? anchor;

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
    // Beside the rail, its middle level with the control that opened it
    // (or the rail's); where the side is too narrow the panels stay on
    // screen over the rail.
    final x = toLeft ? left - gap - p.width : left + r.width + gap;
    final y = top + (anchor?._middle() ?? r.height / 2) - p.height / 2;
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
      old.at != at ||
      old.insets != insets ||
      old.gap != gap ||
      old.anchor != anchor;
}

/// Joins a [RailLayout] to the [RailAnchor] on the rail, if one is there.
class RailAnchorLink {
  _RenderRailAnchor? _box;

  /// How far down the rail the anchor's middle is, or null when there's
  /// no anchor on the rail. Read once the rail is laid out (so it allows
  /// for the rail's scrolling), walking up to the rail by hand: a layout
  /// may not look up render objects by key, nor ask a grandchild its size.
  double? _middle() {
    final a = _box;
    final h = a?.laidOutHeight;
    if (a == null || h == null || !a.attached) return null;
    final path = <RenderObject>[a];
    while (path.last.parent is! RenderCustomMultiChildLayoutBox) {
      final parent = path.last.parent;
      if (parent == null) return null;
      path.add(parent);
    }
    final m = Matrix4.identity();
    for (var i = path.length - 1; i > 0; i--) {
      // A Transform on the way (the scroll's overscroll stretch) is taken
      // as at rest: it needs sizes not to be read here.
      if (path[i] is RenderTransform) continue;
      path[i].applyPaintTransform(path[i - 1], m);
    }
    return MatrixUtils.transformPoint(m, Offset(0, h / 2)).dy;
  }
}

/// Marks the rail control that opened the panels, so [RailLayout] can set
/// them level with it.
class RailAnchor extends SingleChildRenderObjectWidget {
  const RailAnchor({required this.link, super.child, super.key});

  final RailAnchorLink link;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderRailAnchor(link);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) =>
      (renderObject as _RenderRailAnchor).link = link;
}

/// Tells its [link] where it is, and keeps the height it was last laid
/// out at.
class _RenderRailAnchor extends RenderProxyBox {
  _RenderRailAnchor(this._link);

  RailAnchorLink _link;
  set link(RailAnchorLink to) {
    if (to == _link) return;
    if (_link._box == this) _link._box = null;
    _link = to;
    if (attached) to._box = this;
  }

  double? laidOutHeight;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _link._box = this;
  }

  @override
  void detach() {
    if (_link._box == this) _link._box = null;
    super.detach();
  }

  @override
  void performLayout() {
    super.performLayout();
    laidOutHeight = size.height;
  }
}
