part of 'score_view.dart';

/// Paged swipes straight from the pointer, so the page follows a finger
/// from its first few pixels. Left to the zoom's gesture, a swipe would
/// only start once the finger had gone the pan slop (36 px) and then jump.
///
/// The first few pixels pick the way and it holds until the finger lifts:
/// sideways swipes, zoomed or not; up or down pans a zoomed page
/// ([_VerticalPan]). Two fingers pinch and pan through the zoom, and a
/// mouse drag pans a zoomed page there too. A trackpad's two-finger swipe
/// comes through the zoom ([_pointerGesture] off).
extension _Drag on ScoreViewState {
  /// How far a finger goes before it's a swipe rather than a tap.
  static const _dragSlop = 8.0;

  /// A finger that slid no further than this and didn't flick the page on
  /// was still a tap: on an edge it turns ([_sloppyEdgeTap]).
  static const _tapForgiveness = 24.0;

  /// Swipes turn pages here: the paged view, not scrolling or reflow.
  bool get _dragTurns => !widget.scrollMode && widget.reflow == null;

  /// This drag moved the page (a swipe or a pan), so it isn't a tap or
  /// a hold.
  bool get _dragEngaged => _swipeEngaged || _panning;

  void _dragDown(PointerDownEvent e) {
    _coast.stop();
    _stopTallStep();
    _fastDown(e);
    if (e.kind == PointerDeviceKind.mouse && e.buttons != kPrimaryButton) {
      return;
    }
    if (!_dragTurns) {
      _swipeEngaged = false;
      _panning = false;
      return;
    }
    _pointerGesture = true;
    if (_dragPointer != null) {
      // A second finger: a pinch, so the swipe or pan gives way.
      _dragPointer = null;
      if (_panning) {
        _panning = false;
        _saveZoom();
      }
      if (_swipeEngaged) {
        _cancelSwipe();
        _swipeAxis = 0;
        _drag = Offset.zero;
      }
      return;
    }
    if (_fingers > 1) return;
    _swipeEngaged = false;
    _panning = false;
    _dragPointer = e.pointer;
    _dragFrom = e.position;
    _dragLast = e.position;
    _dragVelocity = VelocityTracker.withKind(e.kind)
      ..addPosition(e.timeStamp, e.position);
  }

  void _dragMove(PointerMoveEvent e) {
    _fastMove(e);
    if (e.pointer != _dragPointer) return;
    _dragVelocity?.addPosition(e.timeStamp, e.position);
    if (_panning) {
      _panBy(e.position.dy - _dragLast.dy);
      _dragLast = e.position;
      return;
    }
    if (!_swipeEngaged) {
      final moved = e.position - _dragFrom;
      // Zoomed, only a clearly sideways drag swipes; the rest pans.
      final axis = dragAxis(
        moved,
        slop: _dragSlop,
        ratio: _zoomed ? zoomedSwipeRatio : 1,
      );
      if (axis == DragAxis.undecided) return;
      // A mouse pans a zoomed page through the zoom, any way.
      final mouse = e.kind == PointerDeviceKind.mouse;
      if (axis == DragAxis.vertical && _canPanVertically(mouse: mouse)) {
        _panning = true;
        _ring.hide();
        // Catch the page up with the finger.
        _panBy(moved.dy);
        _dragLast = e.position;
        return;
      }
      if (axis == DragAxis.vertical || !_canSwipe || (_zoomed && mouse)) {
        // Nothing for this drag here: leave it to the zoom.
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

  /// [size]: the view the touch was in, for its tap zones (none when the
  /// pointer was cancelled).
  void _dragUp(PointerEvent e, {bool cancelled = false, Size? size}) {
    _fastUp(e, cancelled: cancelled);
    if (e.pointer != _dragPointer) return;
    _dragPointer = null;
    if (_panning) {
      final speed = cancelled
          ? 0.0
          : _dragVelocity?.getVelocity().pixelsPerSecond.dy ?? 0;
      _dragVelocity = null;
      return _coastFrom(speed);
    }
    if (!_swipeEngaged) return;
    if (cancelled) _swipeAxis = -1;
    final velocity = cancelled
        ? 0.0
        : _dragVelocity?.getVelocity().pixelsPerSecond.dx ?? 0;
    _dragVelocity = null;
    if (size != null && _sloppyEdgeTap(e, velocity, size)) return;
    _swipeEnd(velocity);
  }

  /// A tap on an edge whose finger slid a little on the way: too far for
  /// a tap, too little for a swipe that turns. The sheets spring back and
  /// the edge turns the page, as a clean tap would. False (and nothing
  /// done) for anything else, which ends as a swipe.
  bool _sloppyEdgeTap(PointerEvent e, double velocity, Size size) {
    if (e.kind != PointerDeviceKind.touch ||
        _swipeAxis != 1 ||
        _awaitingPiece ||
        _severalFingers ||
        !widget.enabled) {
      return false;
    }
    if ((e.position - _dragFrom).distance > _tapForgiveness) return false;
    // A short flick that turns the page keeps its own way.
    if (!_quickSwipe && _swipeTurnDir(velocity) != 0) return false;
    final dir = _turnAt(e.localPosition, size);
    if (dir == 0) return false;
    _swipeAxis = 0;
    _drag = Offset.zero;
    if (_swipeDx != 0) _settleTo(0);
    step(dir);
    return true;
  }
}

/// While annotating, or in scroll mode, a finger draws or scrolls, so a
/// sideways swipe turns the page only when very fast ([fastSwipeTurn])
/// and the page isn't zoomed. It's judged when the finger lifts; a second
/// finger, a pen or a mouse never turns this way.
extension _FastSwipe on ScoreViewState {
  bool get _fastSwipes =>
      widget.prefs.swipe &&
      widget.reflow == null &&
      (widget.annotating || (widget.scrollMode && widget.enabled));

  void _fastDown(PointerDownEvent e) {
    if (_fast != null || _fingers > 1) {
      _fast = null;
      return;
    }
    if (e.kind != PointerDeviceKind.touch || !_fastSwipes || _zoomed) return;
    _fast = (
      pointer: e.pointer,
      from: e.position,
      speed: VelocityTracker.withKind(e.kind)
        ..addPosition(e.timeStamp, e.position),
    );
  }

  void _fastMove(PointerMoveEvent e) {
    if (_fast case final f? when f.pointer == e.pointer) {
      f.speed.addPosition(e.timeStamp, e.position);
    }
  }

  void _fastUp(PointerEvent e, {required bool cancelled}) {
    final f = _fast;
    if (f == null || f.pointer != e.pointer) return;
    _fast = null;
    if (cancelled || !_fastSwipes || _zoomed) return;
    final dir = fastSwipeTurn(
      e.position - f.from,
      f.speed.getVelocity().pixelsPerSecond.dx,
    );
    if (dir != 0) _step(dir);
  }
}
