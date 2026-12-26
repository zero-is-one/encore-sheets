part of 'ink_canvas.dart';

/// Select › Ink: boxing or lassoing, moving and pasting ink.
extension _Select on _InkCanvasState {
  /// Select is set to draw a lasso rather than a box.
  bool get _lassoing =>
      _active == AnnotationTool.select && ToolSettings.shared.lasso;

  /// Select's press at [at]: pastes, or takes hold of a handle, the
  /// selection or an item. False on empty page, where a box or lasso
  /// begins.
  bool _selectDown(PointerDownEvent e, Offset at, Size size) {
    if (_s.copiedInk != null) {
      _pasteAt = _frac(e.localPosition, size);
      return true;
    }
    if (_startTextResize(e.localPosition, size)) return true;
    if (_startResize(e.localPosition, size)) return true;
    if (_s.inkPage == widget.page &&
        _s.inkSelection.isNotEmpty &&
        _selectionBounds().inflate(0.02).contains(at)) {
      _moveFrom = at;
      return true;
    }
    if (_grab(at, strokes: true)) return true;
    _s.update(() => _s.inkSelection = {});
    return false;
  }

  void _selectBox() {
    // The page went under the box (a turn): the session may be on another
    // piece's ink by now.
    if (!mounted || _points.length < 2) return;
    final box = Rect.fromPoints(_points.first, _points.last);
    final loop = _lassoing ? List.of(_points) : null;
    final items = widget.ink.on(widget.page);
    bool takes(InkItem i) => loop != null
        ? lassoTakes(i, loop, _aspect)
        : boxTouches(i, box, _aspect);
    _s.update(() {
      _s.inkPage = widget.page;
      _s.inkSelection = {
        for (final (n, i) in items.indexed)
          if (widget.ink.showsLayer(i.layer) && takes(i)) n,
      };
    });
  }

  /// The page's ink, as a resize being dragged would leave it.
  List<InkItem> get _pageInk {
    final p = _s.inkPreview.value;
    return p != null && p.page == widget.page
        ? p.items
        : widget.ink.on(widget.page);
  }

  /// Ends a resize: the ink lands as it was dragged, one undo step.
  void _landPreview() {
    final p = _s.inkPreview.value;
    if (p == null || p.page != widget.page) return;
    widget.ink.setPage(widget.page, p.items);
    _s.inkPreview.value = null;
  }

  /// The resize being dragged is over, though the press goes on.
  void _letGoResize() {
    _resize = null;
    _textResize = null;
    _letGoPress();
  }

  void _letGoPress() {
    if (_stylus) _droppedStylus = _pointer;
    _pointer = null;
  }

  /// The page goes with a selection or stamp held over it (a page turn):
  /// ink stays where it was, and a stamp isn't placed.
  void _letGoDrag() {
    if (_moveFrom == null && _aimDown == null) return;
    _moveFrom = null;
    _aimDown = null;
    _grabbed = null;
    _letGoPress();
  }

