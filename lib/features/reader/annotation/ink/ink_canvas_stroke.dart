part of 'ink_canvas.dart';

/// The stroke being drawn, and the eraser and text tools.
extension _Stroke on _InkCanvasState {
  /// With the ruler showing: drawing follows its edge or stops at it;
  /// shapes too. A symbol or text placed by an edge sits on it.
  RulerLock? _lockFor(AnnotationTool tool, Offset global) {
    if (!_s.ruler || _s.rulerGuide.centre == null) return null;
    final lock = RulerLock.start(_s.rulerGuide, global);
    return switch (tool) {
      AnnotationTool.pencil || AnnotationTool.shapes => lock,
      AnnotationTool.stamps || AnnotationTool.text when lock.onEdge => lock,
      _ => null,
    };
  }

  /// Where [e] lands on the page (fractions), after the ruler.
  Offset _point(PointerEvent e, Size size) {
    final lock = _lock;
    final box = context.findRenderObject() as RenderBox?;
    if (lock == null || box == null) return _frac(e.localPosition, size);
    return _frac(box.globalToLocal(lock.apply(e.position)), size);
  }

  /// The stroke being drawn, as it would be saved.
  InkItem? _current() {
    if (_points.isEmpty) return null;
    final tool = _active;
    final layer = AnnotationSession.activeLayerId;
    final pen = _strokePen ?? _s.pen;
    switch (tool) {
      // A box or straight line from where the drag started to where it is.
      case AnnotationTool.pencil when pen.draws != PenDraws.freehand:
        if (_points.length < 2) return null;
        final (a, b) = (_points.first, _points.last);
        final box = pen.draws == PenDraws.box;
        return InkItem(
          kind: pen.flat ? InkKind.highlighter : InkKind.pen,
          layer: layer,
          color: pen.color,
          width: pen.width,
          opacity: pen.opacity,
          // A flat pen fills its box; a round one outlines it.
          points: box && !pen.flat
              ? [a, Offset(b.dx, a.dy), b, Offset(a.dx, b.dy), a]
              : [a, b],
          style: switch ((box, pen.flat)) {
            (true, true) => const InkStyle(box: true),
            (_, false) => const InkStyle(straight: true),
            _ => InkStyle.plain,
          },
        );
      // A flat-ended pen highlights: see-through, under the music.
      case AnnotationTool.pencil when pen.flat:
        return InkItem(
          kind: InkKind.highlighter,
          layer: layer,
          color: pen.color,
          width: pen.width,
          opacity: pen.opacity,
          points: [..._points],
          pressures: _stylus && pen.pressure ? [..._pressures] : const [],
        );
      case AnnotationTool.pencil:
        // Along the ruler's edge the points are already in a line (see
        // `_point`), and smoothing keeps them so.
        final pts = smoothPoints(_points, pen.smoothing.reach);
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
          pressures: _stylus && pen.pressure ? [..._pressures] : const [],
          tilts: tilted ? [..._tilts] : const [],
          style: pen.dashes ? const InkStyle(dashed: true) : InkStyle.plain,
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
          // Dashes are a shape of their own, not the pen's setting. Shapes
          // keep their corners sharp: arrowheads, boxes, hairpins.
          style: InkStyle(dashed: _s.shape == ShapeKind.dashed, straight: true),
        );
      default:
        return null;
    }
  }

  /// For a freehand stroke with the Pens: its look, to paint it as it
  /// grows (see [LiveStroke]); null for other tools, lines and boxes.
  LiveStroke? _liveFor() {
    if (_active != AnnotationTool.pencil) return null;
    final pen = _strokePen ?? _s.pen;
    if (pen.draws != PenDraws.freehand) return null;
    final look = InkItem(
      kind: pen.flat ? InkKind.highlighter : InkKind.pen,
      layer: AnnotationSession.activeLayerId,
      color: pen.color,
      width: pen.width,
      opacity: pen.opacity,
      points: const [],
      style: !pen.flat && pen.dashes
          ? const InkStyle(dashed: true)
          : InkStyle.plain,
    );
    // A flat-ended pen isn't smoothed (see `_current`).
    return LiveStroke(look, pen.flat ? 0 : pen.smoothing.reach);
  }

  /// Paints the stroke being drawn, as it would be saved.
  void _paintLive(Canvas canvas, Size size) {
    if (_active == AnnotationTool.select || _points.isEmpty) return;
    final amount = GeneralSettings.shared.variableWidth.amount;
    if (_liveStroke case final live? when _points.length > 1) {
      final pen = _strokePen ?? _s.pen;
      live.paint(
        canvas,
        size,
        _points,
        _stylus && pen.pressure ? _pressures : const [],
        _tilts,
        amount,
      );
      return;
    }
    if (_current() case final item?) {
      paintItem(canvas, size, item, size.width / 800, amount);
    }
  }

  /// A box is being dragged out: Select, the eraser's box, or a text box.
  bool get _boxing => switch (_active) {
    AnnotationTool.select => !ToolSettings.shared.lasso,
    AnnotationTool.eraser => ToolSettings.shared.erase == EraseMode.box,
    AnnotationTool.text => true,
    _ => false,
  };

  /// Adds [e]'s pressure and (when on) tilt for the point just added.
  void _sample(PointerEvent e) {
    _pressures.add(stylusPressure(e));
    if (stylusTilt(e) case final t?) _tilts.add(t);
  }

  /// The eraser is being dragged, leaving a trail to rub out on lifting.
  bool get _erasingByDrag =>
      _pointer != null &&
      !_finishOnUp &&
      _active == AnnotationTool.eraser &&
      ToolSettings.shared.erase == EraseMode.drag &&
      _points.isNotEmpty;

  /// Lifting after an eraser drag: everything under the trail is rubbed
  /// out at once, as one undo step.
  void _eraseTrail() {
    final kept = eraseAlong(
      widget.ink.on(widget.page),
      _points,
      ToolSettings.shared.eraserSize.reach,
      _aspect,
      skip: (i) => !layerVisible(i.layer),
    );
    if (kept != null) widget.ink.setPage(widget.page, kept);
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

  /// The tool for this touch: an inverted stylus (its eraser end) erases,
  /// and the side button does what Settings › Stylus says.
  /// First flat pen and Last flat pen draw with that flat-ended saved pen
  /// (the pen in hand when there is none); they set [_strokePen].
  AnnotationTool _toolFor(PointerEvent e) {
    _strokePen = null;
    if (e.kind == PointerDeviceKind.invertedStylus) {
      return AnnotationTool.eraser;
    }
    if (e.buttons & kSecondaryStylusButton != 0) {
      switch (StylusPrefs.shared.button) {
        case StylusAction.eraser:
          return AnnotationTool.eraser;
        case StylusAction.firstFlatPen:
          _strokePen = AnnotationSession.presets
              .where((p) => p.flat)
              .firstOrNull;
          return AnnotationTool.pencil;
        case StylusAction.lastFlatPen:
          _strokePen = AnnotationSession.presets
              .where((p) => p.flat)
              .lastOrNull;
          return AnnotationTool.pencil;
        case StylusAction.undo:
          _s.undo();
        default:
      }
    }
    return _s.tool;
  }
}

/// Paints with [draw], again each time [repaint] ticks.
class _LivePainter extends CustomPainter {
  _LivePainter(this.draw, Listenable repaint) : super(repaint: repaint);

  final void Function(Canvas canvas, Size size) draw;

  @override
  void paint(Canvas canvas, Size size) => draw(canvas, size);

  // Built again when what it draws changed.
  @override
  bool shouldRepaint(_LivePainter old) => true;
}
