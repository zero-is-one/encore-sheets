import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

/// Puts a [FloatingHeader] away from outside it.
class FloatingHeaderController {
  RenderFloatingHeader? _header;

  /// Hides the header at once, as far as the list is scrolled. Call it
  /// after jumping the list, so the header doesn't cover where it landed.
  void hide() => _header?.hide();
}

/// A list's header that scrolls away with the rows, and slides back over
/// them as soon as the list is scrolled up, wherever it is. Let go half
/// way, it finishes opening or closing.
///
/// Unlike Flutter's `SliverFloatingHeader`, it can be put away after a jump
/// ([controller]), stays hidden when its height changes, and comes back in
/// place when something in it must show (typing in its search field)
/// rather than scrolling the list.
class FloatingHeader extends StatefulWidget {
  const FloatingHeader({required this.child, this.controller, super.key});

  final FloatingHeaderController? controller;

  /// Needs its own background: rows pass under it.
  final Widget child;

  @override
  State<FloatingHeader> createState() => _FloatingHeaderState();
}

class _FloatingHeaderState extends State<FloatingHeader>
    with SingleTickerProviderStateMixin {
  late final _slide = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 200),
  );
  late final _controller = widget.controller ?? FloatingHeaderController();
  ScrollPosition? _position;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final position = Scrollable.of(context).position;
    if (identical(position, _position)) return;
    _position?.isScrollingNotifier.removeListener(_scrollingChanged);
    _position = position..isScrollingNotifier.addListener(_scrollingChanged);
  }

  @override
  void dispose() {
    _position?.isScrollingNotifier.removeListener(_scrollingChanged);
    _slide.dispose();
    super.dispose();
  }

  void _scrollingChanged() {
    final position = _position!;
    if (position.isScrollingNotifier.value) {
      _slide.stop();
    } else {
      _controller._header?.settle(position.userScrollDirection);
    }
  }

  @override
  Widget build(BuildContext context) => _FloatingHeader(
    controller: _controller,
    slide: _slide,
    child: widget.child,
  );
}

class _FloatingHeader extends SingleChildRenderObjectWidget {
  const _FloatingHeader({
    required this.controller,
    required this.slide,
    super.child,
  });

  final FloatingHeaderController controller;
  final AnimationController slide;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      RenderFloatingHeader(controller, slide);
}

/// Lays out and slides a [FloatingHeader].
class RenderFloatingHeader extends RenderSliverSingleBoxAdapter {
  RenderFloatingHeader(this._controller, this._slide);

  final FloatingHeaderController _controller;
  final AnimationController _slide;

  /// How much of the header is above the list's top edge: 0 shows all of
  /// it, [_extent] none.
  double _hidden = 0;
  double _extent = 0;

  /// Where the list was scrolled to at the last layout.
  double? _lastOffset;

  /// The slide under way.
  double _from = 0;
  double _to = 0;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _controller._header = this;
    _slide.addListener(_slid);
  }

  @override
  void detach() {
    _slide.removeListener(_slid);
    if (identical(_controller._header, this)) _controller._header = null;
    super.detach();
  }

  void hide() {
    _slide.stop();
    _hidden = _extent;
    markNeedsLayout();
  }

  /// The list came to rest after scrolling in [direction]: a header part
  /// way in goes on the way it was going.
  void settle(ScrollDirection direction) {
    if (_hidden <= 0 || _hidden >= _extent) return;
    switch (direction) {
      case ScrollDirection.forward:
        _slideTo(0);
      case ScrollDirection.reverse:
        _slideTo(_extent);
      case ScrollDirection.idle:
        break;
    }
  }

  void _slideTo(double hidden) {
    _from = _hidden;
    _to = hidden;
    _slide.forward(from: 0);
  }

  void _slid() {
    _hidden = _from + (_to - _from) * Curves.easeOut.transform(_slide.value);
    markNeedsLayout();
  }

  @override
  void performLayout() {
    final offset = constraints.scrollOffset;
    final away = _hidden >= _extent;
    child!.layout(constraints.asBoxConstraints(), parentUsesSize: true);
    _extent = child!.size.height;

    final last = _lastOffset;
    if (last == null) {
      _hidden = offset;
    } else {
      // Hidden, it stays so if it got taller.
      if (away) _hidden = math.max(_hidden, _extent);
      final moved = offset - last;
      // Only the user scrolling up brings it back, not a jump or a list
      // that got shorter.
      if (moved > 0 ||
          constraints.userScrollDirection == ScrollDirection.forward) {
        _hidden += moved;
      }
    }
    _lastOffset = offset;
    // It never leaves a gap above the first row.
    _hidden = _hidden.clamp(0.0, math.min(_extent, offset));

    final room = constraints.remainingPaintExtent;
    geometry = SliverGeometry(
      scrollExtent: _extent,
      paintExtent: (_extent - _hidden).clamp(0.0, room),
      // The rows keep their places, under the header.
      layoutExtent: (_extent - offset).clamp(0.0, room),
      maxPaintExtent: _extent,
      cacheExtent: calculateCacheOffset(constraints, from: 0, to: _extent),
      hasVisualOverflow: true,
    );
  }

  @override
  double childMainAxisPosition(RenderBox child) => -_hidden;

  @override
  void applyPaintTransform(RenderObject child, Matrix4 transform) =>
      transform.translateByDouble(0, -_hidden, 0, 1);

  @override
  void paint(PaintingContext context, Offset offset) {
    if (geometry!.visible) {
      context.paintChild(child!, offset.translate(0, -_hidden));
    }
  }

  /// Something in the header must show: the header slides in over the
  /// rows, and the list stays where it is.
  @override
  void showOnScreen({
    RenderObject? descendant,
    Rect? rect,
    Duration duration = Duration.zero,
    Curve curve = Curves.ease,
  }) {
    if (_hidden > 0) _slideTo(0);
  }
}
