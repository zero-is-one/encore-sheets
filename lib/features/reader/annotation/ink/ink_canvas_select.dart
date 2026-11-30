part of 'ink_canvas.dart';

/// Select › Ink: boxing, moving and pasting ink.
extension _Select on _InkCanvasState {
  void _selectBox() {
    if (_points.length < 2) return;
    final box = Rect.fromPoints(_points.first, _points.last);
    final items = widget.ink.on(widget.page);
    _s.update(() {
      _s.inkPage = widget.page;
      _s.inkSelection = {
        for (final (n, i) in items.indexed)
          if (layerVisible(i.layer) && box.overlaps(i.bounds)) n,
      };
    });
  }

  Rect _selectionBounds() {
    final items = widget.ink.on(widget.page);
    Rect? r;
    for (final n in _s.inkSelection) {
      if (n >= items.length) continue;
      final b = items[n].bounds;
      r = r == null ? b : r.expandToInclude(b);
    }
    return r ?? Rect.zero;
  }

  void _commitMove() {
    final by = _moveBy;
    _set(() {
      _moveFrom = null;
      _moveBy = Offset.zero;
    });
    if (by == Offset.zero) return;
    final items = widget.ink.on(widget.page);
    widget.ink.setPage(widget.page, [
      for (final (n, i) in items.indexed)
        _s.inkSelection.contains(n) ? i.moved(by) : i,
    ]);
  }

  /// Select › Ink with ink copied: a tap pastes it with its top-left there.
  void _paste(Offset at) {
    final copied = _s.copiedInk;
    if (copied == null || copied.isEmpty) return;
    var r = copied.first.bounds;
    for (final i in copied) {
      r = r.expandToInclude(i.bounds);
    }
    final by = at - r.topLeft;
    widget.ink.setPage(widget.page, [
      ...widget.ink.on(widget.page),
      for (final i in copied) i.moved(by),
    ]);
  }
}
