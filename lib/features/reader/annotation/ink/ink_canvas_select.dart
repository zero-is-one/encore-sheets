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
          if (layerVisible(i.layer) && box.overlaps(i.boundsOn(_aspect))) n,
      };
    });
  }

  Rect _selectionBounds() {
    final items = widget.ink.on(widget.page);
    Rect? r;
    for (final n in _s.inkSelection) {
      if (n >= items.length) continue;
      final b = items[n].boundsOn(_aspect);
      r = r == null ? b : r.expandToInclude(b);
    }
    return r ?? Rect.zero;
  }

  /// Ends a move: the selection lands where it was dragged. False when it
  /// barely moved (a tap), which leaves it where it was.
  bool _commitMove() {
    final by = _moveBy;
    _set(() {
      _moveFrom = null;
      _moveBy = Offset.zero;
      _guides = const [];
    });
    if (by.distance < 0.004) return false;
    final items = widget.ink.on(widget.page);
    widget.ink.setPage(widget.page, [
      for (final (n, i) in items.indexed)
        _s.inkSelection.contains(n) ? i.moved(by) : i,
    ]);
    return true;
  }

  /// Pressing on placed ink picks it up: it's selected and follows the
  /// finger until it lifts. The topmost item under the finger wins. Without
  /// [strokes] (the Text and Symbols tools) only text and symbols are
  /// picked up, so those tools still place over a stroke.
  bool _grab(Offset at, {bool strokes = false}) {
    final items = widget.ink.on(widget.page);
    for (var n = items.length - 1; n >= 0; n--) {
      final i = items[n];
      if (!layerVisible(i.layer) || (i.isStroke && !strokes)) continue;
      if (!inkTouches(i, at, 0.012, _aspect)) continue;
      _s.update(() {
        _s.inkPage = widget.page;
        _s.inkSelection = {n};
      });
      _set(() {
        _moveFrom = at;
        _grabbed = n;
      });
      return true;
    }
    return false;
  }

  /// After a pick-up: Select keeps the item selected (for its actions),
  /// and so does a tap with the Stamps tool. Otherwise it's let go, and
  /// a tap on text with the Text tool opens it to edit.
  void _dropGrabbed({required bool moved}) {
    final n = _grabbed;
    _grabbed = null;
    if (n == null || _active == AnnotationTool.select) return;
    // The Stamps tool: a tap keeps the stamp chosen, for its actions.
    if (_active == AnnotationTool.stamps && !moved) return;
    _s.update(() => _s.inkSelection = {});
    if (!moved && _active == AnnotationTool.text) unawaited(_editText(n));
  }

  /// Edits text item [n]; cleared, it's removed.
  Future<void> _editText(int n) async {
    final before = widget.ink.on(widget.page);
    if (n >= before.length || before[n].kind != InkKind.text) return;
    final old = before[n];
    final text = await askInkText(context, initial: old.text);
    if (text == null || !mounted) return;
    final t = text.trim();
    final items = widget.ink.on(widget.page);
    if (n >= items.length || !identical(items[n], old)) return;
    widget.ink.setPage(widget.page, [
      for (final (k, i) in items.indexed)
        if (k != n)
          i
        else if (t.isNotEmpty)
          InkItem(
            kind: i.kind,
            layer: i.layer,
            color: i.color,
            width: i.width,
            opacity: i.opacity,
            points: i.points,
            text: t,
            style: i.style,
          ),
    ]);
  }

  /// Select › Ink with ink copied: a tap pastes it with its top-left there.
  void _paste(Offset at) {
    final copied = _s.copiedInk;
    if (copied == null || copied.isEmpty) return;
    var r = copied.first.boundsOn(_aspect);
    for (final i in copied) {
      r = r.expandToInclude(i.boundsOn(_aspect));
    }
    final by = at - r.topLeft;
    widget.ink.setPage(widget.page, [
      ...widget.ink.on(widget.page),
      for (final i in copied) i.moved(by),
    ]);
  }
}
