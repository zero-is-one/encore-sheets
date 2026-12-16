import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Places the annotation rail anywhere in the area, and its panels on the
/// side of it with more room (beside an upright rail, above or below a
/// flat one, as [axis] says), level with [anchor] (the control that
/// opened them) when it's on the rail, else with the rail's middle.
///
/// [at] is the rail's place as fractions of the room it can move in (the
/// area less [insets] and the rail's own size), so (0, 0) puts it in the
/// top-left corner and (1, 1) in the bottom-right.
///
/// The [handle] (the tool in hand's `OptionsHandle`) sticks out of the
/// rail [toPage], level with the [anchor].
class RailLayout extends MultiChildLayoutDelegate {
  RailLayout({
    required this.at,
    required this.insets,
    this.axis = Axis.vertical,
    this.anchor,
    this.gap = 10,
    this.toPage = AxisDirection.right,
    this.held,
    this.ends = (start: 0, end: 0),
    super.relayout,
  });

  static const rail = 'rail';
  static const panels = 'panels';
  static const handle = 'handle';

  final Offset at;
  final EdgeInsets insets;

  /// The way the rail runs.
  final Axis axis;
  final double gap;

  /// Joined to the [RailAnchor] on the control the panels open from.
  final RailAnchorLink? anchor;

  /// The side of the rail the [handle] is on.
  final AxisDirection toPage;

  /// Stands for the control with the [anchor]: a new one lays out again.
  final Object? held;

  /// How much of the rail's left (top) and right (bottom) ends doesn't
  /// scroll: a tool scrolled behind them has no [handle].
  final ({double start, double end}) ends;

  /// The room the rail's corner moves in, for a rail of [railSize].
  static Size room(Size area, EdgeInsets insets, Size railSize) => Size(
    math.max(0, area.width - insets.horizontal - railSize.width),
    math.max(0, area.height - insets.vertical - railSize.height),
  );

  @override
  void performLayout(Size size) {
    final inner = insets.deflateSize(size);
    final free = Size(math.max(0, inner.width), math.max(0, inner.height));
    final r = layoutChild(rail, BoxConstraints.loose(free));
    final space = room(size, insets, r);
    final left = insets.left + space.width * at.dx;
    final top = insets.top + space.height * at.dy;
    positionChild(rail, Offset(left, top));
    if (hasChild(handle)) _handle(Offset(left, top) & r);
    if (!hasChild(panels)) return;
    final middle = anchor?._middle() ?? r.center(Offset.zero);
    if (axis == Axis.horizontal) {
      _panelsAcross(size, Offset(left, top) & r, middle.dx);
      return;
    }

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
    final y = top + middle.dy - p.height / 2;
    positionChild(
      panels,
      Offset(
        _fit(x, insets.left, size.width - insets.right - p.width),
        _fit(y, insets.top, size.height - insets.bottom - p.height),
      ),
    );
  }

  void _handle(Rect r) {
    final middle = anchor?._middle();
    final flat = axis == Axis.horizontal;
    final along = flat ? middle?.dx : middle?.dy;
    final length = flat ? r.width : r.height;
    final shown =
        along != null && along >= ends.start && along <= length - ends.end;
    final h = layoutChild(
      handle,
      shown ? const BoxConstraints() : BoxConstraints.tight(Size.zero),
    );
    if (!shown) return positionChild(handle, r.center);
    positionChild(handle, switch (toPage) {
      AxisDirection.left => Offset(
        r.left - h.width,
        r.top + along - h.height / 2,
      ),
      AxisDirection.right => Offset(r.right, r.top + along - h.height / 2),
      AxisDirection.up => Offset(
        r.left + along - h.width / 2,
        r.top - h.height,
      ),
      AxisDirection.down => Offset(r.left + along - h.width / 2, r.bottom),
    });
  }

  /// The panels above or below a flat rail at [r], whichever has more
  /// room, their middle level with [middle] along it. They scroll rather
  /// than cover the rail.
  void _panelsAcross(Size size, Rect r, double middle) {
    final above = r.top - gap - insets.top;
    final below = size.height - insets.bottom - r.bottom - gap;
    final p = layoutChild(
      panels,
      BoxConstraints.loose(
        Size(
          math.max(0, size.width - insets.horizontal),
          math.max(0, math.max(above, below)),
        ),
      ),
    );
    final x = r.left + middle - p.width / 2;
    positionChild(
      panels,
      Offset(
        _fit(x, insets.left, size.width - insets.right - p.width),
        above > below ? r.top - gap - p.height : r.bottom + gap,
      ),
    );
  }

  static double _fit(double v, double min, double max) =>
      max < min ? min : v.clamp(min, max);

  @override
  bool shouldRelayout(RailLayout old) =>
      old.at != at ||
      old.insets != insets ||
      old.axis != axis ||
      old.gap != gap ||
      old.toPage != toPage ||
      old.held != held ||
      old.ends != ends ||
      old.anchor != anchor;
}

/// Joins a [RailLayout] to the [RailAnchor] on the rail, if one is there.
class RailAnchorLink {
  _RenderRailAnchor? _box;

  /// Where on the rail the anchor's middle is, or null when there's no
  /// anchor on the rail. Read once the rail is laid out (so it allows
  /// for the rail's scrolling), walking up to the rail by hand: a layout
  /// may not look up render objects by key, nor ask a grandchild its size.
  Offset? _middle() {
    final a = _box;
    final size = a?.laidOutSize;
    if (a == null || size == null || !a.attached) return null;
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
    return MatrixUtils.transformPoint(m, size.center(Offset.zero));
  }
}

/// Marks the rail control that opened the panels (or the tool in hand), so
/// [RailLayout] can set them, or its handle, level with it. With no [link] it marks nothing.
class RailAnchor extends SingleChildRenderObjectWidget {
  const RailAnchor({required this.link, super.child, super.key});

  final RailAnchorLink? link;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderRailAnchor(link);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) =>
      (renderObject as _RenderRailAnchor).link = link;
}

/// Tells its [link] where it is, and keeps the size it was last laid
/// out at.
class _RenderRailAnchor extends RenderProxyBox {
  _RenderRailAnchor(this._link);

  RailAnchorLink? _link;
  set link(RailAnchorLink? to) {
    if (to == _link) return;
    if (_link?._box == this) _link?._box = null;
    _link = to;
    if (attached) to?._box = this;
  }

  Size? laidOutSize;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _link?._box = this;
  }

  @override
  void detach() {
    if (_link?._box == this) _link?._box = null;
    super.detach();
  }

  @override
  void performLayout() {
    super.performLayout();
    laidOutSize = Size.copy(size);
  }
}
