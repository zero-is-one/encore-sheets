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
        // The ruler draws a straight line from where the stroke began.
        final straight = _s.ruler && _points.length > 1;
        final pts = straight ? [_points.first, _points.last] : [..._points];
        // Tilt is kept for the pen only, and only when the stylus reports
        // it (one that can't gives 0 throughout).
        final tilted =
            !marker &&
            !straight &&
            _tilts.length == _points.length &&
            _tilts.any((t) => t > 0);
        return InkItem(
          kind: marker ? InkKind.highlighter : InkKind.pen,
          layer: layer,
          color: p.color,
          width: p.width,
          opacity: p.opacity,
          points: pts,
          pressures: _stylus && !straight ? [..._pressures] : const [],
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
}
