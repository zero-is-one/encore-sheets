part of 'score_view.dart';

/// Paged mode: while swiping, the page follows the finger with the
/// neighbouring page (or spread) beside it, then settles on whichever one
/// the swipe chose. Past the first or last page of a setlist piece, the
/// neighbouring piece comes in the same way ([ScoreView.onSwipedPast]).
/// Past the ends of anything else the page only gives a little, and
/// letting go hands the turn to [ScoreView.onTurn] (a toast, or the next
/// score in the library).
extension _Swipe on ScoreViewState {
  bool get _canSwipe => widget.enabled && widget.prefs.swipe && !_zoomed;

  /// Pages per turn, as [ScoreView.onTurn] counts them.
  int get _swipeStep =>
      widget.twoUp &&
          switch (GeneralSettings.shared.advance) {
            PageAdvance.single || PageAdvance.alternate => false,
            _ => true,
          }
      ? 2
      : 1;

  /// Half-page and alternate turns change part of the screen, so a swipe
  /// just turns: nothing slides in beside the page.
  bool get _quickSwipe => widget.layout.halfView || widget.layout.alternate;

  bool _hasSpread(int first) => first >= 0 && first < _pageCount;

  double get _swipeWidth => context.size?.width ?? 1;

  void _swipeStart() {
    _settle.stop();
    _drag = Offset(_swipeDx, 0);
    _swipeAxis = _swipeDx == 0 ? 0 : 1;
  }

  void _swipeUpdate(Offset delta) {
    _drag += delta;
    if (!_canSwipe || _quickSwipe) return;
    // Decide once whether this is a sideways swipe.
    if (_swipeAxis == 0 && _drag.distance > 12) {
      _swipeAxis = _drag.dx.abs() > _drag.dy.abs() ? 1 : -1;
    }
    if (_swipeAxis != 1) return;
    final dx = _drag.dx;
    final dir = dx < 0 ? 1 : -1;
    final hasNext =
        _hasSpread(widget.page + dir * _swipeStep) || _piece(dir) != null;
    final w = _swipeWidth;
    _swipeDx = (hasNext ? dx : dx * 0.3).clamp(-w, w);
    _refresh();
  }

  void _swipeEnd(double velocity) {
    if (_quickSwipe) return _quickSwipeEnd();
    final dx = _swipeDx;
    _swipeAxis = 0;
    _drag = Offset.zero;
    if (dx == 0) return;
    final dir = dx < 0 ? 1 : -1;
    final flung = velocity.abs() > 300 && (velocity < 0) == (dx < 0);
    final w = _swipeWidth;
    if (dx.abs() < w * 0.25 && !(flung && dx.abs() > 20)) {
      return _settleTo(0);
    }
    final target = widget.page + dir * _swipeStep;
    if (!_hasSpread(target)) {
      final onPast = widget.onSwipedPast;
      if (_piece(dir) != null && onPast != null) {
        // The neighbouring piece stays where the swipe left it until the
        // reader for it takes over.
        return _settleTo(-dir * w, then: () => onPast(dir));
      }
      _settleTo(0);
      return widget.onTurn(dir);
    }
    _settleTo(
      -dir * w,
      then: () {
        // The neighbour is already in place: no turn animation for it.
        _dragTurnPage = target;
        _swipeDx = 0;
        _settle.value = 0;
        widget.onTurn(dir);
      },
    );
  }

  /// A tap, key or pedal turn past this piece's end: the neighbouring
  /// piece slides in as a swipe would bring it, rather than appearing at
  /// once. False when there is nothing to slide in (or motion is off).
  bool _slidePast(int dir) {
    final onPast = widget.onSwipedPast;
    final g = GeneralSettings.shared;
    if (onPast == null || _quickSwipe || _zoomed) return false;
    if (g.reduceMotion || g.transition == PageTransition.off) return false;
    if (_hasSpread(widget.page + dir * _swipeStep)) return false;
    if (_piece(dir) == null) return false;
    // Already sliding: the piece is on its way in.
    if (_settle.isAnimating) return true;
    _settleTo(-dir * _swipeWidth, then: () => onPast(dir));
    return true;
  }

  void _quickSwipeEnd() {
    final d = _drag;
    _swipeAxis = 0;
    _drag = Offset.zero;
    if (_canSwipe && d.dx.abs() > 50 && d.dx.abs() > d.dy.abs()) {
      widget.onTurn(d.dx < 0 ? 1 : -1);
    }
  }

  void _settleTo(double target, {VoidCallback? then}) {
    final motion = !GeneralSettings.shared.reduceMotion;
    final distance = (target - _swipeDx).abs() / _swipeWidth;
    _settle.value = _swipeDx;
    _settle
        .animateTo(
          target,
          duration: Duration(
            milliseconds: motion ? (120 + 180 * distance).round() : 0,
          ),
          curve: Curves.easeOutCubic,
        )
        .then((_) => then?.call());
  }

  /// [current] with the previous and next spreads beside it, offset by the
  /// swipe. Each is keyed by its first page, so the one swiped in keeps its
  /// rendered pages when it becomes the current one.
  Widget _swipeStrip(Widget current, Widget Function(int first) spread) {
    final step = _swipeStep;
    final peek = !_quickSwipe && (_canSwipe || _swipeDx != 0);
    Widget at(int first, double offset, Widget child) => Positioned.fill(
      key: ValueKey(first),
      child: Transform.translate(
        offset: Offset(offset, 0),
        child: IgnorePointer(ignoring: first != widget.page, child: child),
      ),
    );
    return LayoutBuilder(
      builder: (context, box) {
        final w = box.maxWidth;
        final prev = widget.page - step;
        final next = widget.page + step;
        final before = _piece(-1);
        final after = _piece(1);
        return ClipRect(
          child: Stack(
            children: [
              if (peek && _hasSpread(prev))
                at(prev, _swipeDx - w, spread(prev))
              else if (peek && before != null)
                at(-1, _swipeDx - w, _pieceSpread(before, -1)),
              if (peek && _hasSpread(next))
                at(next, _swipeDx + w, spread(next))
              else if (peek && after != null)
                at(_pageCount, _swipeDx + w, _pieceSpread(after, 1)),
              at(widget.page, _swipeDx, current),
            ],
          ),
        );
      },
    );
  }
}
