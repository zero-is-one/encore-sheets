part of 'score_view.dart';

/// Taps with two or three fingers at once ([FingerTaps]), while reading or
/// annotating, and holds with them, while reading, go to
/// [ScoreView.onGesture]. On a page zoomed away from where it starts, two
/// quick two-finger taps put the zoom back instead, so a single one there
/// waits [_doubleWindow] first. While performing a tap counts toward the
/// unlock hint ([ScoreView.onLockedTaps]).
extension _MultiTaps on ScoreViewState {
  static const _doubleWindow = Duration(milliseconds: 300);

  /// Holding with [g]'s fingers does something now.
  bool _holdSet(ReaderGesture g) =>
      widget.enabled &&
      !widget.performing &&
      widget.prefs.gestures.containsKey(g);

  void _fingerDown(PointerDownEvent e) {
    if (e.kind != PointerDeviceKind.touch) return _fingerTaps.reset();
    _fingerTaps.down(e.pointer, e.position, e.timeStamp);
    if (_fingerTaps.most < 2) return;
    // Not a one-finger hold any more; maybe one with several.
    _endMultiHold();
    final g = ReaderGesture.of(_fingerTaps.resting, holds: true);
    if (g == null || !_holdSet(g)) return;
    // The ring grows between the fingers.
    _ring.show(_fingerTaps.centre + (e.localPosition - e.position));
    _multiHold = Timer(kLongPressTimeout, () {
      _endMultiHold();
      if (!mounted || _dragEngaged || !_holdSet(g)) return;
      widget.onGesture?.call(g);
    });
  }

  void _endMultiHold() {
    _multiHold?.cancel();
    _multiHold = null;
    _ring.hide();
  }

  void _fingerMove(PointerMoveEvent e) {
    if (e.kind != PointerDeviceKind.touch) return;
    _fingerTaps.move(e.pointer, e.position);
    if (_multiHold != null && _fingerTaps.resting == 0) _endMultiHold();
  }

  void _fingerUp(PointerEvent e, {bool cancelled = false}) {
    if (e.kind != PointerDeviceKind.touch) return;
    _endMultiHold();
    if (cancelled) return _fingerTaps.cancel(e.pointer);
    final tapped = ReaderGesture.of(
      _fingerTaps.up(e.pointer, e.timeStamp),
      holds: false,
    );
    if (tapped == null || !(widget.enabled || widget.annotating)) return;
    _onFingerTap(tapped);
  }

  /// The touch had company: not a one-finger tap or hold.
  bool get _severalFingers => _fingerTaps.most > 1;

  void _onFingerTap(ReaderGesture g) {
    if (widget.performing) {
      if (_burst.tap(DateTime.now())) widget.onLockedTaps?.call();
      return;
    }
    if (g != ReaderGesture.twoFingerTap || widget.annotating || !_offBase) {
      return widget.onGesture?.call(g);
    }
    if (_twoTap?.isActive ?? false) {
      _twoTap!.cancel();
      _twoTap = null;
      return _resetZoom();
    }
    _twoTap = Timer(_doubleWindow, () {
      _twoTap = null;
      if (mounted) widget.onGesture?.call(g);
    });
  }

  /// Back to where the page starts: its fit.
  void _resetZoom() {
    _coast.stop();
    _zoom.value = _baseZoom();
    _saveZoom();
  }
}
