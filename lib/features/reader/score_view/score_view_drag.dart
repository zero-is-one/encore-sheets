part of 'score_view.dart';

/// Paged swipes straight from the pointer, so the page follows a finger
/// from its first few pixels. Left to the zoom's gesture, a swipe would
/// only start once the finger had gone the pan slop (36 px) and then jump.
/// The zoom still pinches a page and pans it zoomed, and a trackpad's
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
    // A second finger: a pinch, not a swipe at the zoomed page's edge.
    if (_fingers > 1) _pan = null;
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
    _panDown(e);
  }

  void _dragMove(PointerMoveEvent e) {
    _panMove(e);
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
    _panUp(e, cancelled: cancelled);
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

/// One finger on a zoomed page: the zoom pans it any way, and a sideways
/// swipe turns the page when the page already showed that edge as the
/// finger went down, or when flung hard ([zoomedSwipeTurn]). Locked for
/// performing, the page doesn't pan and a sideways swipe always turns.
extension _ZoomedDrag on ScoreViewState {
  void _panDown(PointerDownEvent e) {
    final size = _viewSize;
    if (!_zoomed || size == null || !widget.enabled || !widget.prefs.swipe) {
      return;
    }
    final m = _zoom.value;
    final x = m.getTranslation().x;
    final scale = m.getMaxScaleOnAxis();
    _pan = (
      pointer: e.pointer,
      from: e.position,
      left: x >= -1,
      right: x <= size.width * (1 - scale) + 1,
      speed: VelocityTracker.withKind(e.kind)
        ..addPosition(e.timeStamp, e.position),
    );
  }

  void _panMove(PointerMoveEvent e) {
    if (_pan case final p? when p.pointer == e.pointer) {
      p.speed.addPosition(e.timeStamp, e.position);
    }
  }

  void _panUp(PointerEvent e, {required bool cancelled}) {
    final p = _pan;
    if (p == null || p.pointer != e.pointer) return;
    _pan = null;
    if (cancelled) return;
    final moved = e.position - p.from;
    final dir = zoomedSwipeTurn(
      movedX: moved.dx,
      movedY: moved.dy,
      speed: p.speed.getVelocity().pixelsPerSecond.dx,
      atLeft: p.left,
      atRight: p.right,
      performing: widget.performing,
    );
    if (dir == 0) return;
    _interruptPointerSwipe();
    if (!_slideTurn(dir)) widget.onTurn(dir);
  }
}
