part of 'ink_canvas.dart';

/// What a press would do under a hovering pen or mouse (see [InkHover]).
extension _Hover on _InkCanvasState {
  /// The touch lifts; a mouse is then hovering again.
  void _lifted(PointerEvent e) {
    _up(e);
    _hover.lifted(e);
  }

  /// The mark to show for a pen or mouse hovering as [e] says, or null when
  /// a press there would place nothing: worked out just as [_down] does.
  HoverMark? _hoverMark(PointerEvent e) {
    if (!mounted ||
        _pointer != null ||
        _touches.length > 1 ||
        _s.textEdit != null ||
        _s.onPickColor != null ||
        !widget.ink.activeLayer.visible) {
      return null;
    }
    final box = context.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return null;
    final size = box.size;
    // From the place on the screen: the page may have moved or zoomed
    // since [e].
    final local = box.globalToLocal(e.position);
    if (!(Offset.zero & size).contains(local)) return null;
    final hand = _handFor(e);
    final lock = _lockFor(hand.tool, e.position);
    final at = lock == null
        ? _frac(local, size)
        : _pointOn(lock, e, size, _inkWidth(hand.tool, hand.pen ?? _s.pen));
    final across =
        box.localToGlobal(const Offset(1, 0)) - box.localToGlobal(Offset.zero);
    if (across.distance == 0) return null;
    final px = 1 / across.distance;
    switch (hand.tool) {
      case AnnotationTool.pencil:
        final pen = hand.pen ?? _s.pen;
        // A filled box starts at a corner, whatever the pen's width.
        final corner = pen.flat && pen.draws == PenDraws.box;
        return PenMark(
          at,
          px,
          color: pen.color.withValues(alpha: pen.color.a * pen.opacity),
          width: corner ? math.min(pen.width, 2) : pen.width,
          flat: pen.flat,
        );
      case AnnotationTool.eraser:
        return switch (ToolSettings.shared.erase) {
          EraseMode.drag => EraserMark(
            at,
            px,
            ToolSettings.shared.eraserSize.reach,
          ),
          EraseMode.tap => EraserMark(at, px, _Stroke._tapReach),
          // What goes is up to the box dragged out.
          EraseMode.box => null,
        };
      case AnnotationTool.stamps:
        // A press would pick up a placed stamp, or let go of the chosen one.
        if (_s.inkSelection.isNotEmpty || _grabbable(at) != null) return null;
        final prefs = StampPrefs.shared;
        return StampMark(
          at,
          px,
          _stampItems(at),
          look: (_s.stamp, _stampColor, prefs.size, prefs.opacity, _aspect),
          paper: _s.tone?.call(Colors.white) ?? Colors.white,
        );
      default:
        return null;
    }
  }
}
