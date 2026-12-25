part of 'ink_canvas.dart';

/// Which handle of a selected note is held: [dx] and [dy] are -1, 0 or 1
/// for its left, middle or right and top, middle or bottom.
typedef _Handle = ({int dx, int dy});

/// Resizing the one selected note: the handle held, where the press began
/// (pixels), the note as it was, and whether a step was made yet.
typedef _TextResize = ({
  int n,
  _Handle handle,
  Offset from,
  InkItem before,
  bool started,
});

/// Smallest and largest text, in points.
const _textSizes = TextLook.sizes;

/// The Text tool: placing and opening notes, the inline editor, and
/// resizing a selected note by its handles.
extension _Text on _InkCanvasState {
  /// Typing in a dialog instead of on the page: with the screen reader
  /// on, or on a screen too small to type over the music.
  bool get _textByDialog {
    final m = MediaQuery.of(context);
    return m.accessibleNavigation || m.size.shortestSide < 320;
  }

  /// The Text tool let go: a tap starts a note there, a drag one in the
  /// box dragged out. Nothing once the page has gone from under it.
  void _textUp() {
    if (!mounted || _points.isEmpty) return;
    final a = _points.first;
    final b = _points.last;
    final size = context.size;
    final dragged =
        size != null &&
        (b.dx - a.dx).abs() * size.width > 12 &&
        (b.dy - a.dy).abs() * size.height > 8;
    final draft = dragged ? _noteInBox(Rect.fromPoints(a, b)) : _noteAt(a);
    if (_textByDialog) {
      unawaited(_addByDialog(draft));
    } else {
      _s.startText(TextEdit.create(widget.ink, widget.page, draft));
    }
  }

  /// A new, empty note in the Text tool's look.
  InkItem _newNote(Offset at, InkStyle style) {
    final look = ToolSettings.shared.textLook;
    return InkItem(
      kind: InkKind.text,
      layer: widget.ink.activeLayer.id,
      color: look.color,
      width: look.size,
      opacity: look.opacity,
      points: [at],
      style: style,
    );
  }

  /// A note for a tap at [at]: one character's box, placed by alignment
  /// (starting at the tap, centred on it, or ending at it), with the tap
  /// on the middle of its first line. Not auto-sized, it gets a box of a
  /// standard width.
  InkItem _noteAt(Offset at) {
    final look = ToolSettings.shared.textLook;
    final style = look.style(boxWidth: TextLook.boxWidth);
    final box = inkTextSize('', look.size, style);
    final inset = inkTextInset(look.size);
    final x = switch (look.align) {
      InkAlign.left => at.dx - inset / 800,
      InkAlign.center => at.dx - box.width / 1600,
      InkAlign.right => at.dx - (box.width - inset) / 800,
    };
    final y = at.dy - box.height / 1600 * _aspect;
    return _newNote(Offset(x, y), style);
  }

  /// A note in [box] (page fractions), at least one character big: a
  /// fixed box, whatever Auto-size says.
  InkItem _noteInBox(Rect box) {
    final look = ToolSettings.shared.textLook.copyWith(autoSize: false);
    final one = inkTextSize('', look.size, look.style(boxWidth: 1));
    final style = look.style(
      boxWidth: math.max(box.width * 800, one.width),
      boxHeight: math.max(box.height * 800 / _aspect, one.height),
    );
    return _newNote(box.topLeft, style);
  }

  Future<void> _addByDialog(InkItem draft) async {
    final text = await askInkText(context);
    if (text == null || text.trim().isEmpty || !mounted) return;
    widget.ink.add(widget.page, draft.copyWith(text: text.trim()));
    if (ToolSettings.shared.selectAfterCreate) {
      _s.selectPlaced(widget.page, {widget.ink.on(widget.page).length - 1});
    }
  }

  /// Opens note [n] to edit, its caret at the end; emptied, it goes.
  Future<void> _editText(int n) async {
    final before = widget.ink.on(widget.page);
    if (n >= before.length || before[n].kind != InkKind.text) return;
    final old = before[n];
    if (!_textByDialog) {
      _s.startText(TextEdit.open(widget.ink, widget.page, old));
      return;
    }
    final text = await askInkText(context, initial: old.text);
    if (text == null || !mounted) return;
    final t = text.trim();
    final items = widget.ink.on(widget.page);
    if (n >= items.length || !identical(items[n], old)) return;
    widget.ink.setPage(widget.page, [
      for (final (k, i) in items.indexed)
        if (k != n) i else if (t.isNotEmpty) i.copyWith(text: t),
    ]);
  }

  /// The editor, when this page's note is being typed, and the selected
  /// note's handles.
  List<Widget> _textLayers(Size size) => [
    if (_s.textEdit case final edit? when edit.page == widget.page)
      Positioned.fill(
        // Another note, or this one opened again by Undo, is typed in an
        // editor of its own, which takes the keyboard.
        child: TextEditor(
          key: ObjectKey(edit),
          session: _s,
          edit: edit,
          size: size,
        ),
      ),
    if (_textHandles != null && _moveFrom == null)
      ListenableBuilder(
        listenable: widget.ink,
        builder: (context, _) =>
            CustomPaint(painter: _TextHandlePainter(_textHandleSpots(size))),
      ),
  ];

