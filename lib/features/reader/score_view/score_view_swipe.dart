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

  /// Stage between one sheet and the next as they slide.
  static const _sheetGap = 16.0;

  /// How far a whole turn slides: a screen and the gap.
  double get _swipeSpan => _swipeWidth + _sheetGap;

  void _swipeStart() {
    _settle.stop();
    _afterSettle = null;
    _settleTurns = false;
    _queuedTurns = 0;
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
    final w = _swipeSpan;
    _swipeDx = (hasNext ? dx : dx * 0.3).clamp(-w, w);
    _refresh();
  }

  void _swipeEnd(double velocity) {
    if (_quickSwipe) return _quickSwipeEnd();
    final dx = _swipeDx;
    final cancelled = _swipeAxis == -1;
    _swipeAxis = 0;
    _drag = Offset.zero;
    if (dx == 0) return;
    if (cancelled) return _settleTo(0);
    final dir = dx < 0 ? 1 : -1;
    final flung = velocity.abs() > 300 && (velocity < 0) == (dx < 0);
    if (dx.abs() < _swipeWidth * 0.25 && !(flung && dx.abs() > 20)) {
      return _settleTo(0);
    }
    final w = _swipeSpan;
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
    // The neighbour is already in place: no turn animation for it.
    _settleTo(-dir * w, then: () => _landTurn(target, dir));
    _settleTurns = true;
  }

  /// A tap, key or pedal turn slides the next spread in as a swipe would
  /// bring it (Settings › Page transitions › Slide), and past this piece's
  /// end slides the neighbouring piece in (any transition but off). False
  /// when the caller should turn without it.
  bool _slideTurn(int dir) {
    final g = GeneralSettings.shared;
    if (_quickSwipe || g.reduceMotion || g.transition == PageTransition.off) {
      return false;
    }
    if (_settle.isAnimating) {
      if (_settleTurns) {
        // Turns in quick succession: each slides in after the one
        // sliding now. The other way first takes back a queued turn,
        // then sends the sliding page back.
        if (dir == _slideDir) {
          _queuedTurns = math.min(_queuedTurns + 1, 8);
        } else if (_queuedTurns > 0) {
          _queuedTurns--;
        } else {
          _settleTo(0);
        }
        return true;
      }
      // A piece on its way in: let it come.
      if (_afterSettle != null) return true;
      _settle.stop(); // a swipe springing back
    }
    final target = widget.page + dir * _swipeStep;
    final w = _swipeSpan;
    if (!_hasSpread(target)) {
      final onPast = widget.onSwipedPast;
      if (_piece(dir) == null || onPast == null) return false;
      _settleTo(-dir * w, then: () => onPast(dir));
      return true;
    }
    if (g.transition != PageTransition.slide) return false;
    _settleTo(-dir * w, then: () => _landTurn(target, dir));
    _settleTurns = true;
    _slideDir = dir;
    return true;
  }

  /// The spread at [target] has slid into place: it becomes the current
  /// one without a turn animation. A queued turn slides on from there once
  /// the reader has moved to it.
  void _landTurn(int target, int dir) {
    _dragTurnPage = target;
    _swipeDx = 0;
    _settle.value = 0;
    widget.onTurn(dir);
    if (_queuedTurns == 0) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _queuedTurns == 0) return;
      _queuedTurns--;
      _step(dir);
      if (!_settleTurns) _queuedTurns = 0;
    });
  }

  /// A second finger came down: a one-finger swipe that led into the
  /// pinch springs back, and the rest of the gesture doesn't swipe.
  void _cancelSwipe() {
    if (_swipeAxis == -1) return;
    _swipeAxis = -1;
    if (_swipeDx != 0 && !_settle.isAnimating) _settleTo(0);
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
    final distance = (target - _swipeDx).abs() / _swipeSpan;
    _settle.value = _swipeDx;
    // A settle stopped part-way never completes: what was to follow it is
    // dropped, or replaced by the next one's.
    _afterSettle = then;
    _settleTurns = false;
    _settle
        .animateTo(
          target,
          duration: Duration(
            milliseconds: motion ? (90 + 140 * distance).round() : 0,
          ),
          curve: Curves.easeOutCubic,
        )
        .then((_) {
          if (_afterSettle != then) return;
          _afterSettle = null;
          _settleTurns = false;
          then?.call();
        });
  }

  /// [current] with the previous and next spreads beside it, offset by the
  /// swipe, and the ones after those off screen, drawing ahead of quick
  /// turns. Each is keyed by its first page, so the one swiped in keeps
  /// its rendered pages when it becomes the current one.
  Widget _swipeStrip(Widget current, Widget Function(int first) spread) {
    final step = _swipeStep;
    // Built whenever the page can slide (by swipe, tap, key or pedal), so
    // the page coming in is drawn before it shows.
    final peek = !_quickSwipe;
    // The strip sits inside the zoom, but each spread shows at its own
    // zoom ([_zoomFor]; a neighbouring piece at the fit's), offset on the
    // screen: undo the current zoom, move, then apply the spread's own.
    Widget at(int first, double offset, Widget child) {
      final own = first == widget.page
          ? _zoom.value
          : _hasSpread(first)
          ? _zoomFor(first)
          : _baseZoom();
      // Each spread is cut to its own screen, so a zoomed page never draws
      // over the one beside it.
      return Positioned.fill(
        key: ValueKey(first),
        child: Transform(
          transform: Matrix4.inverted(
            _zoom.value,
          ).multiplied(Matrix4.translationValues(offset, 0, 0)),
          child: ClipRect(
            child: Transform(
              transform: own,
              child: IgnorePointer(
                ignoring: first != widget.page,
                child: child,
              ),
            ),
          ),
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, box) {
        final w = box.maxWidth + _sheetGap;
        final prev = widget.page - step;
        final next = widget.page + step;
        final ahead = [
          if (peek && _hasSpread(prev - step)) prev - step,
          if (peek && _hasSpread(next + step)) next + step,
        ];
        final before = _piece(-1);
        final after = _piece(1);
        final previous = peek && _hasSpread(prev)
            ? spread(prev)
            : peek && before != null
            ? _pieceSpread(before, -1)
            : null;
        final following = peek && _hasSpread(next)
            ? spread(next)
            : peek && after != null
            ? _pieceSpread(after, 1)
            : null;
        return ListenableBuilder(
          listenable: _zoom,
          builder: (context, _) => Stack(
            children: [
              for (final first in ahead)
                at(
                  first,
                  _swipeDx + (first - widget.page) / step * w,
                  spread(first),
                ),
              if (previous != null)
                at(_hasSpread(prev) ? prev : -1, _swipeDx - w, previous),
              if (following != null)
                at(
                  _hasSpread(next) ? next : _pageCount,
                  _swipeDx + w,
                  following,
                ),
              at(widget.page, _swipeDx, current),
            ],
          ),
        );
      },
    );
  }
}
