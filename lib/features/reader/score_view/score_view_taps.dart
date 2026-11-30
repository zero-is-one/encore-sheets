part of 'score_view.dart';

/// Taps on the page: zones, corners, double taps and locked taps.
extension _Taps on ScoreViewState {
  void _onTapUp(TapUpDetails d, Size size) {
    if (!widget.enabled) return;
    final now = DateTime.now();
    final isDouble =
        _lastTap != null &&
        now.difference(_lastTap!) < const Duration(milliseconds: 300);
    if (_zoomed) {
      // Double-tap while zoomed returns to normal size.
      _lastTap = isDouble ? null : now;
      if (isDouble) {
        _zoom.value = Matrix4.identity();
        _refresh();
      }
      return;
    }
    final hit = hitZone(
      widget.prefs,
      Offset(d.localPosition.dx / size.width, d.localPosition.dy / size.height),
      cornersActive: widget.controlsHidden && !widget.performing,
    );
    if (hit.corner case final c?) return widget.onCorner?.call(c);
    // Performing: the edges always turn, the centre does nothing.
    final action = !widget.performing
        ? hit.action
        : switch (hit.edge) {
            < 0 => ZoneAction.previous,
            > 0 => ZoneAction.next,
            _ => ZoneAction.nothing,
          };
    if (widget.performing && hit.edge == 0 && _burst.tap(now)) {
      widget.onLockedTaps?.call();
    }
    switch (action) {
      case ZoneAction.previous:
        return step(-1);
      case ZoneAction.next:
        return step(1);
      case ZoneAction.markup:
        return widget.performing ? null : widget.onAnnotate();
      case ZoneAction.nothing:
        return;
      case ZoneAction.controls:
        break;
    }
    if (widget.performing) return;
    if (isDouble) {
      _singleTap?.cancel();
      _lastTap = null;
      widget.onDisplayOptions();
      return;
    }
    _lastTap = now;
    _singleTap = Timer(
      const Duration(milliseconds: 300),
      widget.onToggleControls,
    );
  }
}