  /// With Select, when one note is selected: its index and handles (a
  /// fixed box has all eight, edges and corners; a fitted one the four
  /// corners, which scale it).
  ({int n, List<_Handle> handles})? get _textHandles {
    if (_s.tool != AnnotationTool.select ||
        _s.printed ||
        _s.inkPage != widget.page ||
        _s.inkSelection.length != 1) {
      return null;
    }
    final n = _s.inkSelection.single;
    final items = _pageInk;
    if (n >= items.length || items[n].kind != InkKind.text) return null;
    final fixed = items[n].style.fixedBox;
    return (
      n: n,
      handles: [
        for (final dy in const [-1, 0, 1])
          for (final dx in const [-1, 0, 1])
            if ((dx != 0 || dy != 0) && (fixed || (dx != 0 && dy != 0)))
              (dx: dx, dy: dy),
      ],
    );
  }

  /// Where each handle sits, in pixels: on the box drawn around the
  /// selection.
  List<(Offset, _Handle)> _textHandleSpots(Size size) {
    final h = _textHandles;
    if (h == null) return const [];
    final b = _pageInk[h.n].boundsOn(_aspect);
    final r = Rect.fromLTRB(
      b.left * size.width,
      b.top * size.height,
      b.right * size.width,
      b.bottom * size.height,
    ).inflate(4);
    return [
      for (final handle in h.handles)
        (
          r.center + Offset(handle.dx * r.width / 2, handle.dy * r.height / 2),
          handle,
        ),
    ];
  }

  /// A press on one of the selected note's handles starts resizing it. On a
  /// small note, one nearer its middle is on the note itself.
  bool _startTextResize(Offset local, Size size) {
    final h = _textHandles;
    if (h == null) return false;
    final b = _pageInk[h.n].boundsOn(_aspect).center;
    final middle = Offset(b.dx * size.width, b.dy * size.height);
    for (final (spot, handle) in _textHandleSpots(size)) {
      final off = (local - spot).distance;
      if (off > _TextHandlePainter.radius + 12) continue;
      if (off > (local - middle).distance) continue;
      _resizeOn = widget.ink.on(widget.page);
      _set(
        () => _textResize = (
          n: h.n,
          handle: handle,
          from: local,
          before: widget.ink.on(widget.page)[h.n],
          started: false,
        ),
      );
      return true;
    }
    return false;
  }

  /// Follows the held handle: a fixed box's edges move with it (the text
  /// wrapping again to the new width), and a fitted note's corners scale
  /// its font about its middle.
  void _textResizeTo(Offset local, Size size) {
    final r = _textResize;
    if (r == null) return;
    if (!r.started && (local - r.from).distance < _resizeSlop) return;
    final items = widget.ink.on(widget.page);
    if (r.n >= items.length) return;
    final was = r.before;
    final b = was.boundsOn(_aspect);
    final InkItem next;
    if (was.style.fixedBox) {
      final d = local - r.from;
      final dx = d.dx / size.width;
      final dy = d.dy / size.height;
      final one = inkTextSize(
        '',
        was.width,
        was.style.copyWith(boxWidth: () => null, boxHeight: () => null),
      );
      final minW = one.width / 800;
      final minH = one.height / 800 * _aspect;
      var left = b.left;
      var top = b.top;
      var right = b.right;
      var bottom = b.bottom;
      if (r.handle.dx < 0) left = math.min(b.left + dx, right - minW);
      if (r.handle.dx > 0) right = math.max(b.right + dx, left + minW);
      if (r.handle.dy < 0) top = math.min(b.top + dy, bottom - minH);
      if (r.handle.dy > 0) bottom = math.max(b.bottom + dy, top + minH);
      next = was.copyWith(
        points: [Offset(left, top)],
        style: was.style.copyWith(
          boxWidth: () => (right - left) * 800,
          boxHeight: () => (bottom - top) * 800 / _aspect,
        ),
      );
    } else {
      final c = Offset(b.center.dx * size.width, b.center.dy * size.height);
      final from = math.max((r.from - c).distance, 8);
      final f = ((local - c).distance / from).clamp(
        _textSizes.min / was.width,
        _textSizes.max / was.width,
      );
      next = was.scaled(f, b.center);
    }
    // Shown as it would land; it lands when the handle is let go.
    _s.inkPreview.value = (page: widget.page, items: [...items]..[r.n] = next);
    _set(
      () => _textResize = (
        n: r.n,
        handle: r.handle,
        from: r.from,
        before: r.before,
        started: true,
      ),
    );
  }

  /// The handle is let go: the note lands as dragged, one undo step.
  void _endTextResize() {
    _set(() => _textResize = null);
    _landPreview();
  }
}

/// The selected note's resize handles, at [spots] (pixels).
class _TextHandlePainter extends CustomPainter {
  _TextHandlePainter(this.spots);

  final List<(Offset, _Handle)> spots;

  static const radius = 6.0;

  @override
  void paint(Canvas canvas, Size size) {
    final fill = Paint()..color = EncoreColors.amber;
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = Colors.white;
    for (final (c, _) in spots) {
      canvas
        ..drawCircle(c, radius, fill)
        ..drawCircle(c, radius, ring);
    }
  }

  @override
  bool shouldRepaint(_TextHandlePainter old) => !listEquals(
    [for (final s in old.spots) s.$1],
    [for (final s in spots) s.$1],
  );
}
