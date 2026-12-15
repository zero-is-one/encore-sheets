part of 'score_view.dart';

/// Gestures on the page: stylus markup, holds, the
/// unlock ring, taps with several fingers ([_MultiTaps]), and taps on
/// zones and corners (locked taps).
extension _Taps on ScoreViewState {
  void _onTapUp(TapUpDetails d, Size size) {
    // The finger moved the page: it was a swipe, however short.
    if (!widget.enabled || _dragEngaged) return;
    // Another finger joined it: a tap with several fingers, not this one.
    if (d.kind == PointerDeviceKind.touch && _severalFingers) return;
    final now = DateTime.now();
    final hit = _hitAt(d.localPosition, size);
    if (hit.corner case final c?) return widget.onCorner?.call(c);
    // Reflow scrolling by itself: the centre pauses and resumes it.
    if (widget.reflow != null && widget.reflowScroll && hit.edge == 0) {
      return widget.onReflowPlayPause?.call();
    }
    final action = _actionFor(hit);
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
    widget.onToggleControls();
  }

  /// The zone a touch at [local] lands in, on a view [size] big.
  ZoneHit _hitAt(Offset local, Size size) => hitZone(
    widget.prefs,
    Offset(local.dx / size.width, local.dy / size.height),
    cornersActive:
        (widget.controlsHidden?.call() ?? false) && !widget.performing,
  );

  /// What a tap on [hit] does. Performing: the edges always turn, the
  /// centre does nothing.
  ZoneAction _actionFor(ZoneHit hit) => !widget.performing
      ? hit.action
      : switch (hit.edge) {
          < 0 => ZoneAction.previous,
          > 0 => ZoneAction.next,
          _ => ZoneAction.nothing,
        };

  /// The turn a tap at [local] asks for: -1 back, 1 on, 0 anything else
  /// (a corner, the centre, a zone set to something other than turning).
  int _turnAt(Offset local, Size size) {
    final hit = _hitAt(local, size);
    if (hit.corner != null) return 0;
    return switch (_actionFor(hit)) {
      ZoneAction.previous => -1,
      ZoneAction.next => 1,
      _ => 0,
    };
  }

  Widget _gestures() {
    return LayoutBuilder(
      builder: (context, box) => Listener(
        onPointerDown: (e) {
          _countFinger(e, 1);
          _fingerDown(e);
          // Settings › Stylus › Start marking up on touch.
          if (e.kind == PointerDeviceKind.stylus &&
              widget.enabled &&
              !widget.performing &&
              StylusPrefs.shared.startOnTouch) {
            widget.onAnnotate();
            widget.onStylusMarkup?.call();
            return;
          }
          if (_canHold && !_severalFingers) _ring.show(e.localPosition);
          if (widget.performing) _unlock.down(e.pointer, e.localPosition);
          _dragDown(e);
        },
        onPointerMove: (e) {
          // A hold with several fingers ends in [_fingerMove].
          if (!_severalFingers) _ring.moved(e.localPosition);
          _fingerMove(e);
          _dragMove(e);
        },
        onPointerUp: (e) {
          _countFinger(e, -1);
          _fingerUp(e);
          _ring.hide();
          _unlock.up(e.pointer);
          _dragUp(e, size: box.biggest);
        },
        onPointerCancel: (e) {
          _countFinger(e, -1);
          _fingerUp(e, cancelled: true);
          _ring.hide();
          _unlock.up(e.pointer);
          _dragUp(e, cancelled: true);
        },
        // A trackpad's swipe goes through the zoom's gesture.
        onPointerPanZoomStart: (_) => _pointerGesture = false,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: (d) => _onTapUp(d, box.biggest),
          onLongPress: _canHold
              ? () {
                  if (_dragEngaged || _severalFingers) return;
                  _ring.hide();
                  widget.onGesture?.call(ReaderGesture.hold);
                }
              : null,
          child: Stack(
            children: [
              Positioned.fill(
                child: widget.reflow != null
                    ? _reflowStrip(widget.reflow!)
                    : widget.scrollMode
                    ? _scrollView()
                    : _pagedView(),
              ),
              Positioned.fill(child: HoldRing(controller: _ring)),
              Positioned.fill(
                child: UnlockRing(
                  controller: _unlock,
                  onUnlock: () => widget.onUnlock?.call(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

extension _Fingers on ScoreViewState {
  /// A finger [e] went down (+1) or up (-1): when one finger starts or
  /// stops being the only one, panning turns off or on, and only the zoom
  /// builds again ([_syncPan]).
  void _countFinger(PointerEvent e, int change) {
    if (e.kind != PointerDeviceKind.touch) return;
    _fingers = math.max(0, _fingers + change);
    _syncPan();
  }
}
