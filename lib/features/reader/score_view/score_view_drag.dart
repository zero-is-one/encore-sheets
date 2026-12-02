part of 'score_view.dart';

/// Paged swipes straight from the pointer, so the page follows a finger
/// from its first few pixels. Left to the zoom's gesture, a swipe would
/// only start once the finger had gone the pan slop (36 px) and then jump.
/// The zoom still pinches and pans a zoomed page, and a trackpad's
/// two-finger swipe still comes through it ([_pointerGesture] off).
extension _Drag on ScoreViewState {
  /// How far a finger goes before it's a swipe rather than a tap.
  static const _dragSlop = 8.0;

  /// Swipes turn pages here: the paged view, not scrolling or reflow.
  bool get _dragTurns => !widget.scrollMode && widget.reflow == null;

  void _dragDown(PointerDownEvent e) {
    if (e.kind == PointerDeviceKind.mouse && e.buttons != kPrimaryButton) {
      return;
    }
    if (!_dragTurns) {
      _swipeEngaged = false;
      return;
    }
    _pointerGesture = true;
    if (_dragPointer != null) {
      // A second finger: a pinch, so the swipe gives way.
      _dragPointer = null;
      if (_swipeEngaged) {
        _cancelSwipe();
        _swipeAxis = 0;
        _drag = Offset.zero;
      }
      return;
    }
    if (_fingers > 1) return;
    _swipeEngaged = false;
    _dragPointer = e.pointer;
    _dragFrom = e.position;
    _dragLast = e.position;
    _dragVelocity = VelocityTracker.withKind(e.kind)
      ..addPosition(e.timeStamp, e.position);
  }

  void _dragMove(PointerMoveEvent e) {
    if (e.pointer != _dragPointer) return;
    _dragVelocity?.addPosition(e.timeStamp, e.position);
    if (!_swipeEngaged) {
      final moved = e.position - _dragFrom;
      if (moved.distance < _dragSlop) return;
      // Up or down, or nothing to swipe: leave this gesture alone.
      if (!_canSwipe || moved.dx.abs() <= moved.dy.abs()) {
        _dragPointer = null;
        return;
      }
      _swipeEngaged = true;
      _ring.hide();
      _swipeStart();
      _swipeAxis = 1;
      // Catch the page up with the finger.
      _dragLast = _dragFrom;
    }
    final delta = e.position - _dragLast;
    _dragLast = e.position;
    _swipeUpdate(delta);
  }

  void _interruptPointerSwipe() {
    if (_dragPointer == null || !_swipeEngaged) return;
    _dragPointer = null;
    _dragVelocity = null;
    _swipeAxis = 0;
    _drag = Offset.zero;
  }

  void _dragUp(PointerEvent e, {bool cancelled = false}) {
    if (e.pointer != _dragPointer) return;
    _dragPointer = null;
    if (!_swipeEngaged) return;
    if (cancelled) _swipeAxis = -1;
    final velocity = cancelled
        ? 0.0
        : _dragVelocity?.getVelocity().pixelsPerSecond.dx ?? 0;
    _dragVelocity = null;
    _swipeEnd(velocity);
  }
}
