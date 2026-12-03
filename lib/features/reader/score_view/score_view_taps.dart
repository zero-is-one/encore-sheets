part of 'score_view.dart';

/// Gestures on the page: stylus markup, hold to annotate, the unlock
/// ring, and taps on zones and corners (double taps, locked taps).
extension _Taps on ScoreViewState {
  void _onTapUp(TapUpDetails d, Size size) {
    // The finger moved the page: it was a swipe, however short.
    if (!widget.enabled || _swipeEngaged) return;
    final now = DateTime.now();
    final isDouble =
        _lastTap != null &&
        now.difference(_lastTap!) < const Duration(milliseconds: 300);
    final hit = hitZone(
      widget.prefs,
      Offset(d.localPosition.dx / size.width, d.localPosition.dy / size.height),
      cornersActive: widget.controlsHidden && !widget.performing,
    );
    if (hit.corner case final c?) return widget.onCorner?.call(c);
    // Reflow scrolling by itself: the centre pauses and resumes it.
    if (widget.reflow != null && widget.reflowScroll && hit.edge == 0) {
      return widget.onReflowPlayPause?.call();
    }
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
      // The first tap already showed or hid the controls: put them back.
      _undoTap?.call();
      _undoTap = null;
      _lastTap = null;
      // Zoomed in or out: a double tap goes back to the fit.
      if (_offBase) return _resetZoom();
      widget.onDisplayOptions();
      return;
    }
    // Toggle at once rather than wait out the double-tap window.
    _lastTap = now;
    _undoTap = widget.onToggleControls();
  }

  Widget _gestures() {
    return LayoutBuilder(
      builder: (context, box) => Listener(
        onPointerDown: (e) {
          _countFinger(e, 1);
          // Settings › Stylus › Start marking up on touch.
          if (e.kind == PointerDeviceKind.stylus &&
              widget.enabled &&
              !widget.performing &&
              StylusPrefs.shared.startOnTouch) {
            widget.onAnnotate();
            widget.onStylusMarkup?.call();
            return;
          }
          if (_canHold) _ring.show(e.localPosition);
          if (widget.performing) _unlock.down(e.pointer, e.localPosition);
          _dragDown(e);
        },
        onPointerMove: (e) {
          _ring.moved(e.localPosition);
          _dragMove(e);
        },
        onPointerUp: (e) {
          _countFinger(e, -1);
          _ring.hide();
          _unlock.up(e.pointer);
          _dragUp(e);
        },
        onPointerCancel: (e) {
          _countFinger(e, -1);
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
                  if (_swipeEngaged) return;
                  _ring.hide();
                  widget.onAnnotate();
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
  /// A finger [e] went down (+1) or up (-1): rebuild when one finger
  /// starts or stops being the only one, which turns panning off or on.
  void _countFinger(PointerEvent e, int change) {
    if (e.kind != PointerDeviceKind.touch) return;
    final wasPanning = _panEnabled;
    _fingers = math.max(0, _fingers + change);
    if (wasPanning != _panEnabled) _refresh();
  }
}
