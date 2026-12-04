part of 'ink_canvas.dart';

/// The stroke being drawn.
extension _Stroke on _InkCanvasState {
  /// The stroke being drawn, as it would be saved.
  InkItem? _current() {
    if (_points.isEmpty) return null;
    final tool = _active;
    final layer = AnnotationSession.activeLayerId;
    final pen = _s.pen;
    switch (tool) {
      case AnnotationTool.pencil || AnnotationTool.highlighter:
        final marker = tool == AnnotationTool.highlighter;
        final p = marker ? _s.marker : pen;
        // Along the ruler's edge the points are already in a line (see
        // `_point`), so the stroke keeps its pressure there too.
        final pts = [..._points];
        // Tilt is kept for the pen only, and only when the stylus reports
        // it (one that can't gives 0 throughout).
        final tilted =
            !marker &&
            _tilts.length == _points.length &&
            _tilts.any((t) => t > 0);
        return InkItem(
          kind: marker ? InkKind.highlighter : InkKind.pen,
          layer: layer,
          color: p.color,
          width: p.width,
          opacity: p.opacity,
          points: pts,
          pressures: _stylus ? [..._pressures] : const [],
          tilts: tilted ? [..._tilts] : const [],
        );
      case AnnotationTool.shapes:
        if (_points.length < 2) return null;
        return InkItem(
          kind: InkKind.pen,
          layer: layer,
          color: pen.color,
          width: pen.width,
          opacity: pen.opacity,
          points: shapePoints(_s.shape, _points.first, _points.last),
        );
      default:
        return null;
    }
  }

  /// Adds [e]'s pressure and (when on) tilt for the point just added.
  void _sample(PointerEvent e) {
    _pressures.add(stylusPressure(e));
    if (stylusTilt(e) case final t?) _tilts.add(t);
  }

  void _erase(Offset at) {
    const reach = 0.015;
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

  void _place(Offset at, String text, InkKind kind, double size) {
    final pen = _s.pen;
    widget.ink.add(
      widget.page,
      InkItem(
        kind: kind,
        layer: AnnotationSession.activeLayerId,
        color: pen.color,
        width: size,
        points: [at],
        text: text,
      ),
    );
  }

  Future<void> _addText(Offset at) async {
    final text = await askInkText(context);
    if (text == null || text.trim().isEmpty || !mounted) return;
    _place(at, text.trim(), InkKind.text, 22);
  }

  /// The tool for this touch: an inverted stylus (its eraser end) erases,
  /// and the side button does what Settings › Stylus says.
  AnnotationTool _toolFor(PointerEvent e) {
    if (e.kind == PointerDeviceKind.invertedStylus) {
      return AnnotationTool.eraser;
    }
    if (e.buttons & kSecondaryStylusButton != 0) {
      switch (StylusPrefs.shared.button) {
        case 'Eraser':
          return AnnotationTool.eraser;
        case 'Highlighter':
          return AnnotationTool.highlighter;
        case 'Undo':
          widget.ink.undo();
      }
    }
    return _s.tool;
  }
}
