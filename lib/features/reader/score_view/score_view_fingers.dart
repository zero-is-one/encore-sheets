part of 'score_view.dart';

/// Taps with two or three fingers at once ([FingerTaps]), while reading or
/// annotating, go to [ScoreView.onFingerTap]. On a page zoomed away from
/// where it starts, two quick two-finger taps put the zoom back instead,
/// so a single one there waits [_doubleWindow] first. While performing a
/// two-finger tap counts toward the unlock hint ([ScoreView.onLockedTaps]).
extension _MultiTaps on ScoreViewState {
  static const _doubleWindow = Duration(milliseconds: 300);

  void _fingerDown(PointerDownEvent e) {
    if (e.kind != PointerDeviceKind.touch) return _fingerTaps.reset();
    _fingerTaps.down(e.pointer, e.position, e.timeStamp);
    // Two fingers aren't a hold.
    if (_fingerTaps.most > 1) _ring.hide();
  }

  void _fingerMove(PointerMoveEvent e) {
    if (e.kind == PointerDeviceKind.touch) {
      _fingerTaps.move(e.pointer, e.position);
    }
  }

  void _fingerUp(PointerEvent e, {bool cancelled = false}) {
    if (e.kind != PointerDeviceKind.touch) return;
    if (cancelled) return _fingerTaps.cancel(e.pointer);
    final fingers = _fingerTaps.up(e.pointer, e.timeStamp);
    if (fingers == null || !(widget.enabled || widget.annotating)) return;
    _onFingerTap(fingers);
  }

  /// The touch had company: not a one-finger tap or hold.
  bool get _severalFingers => _fingerTaps.most > 1;

  void _onFingerTap(int fingers) {
    if (widget.performing) {
      if (fingers == 2 && _burst.tap(DateTime.now())) {
        widget.onLockedTaps?.call();
      }
      return;
    }
    if (widget.annotating || fingers != 2 || !_offBase) {
      return widget.onFingerTap?.call(fingers);
    }
    if (_twoTap?.isActive ?? false) {
      _twoTap!.cancel();
      _twoTap = null;
      return _resetZoom();
    }
    _twoTap = Timer(_doubleWindow, () {
      _twoTap = null;
      if (mounted) widget.onFingerTap?.call(2);
    });
  }

  /// Back to where the page starts: its fit.
  void _resetZoom() {
    _coast.stop();
    _zoom.value = _baseZoom();
    _saveZoom();
  }
}
