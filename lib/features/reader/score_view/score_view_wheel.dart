part of 'score_view.dart';

/// A mouse wheel on the paged view. On a page that runs past the screen
/// (zoomed, or a tall page in Fit width) it scrolls up and down it; at
/// its end, or on a page that fits, a flick turns the page, once. With
/// Ctrl (Cmd on a Mac) held it zooms, as the zoom does by itself.
/// Trackpads pan and pinch through the zoom as before.
extension _Wheel on ScoreViewState {
  /// Between two turns by one flick of the wheel.
  static const _turnGap = Duration(milliseconds: 450);

  /// After the page last moved: a flick still running on into its end
  /// doesn't turn it.
  static const _settle = Duration(milliseconds: 250);

  void _wheel(PointerSignalEvent e) {
    if (e is! PointerScrollEvent || e.kind != PointerDeviceKind.mouse) {
      return;
    }
    if (!widget.enabled) return;
    final keys = HardwareKeyboard.instance;
    if (keys.isControlPressed || keys.isMetaPressed) return;
    // Claimed here, inside the zoom, so the zoom doesn't take it as a
    // zoom.
    GestureBinding.instance.pointerSignalResolver.register(e, (event) {
      final d = (event as PointerScrollEvent).scrollDelta;
      _wheelBy(d.dy == 0 ? d.dx : d.dy);
    });
  }

  void _wheelBy(double delta) {
    if (delta == 0) return;
    final now = DateTime.now();
    if (_zoomed && !widget.performing) {
      final before = _zoom.value.getTranslation().y;
      _stopTallStep();
      _coast.stop();
      _setPanY(before - delta);
      if ((_zoom.value.getTranslation().y - before).abs() > 0.5) {
        _wheelMoved = now;
        return;
      }
      // Held at its end: turns, once the page has stopped moving.
      if (now.difference(_wheelMoved) < _settle) return;
    }
    if (now.difference(_wheelTurned) < _turnGap) return;
    _wheelTurned = now;
    step(delta > 0 ? 1 : -1);
  }
}