  /// Drops a resize when the page's ink isn't the one it began on (sync or
  /// an assistant changed it): landing would put the old ink back.
  bool _dropOutdatedResize({bool building = false}) {
    if (_resize == null && _textResize == null) return false;
    if (identical(widget.ink.on(widget.page), _resizeOn)) return false;
    final preview = _s.inkPreview;
    final shown = preview.value;
    if (building) {
      _letGoResize();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (identical(preview.value, shown)) preview.value = null;
      });
    } else {
      _set(_letGoResize);
      preview.value = null;
    }
    return true;
  }

  Rect _selectionBounds() {
    final items = _pageInk;
    Rect? r;
    for (final n in _s.inkSelection) {
      if (n >= items.length) continue;
      final b = items[n].boundsOn(_aspect);
      r = r == null ? b : r.expandToInclude(b);
    }
    return r ?? Rect.zero;
  }

  /// How far a press may stray on screen and still be a tap (logical
  /// pixels, however far the page is zoomed in).
  static const _moveSlop = 4.0;

  /// The selection is dragged by [by] (page fractions). Within a tap's reach
  /// of where it was pressed, it stays where it was.
  void _moveSelection(PointerMoveEvent e, Offset by, Size size) {
    if ((e.position - _pressedAt).distance < _moveSlop) {
      if (_moveBy == Offset.zero) return;
      by = Offset.zero;
    } else if (_moveBy == Offset.zero) {
      _loupeOn = _wantsMoveLoupe(e, size);
    }
    _set(() => _moveBy = by);
    final from = _selectionBounds().center;
    _carryTo(_chosenInk, from, from + by);
    if (_loupeOn) _showLoupe(from + by, size);
  }

  /// The selected ink on this page.
  List<InkItem> get _chosenInk => [
    for (final (n, i) in widget.ink.on(widget.page).indexed)
      if (_s.inkSelection.contains(n)) i,
  ];

  /// [items], with their middle [grip] (page fractions) dragged to [at],
  /// maybe over another page showing.
  void _carryTo(
    List<InkItem> items,
    Offset grip,
    Offset at, {
    bool faint = false,
  }) {
    final global = PagesShown.globalOf(context, at);
    if (global == null) return;
    _carrier.move(
      _s,
      CarriedInk(
        from: widget.page,
        items: items,
        aspect: _aspect,
        grip: grip,
        at: global,
        faint: faint,
      ),
      global,
    );
  }

  /// Ends a move: the selection lands where it was dragged, on the page its
  /// middle is over. False when it barely moved (a tap), which leaves it where it was, as [drop] does.
  /// Undone while held, there's nothing left to land.
  bool _commitMove({bool drop = false}) {
    final by = _moveBy;
    _set(() {
      _moveFrom = null;
      _moveBy = Offset.zero;
    });
    final chosen = _chosenInk;
    final landed = _carrier.end(_s, widget.ink, chosen);
    if (drop || by == Offset.zero) return false;
    if (chosen.isEmpty) return true;
    final t = ToolSettings.shared;
    if (!t.selectHintSeen) t.set(() => t.selectHintSeen = true);
    final items = widget.ink.on(widget.page);
    if (landed != null) {
      final there = widget.ink.on(landed.page);
      final kept = [
        for (final (n, i) in items.indexed)
          if (!_s.inkSelection.contains(n)) i,
      ];
      widget.ink.moveAcross(widget.page, kept, landed.page, [
        ...there,
        ...landed.items,
      ]);
      // Still chosen, on its new page.
      _s.update(() {
        _s.inkPage = landed.page;
        _s.inkSelection = {
          for (var n = 0; n < landed.items.length; n++) there.length + n,
        };
      });
      return true;
    }
    final moved = inkOnPage([
      for (final i in chosen) i.moved(by),
    ], _aspect).iterator;
    widget.ink.setPage(widget.page, [
      for (final (n, i) in items.indexed)
        _s.inkSelection.contains(n) && moved.moveNext() ? moved.current : i,
    ]);
    return true;
  }

  /// Pressing on placed ink picks it up: it's selected and follows the
  /// finger until it lifts. The topmost item under the finger wins. Without
  /// [strokes] (the Text and Symbols tools) only text and symbols are
  /// picked up, so those tools still place over a stroke.
  bool _grab(Offset at, {bool strokes = false}) {
    final n = _grabbable(at, strokes: strokes);
    if (n == null) return false;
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

  /// The item a press at [at] would pick up (see [_grab]).
  int? _grabbable(Offset at, {bool strokes = false}) {
    final items = widget.ink.on(widget.page);
    for (final n in widget.ink.drawOrder(items).reversed) {
      final i = items[n];
      if (i.isStroke && !strokes) continue;
      if (inkTouches(i, at, 0.012, _aspect)) return n;
    }
    return null;
  }

  /// After a pick-up: Select keeps the item selected (for its actions),
  /// and so does a tap with the Stamps tool. Otherwise it's let go, and
  /// a tap on text with the Text tool opens it to edit.
  void _dropGrabbed({required bool tapped}) {
    final n = _grabbed;
    _grabbed = null;
    if (n == null || _active == AnnotationTool.select) return;
    // The Stamps tool: a tap keeps the stamp chosen, for its actions.
    if (_active == AnnotationTool.stamps && tapped) return;
    _s.update(() => _s.inkSelection = {});
    if (tapped && _active == AnnotationTool.text) unawaited(_editText(n));
  }

  /// A selected item's grip or handle was tapped, never dragged: on a small
  /// item it covers the middle, so it's a tap on the item.
  void _handleTapped(PointerEvent e) {
    final size = context.size;
    if (size != null) _selectTap(_frac(e.localPosition, size), e.timeStamp);
  }

  /// A tap with Select at [at], lifting at [when]. A second tap on the same
  /// item soon after takes it up: a text note opens to edit, with its
  /// format bar; a stamp from the palette is chosen to place again; a
  /// stroke's pen is picked up (see `AnnotationSession.takePen`).
  void _selectTap(Offset at, Duration when) {
    if (_active != AnnotationTool.select) return;
    final items = widget.ink.on(widget.page);
    int? hit;
    for (final n in widget.ink.drawOrder(items).reversed) {
      final i = items[n];
      if (inkTouches(i, at, 0.012, _aspect)) {
        hit = n;
        break;
      }
    }
    final last = _lastTap;
    if (hit == null) {
      _lastTap = null;
    } else if (last != null &&
        last.item == hit &&
        when - last.at <= kDoubleTapTimeout) {
      _lastTap = null;
      _takeUp(hit);
    } else {
      _lastTap = (item: hit, at: when);
    }
  }

  void _takeUp(int n) {
    final i = widget.ink.on(widget.page)[n];
    switch (i.kind) {
      case InkKind.text:
        unawaited(_editText(n));
      case InkKind.stamp:
        // A saved stamp's own drawing isn't in the palette by itself.
        if (stampById(i.text) != null) _s.takeStamp(i.text);
      case InkKind.pen || InkKind.highlighter:
        _s.takePen(i);
    }
  }

  /// Select › Ink with ink copied: a tap pastes it with its top-left there,
  /// in the shape it had on its own page.
  void _paste(Offset at) {
    final from = _s.copiedInk;
    if (from == null || from.isEmpty) return;
    final copied = inkBetween(from, _s.copiedAspect ?? _aspect, _aspect);
    _s.update(() => _s.copiedInk = null);
    var r = copied.first.boundsOn(_aspect);
    for (final i in copied) {
      r = r.expandToInclude(i.boundsOn(_aspect));
    }
    final by = at - r.topLeft;
    // Ink copied in another score may be on a layer of that score's own,
    // and its layer may have been hidden since: it goes on the active one.
    final ink = widget.ink;
    final layer = ink.activeLayer.id;
    ink.setPage(widget.page, [
      ...ink.on(widget.page),
      ...inkOnPage([
        for (final i in copied)
          ink.showsLayer(i.layer) ? i.moved(by) : i.moved(by).onLayer(layer),
      ], _aspect),
    ]);
  }
}
