part of 'ink_canvas.dart';

/// Fingers landing this close together are one touch.
const _together = Duration(milliseconds: 250);

/// A handle held this still (logical pixels) is a tap, not a resize.
const _resizeSlop = 4.0;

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
    if (lock == null) return _frac(e.localPosition, size);
    final pen = _strokePen ?? _s.pen;
    var width = _inkWidth(_active, pen);
    // As drawn at this pressure and tilt (see `segmentLook`); lines, boxes
    // and shapes ignore both, dashes too.
    if (_active == AnnotationTool.pencil &&
        pen.draws == PenDraws.freehand &&
        (pen.flat || !pen.dashes)) {
      final amount = GeneralSettings.shared.variableWidth.amount;
      if (_stylus && pen.pressure && amount > 0) {
        width *= 1 - amount + amount * stylusPressure(e) * 1.4;
      }
      if (!pen.flat) width *= tiltWidthFactor(stylusTilt(e) ?? 0);
    }
    return _pointOn(lock, e, size, width);
  }

  /// How wide [tool] draws a line with [pen], in design points: 0 for what
  /// sits on the ruler by its own point (stamps, text, a filled box).
  double _inkWidth(AnnotationTool? tool, NamedPreset pen) => switch (tool) {
    AnnotationTool.pencil when pen.flat && pen.draws == PenDraws.box => 0,
    AnnotationTool.pencil => pen.width,
    AnnotationTool.shapes => _s.shapeLook.lineWidth,
    _ => 0,
  };

  /// Where [e] lands when [lock] holds ink [width] design points wide
  /// against the ruler.
  Offset _pointOn(RulerLock lock, PointerEvent e, Size size, double width) {
    // The page may have gone under the stroke (a turn), which goes on.
    final box = mounted ? context.findRenderObject() as RenderBox? : null;
    if (box == null) return _frac(e.localPosition, size);
    // The ruler is in screen pixels; the page may be zoomed.
    final page =
        box.localToGlobal(Offset(size.width, 0)) -
        box.localToGlobal(Offset.zero);
    final reach = width / 2 * page.distance / 800;
    return _frac(box.globalToLocal(lock.apply(e.position, reach: reach)), size);
  }

  void _joinTouches() =>
      _s.touches.join(this, busy: () => _pointer != null, onPress: _pressedToo);

  /// Another press, here or on the page beside this one, while one is at
  /// work here.
  void _pressedToo(PointerDownEvent e) {
    // A second finger while a finger aims a stamp: a pinch or a tap
    // with two fingers, not a stamp.
    if (_aimDown != null && _aimTouch && e.kind == PointerDeviceKind.touch) {
      _pointer = null;
      _endAim(place: false);
      return;
    }
    // Another finger (or the stylus) while the eraser is down, or a finger
    // is about to paste: nothing is rubbed out or pasted. A palm resting
    // while "Finger draws" is off doesn't count.
    if ((_erasingByDrag || _erasingByTap || (_pasteAt != null && !_stylus)) &&
        _accepts(e)) {
      _abandon();
      return;
    }
    // A second finger straight after the first: a tap with several
    // fingers (undo, redo) or a pinch, not the first finger's stroke.
    if (!_stylus && e.timeStamp - _downAt < _together) _abandon();
  }

  /// Drops what the first finger just started, as if it never touched:
  /// its stroke, box or eraser trail. Not once it picked ink up, aimed a
  /// stamp or began a resize.
  void _abandon() {
    if (_resize?.started == false || _textResize?.started == false) {
      _resize = null;
      _textResize = null;
    }
    if (_moveFrom != null ||
        _aimDown != null ||
        _resize != null ||
        _textResize != null ||
        _grabbed != null) {
      return;
    }
    _finishOnUp = false;
    _pasteAt = null;
    if (_stylus) _droppedStylus = _pointer;
    _pointer = null;
    _set(_clearStroke);
  }

  void _clearStroke() {
    _points.clear();
    _pressures.clear();
    _tilts.clear();
    _liveStroke = null;
  }

  /// The stroke being drawn, as it would be saved.
  InkItem? _current() {
    if (_points.isEmpty) return null;
    final tool = _active;
    final layer = widget.ink.activeLayer.id;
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
        final pts = smoothPoints([..._points], pen.smoothing.reach);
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
        return _s.shapeLook.ink(
          _s.shape,
          _points.first,
          _points.last,
          layer: layer,
          aspect: _aspect,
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
      layer: widget.ink.activeLayer.id,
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
        tone: _s.tone,
      );
      return;
    }
    if (_current() case final item?) {
      paintItem(canvas, size, item, size.width / 800, amount, tone: _s.tone);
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

  /// The eraser is down, to erase what it tapped on lifting.
  bool get _erasingByTap =>
      _pointer != null &&
      !_finishOnUp &&
      _active == AnnotationTool.eraser &&
      ToolSettings.shared.erase == EraseMode.tap;

  /// The eraser lifted: rubs out as its option says.
  void _erase() {
    if (_points.isEmpty) return;
    switch (ToolSettings.shared.erase) {
      case EraseMode.drag:
        _eraseTrail();
      case EraseMode.tap:
        _eraseTap(_points.first);
      case EraseMode.box:
        _eraseBox();
    }
  }

  /// Lifting after an eraser drag: everything under the trail is rubbed
  /// out at once, as one undo step.
  void _eraseTrail() {
    final kept = eraseAlong(
      widget.ink.on(widget.page),
      _points,
      ToolSettings.shared.eraserSize.reach,
      _aspect,
      skip: (i) => !widget.ink.showsLayer(i.layer),
    );
    if (kept != null) _s.eraseTo(widget.ink, widget.page, kept);
  }

  /// How near the eraser's tap must be to an item (page fractions).
  static const _tapReach = 0.015;

  /// The eraser's tap: the topmost shown item under [at] goes, whole.
  void _eraseTap(Offset at) {
    final items = widget.ink.on(widget.page);
    for (final n in widget.ink.drawOrder(items).reversed) {
      final i = items[n];
      if (!inkTouches(i, at, _tapReach, _aspect)) continue;
      _s.eraseTo(widget.ink, widget.page, [...items]..removeAt(n));
      return;
    }
  }

  /// Pick from page (the color picker): hands [pick] the color of the top
  /// shown ink under [at], then goes back to drawing. A tap on bare paper
  /// keeps waiting.
  void _pickColor(Offset at, ValueChanged<Color> pick) {
    final items = widget.ink.on(widget.page);
    for (final n in widget.ink.drawOrder(items).reversed) {
      final i = items[n];
      if (!inkTouches(i, at, 0.015, _aspect)) continue;
      pick(i.shownColor);
      _s.update(() => _s.onPickColor = null);
      return;
    }
  }

  /// The eraser's box: every shown item it touches goes, whole.
  void _eraseBox() {
    if (_points.length < 2) return;
    final box = Rect.fromPoints(_points.first, _points.last);
    final items = widget.ink.on(widget.page);
    bool hit(InkItem i) =>
        widget.ink.showsLayer(i.layer) && boxTouches(i, box, _aspect);

    final kept = [
      for (final i in items)
        if (!hit(i)) i,
    ];
    if (kept.length != items.length) _s.eraseTo(widget.ink, widget.page, kept);
  }

  /// The stylus's side button is held (on a mouse, the same bit is the
  /// middle button).
  static bool _sideButton(PointerEvent e) =>
      e.kind == PointerDeviceKind.stylus &&
      e.buttons & kSecondaryStylusButton != 0;

  /// The stylus's side button is held, and set to Undo.
  bool _undoButton(PointerEvent e) =>
      _sideButton(e) && StylusPrefs.shared.button == StylusAction.undo;

  /// The tool for this touch: an inverted stylus (its eraser end) erases,
  /// and the side button does what Settings › Stylus says.
  /// Sets [_strokePen].
  AnnotationTool _toolFor(PointerEvent e) {
    final hand = _handFor(e);
    _strokePen = hand.pen;
    return hand.tool;
  }

  /// The tool [e] works with, and the saved pen in place of the one in hand
  /// (null: that one). First flat pen and Last flat pen draw with that
  /// flat-ended saved pen. Changes nothing, so a hovering pen can ask.
  ({AnnotationTool tool, NamedPreset? pen}) _handFor(PointerEvent e) {
    if (e.kind == PointerDeviceKind.invertedStylus) {
      return (tool: AnnotationTool.eraser, pen: null);
    }
    if (_sideButton(e)) {
      final flat = AnnotationSession.presets.where((p) => p.flat);
      switch (StylusPrefs.shared.button) {
        case StylusAction.eraser:
          return (tool: AnnotationTool.eraser, pen: null);
        case StylusAction.firstFlatPen:
          return (tool: AnnotationTool.pencil, pen: flat.firstOrNull);
        case StylusAction.lastFlatPen:
          return (tool: AnnotationTool.pencil, pen: flat.lastOrNull);
        default:
      }
    }
    return (tool: _s.tool, pen: null);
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
