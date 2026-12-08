part of 'ink_canvas.dart';

/// The stroke being drawn, and the eraser and text tools.
extension _Stroke on _InkCanvasState {
  /// The stroke being drawn, as it would be saved.
  InkItem? _current() {
    if (_points.isEmpty) return null;
    final tool = _active;
    final layer = AnnotationSession.activeLayerId;
    final pen = _strokePen ?? _s.pen;
    final t = ToolSettings.shared;
    switch (tool) {
      // A flat-ended pen highlights: see-through, under the music.
      case AnnotationTool.pencil when pen.flat:
        final shape = t.markerShape;
        if (shape != HighlightShape.freeform && _points.length < 2) {
          return null;
        }
        return InkItem(
          kind: InkKind.highlighter,
          layer: layer,
          color: pen.color,
          width: pen.width,
          opacity: pen.opacity,
          points: shape == HighlightShape.freeform
              ? [..._points]
              : [_points.first, _points.last],
          pressures: _stylus && shape == HighlightShape.freeform
              ? [..._pressures]
              : const [],
          style: shape == HighlightShape.rectangle
              ? const InkStyle(box: true)
              : InkStyle.plain,
        );
      case AnnotationTool.pencil:
        // Along the ruler's edge the points are already in a line (see
        // `_point`), and smoothing keeps them so.
        final pts = smoothPoints(_points, t.smoothing.reach);
        // Tilt is kept only when the stylus reports it (one that can't
        // gives 0 throughout).
        final tilted =
            _tilts.length == _points.length && _tilts.any((t) => t > 0);
        return InkItem(
          kind: InkKind.pen,
          layer: layer,
          color: pen.color,
          width: pen.width,
          opacity: pen.opacity,
          points: pts,
          pressures: _stylus && t.pressure ? [..._pressures] : const [],
          tilts: tilted ? [..._tilts] : const [],
          style: t.dashed ? const InkStyle(dashed: true) : InkStyle.plain,
        );
      case AnnotationTool.shapes:
        if (_points.length < 2) return null;
        final ink = _s.shapePen;
        return InkItem(
          kind: InkKind.pen,
          layer: layer,
          color: ink.color,
          width: ink.width,
          opacity: ink.opacity,
          points: shapePoints(_s.shape, _points.first, _points.last),
          // Dashes are a shape of their own, not the pen's setting.
          style: _s.shape == ShapeKind.dashed
              ? const InkStyle(dashed: true)
              : InkStyle.plain,
        );
      default:
        return null;
    }
  }

  /// A box is being dragged out: Select, the eraser's box, or a text box
  /// that isn't auto-sized.
  bool get _boxing => switch (_active) {
    AnnotationTool.select => true,
    AnnotationTool.eraser => ToolSettings.shared.erase == EraseMode.box,
    AnnotationTool.text => !ToolSettings.shared.autoSize,
    _ => false,
  };

  /// Adds [e]'s pressure and (when on) tilt for the point just added.
  void _sample(PointerEvent e) {
    _pressures.add(stylusPressure(e));
    if (stylusTilt(e) case final t?) _tilts.add(t);
  }

  void _erase(Offset at) {
    final reach = ToolSettings.shared.eraserSize.reach;
    final items = widget.ink.on(widget.page);
    final kept = <InkItem>[];
    var changed = false;
    for (final i in items) {
      final left = layerVisible(i.layer)
          ? eraseFrom(i, at, reach, _aspect)
          : [i];
      if (left.length != 1 || !identical(left.first, i)) changed = true;
      kept.addAll(left);
    }
    if (!changed) return;
    // One drag of the eraser is one undo step.
    widget.ink.setPage(widget.page, kept, join: _erasing);
    _erasing = true;
  }

  /// The eraser's tap: the topmost shown item under [at] goes, whole.
  void _eraseTap(Offset at) {
    final items = widget.ink.on(widget.page);
    for (var n = items.length - 1; n >= 0; n--) {
      final i = items[n];
      if (!layerVisible(i.layer) || !inkTouches(i, at, 0.015, _aspect)) {
        continue;
      }
      widget.ink.setPage(widget.page, [...items]..removeAt(n));
      return;
    }
  }

  /// Pick from page (the color picker): hands [pick] the color of the top
  /// shown ink under [at], then goes back to drawing. A tap on bare paper
  /// keeps waiting.
  void _pickColor(Offset at, ValueChanged<Color> pick) {
    final items = widget.ink.on(widget.page);
    for (var n = items.length - 1; n >= 0; n--) {
      final i = items[n];
      if (!layerVisible(i.layer) || !inkTouches(i, at, 0.015, _aspect)) {
        continue;
      }
      pick(i.color);
      _s.update(() => _s.onPickColor = null);
      return;
    }
  }

  /// The eraser's box: every shown item it touches goes, whole.
  void _eraseBox() {
    if (_points.length < 2) return;
    final box = Rect.fromPoints(_points.first, _points.last);
    final items = widget.ink.on(widget.page);
    bool hit(InkItem i) {
      if (!layerVisible(i.layer)) return false;
      if (!i.isStroke || i.style.box) {
        return box.overlaps(i.boundsOn(_aspect));
      }
      return i.points.any(box.contains);
    }

    final kept = [
      for (final i in items)
        if (!hit(i)) i,
    ];
    if (kept.length != items.length) widget.ink.setPage(widget.page, kept);
  }

  /// The text tool let go: a tap places text there; with Auto-size off, a
  /// drag sets the box it wraps in (a tap gives a box 240 points wide).
  void _textUp() {
    if (_points.isEmpty) return;
    final a = _points.first;
    final b = _points.last;
    final wide = (b.dx - a.dx).abs() * 800;
    final dragged = wide > 12;
    final at = dragged ? Offset(math.min(a.dx, b.dx), math.min(a.dy, b.dy)) : a;
    unawaited(_addText(at, boxWidth: dragged ? wide : 240));
  }

  Future<void> _addText(Offset at, {double? boxWidth}) async {
    final text = await askInkText(context);
    if (text == null || text.trim().isEmpty || !mounted) return;
    final t = ToolSettings.shared;
    widget.ink.add(
      widget.page,
      InkItem(
        kind: InkKind.text,
        layer: AnnotationSession.activeLayerId,
        color: t.textColor,
        width: t.textSize,
        points: [at],
        text: text.trim(),
        style: t.textStyle(boxWidth: boxWidth),
      ),
    );
  }

  /// The tool for this touch: an inverted stylus (its eraser end) erases,
  /// and the side button does what Settings › Stylus says.
  /// The Highlighter button draws with the first flat-ended saved pen
  /// (the pen in hand when there is none); it sets [_strokePen].
  AnnotationTool _toolFor(PointerEvent e) {
    _strokePen = null;
    if (e.kind == PointerDeviceKind.invertedStylus) {
      return AnnotationTool.eraser;
    }
    if (e.buttons & kSecondaryStylusButton != 0) {
      switch (StylusPrefs.shared.button) {
        case 'Eraser':
          return AnnotationTool.eraser;
        case 'Highlighter':
          _strokePen = AnnotationSession.presets
              .where((p) => p.flat)
              .firstOrNull;
          return AnnotationTool.pencil;
        case 'Undo':
          widget.ink.undo();
      }
    }
    return _s.tool;
  }
}
