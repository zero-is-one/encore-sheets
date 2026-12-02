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

  /// The spread turns start from: the one showing, or the one a turn just
  /// landed on before the reader has caught up with it.
  int get _turnFrom => _dragTurnPage ?? widget.page;

  /// A turn still sliding in lands now, wherever it is: the spread it
  /// brings becomes the current one (a whole span over, so nothing moves
  /// on screen), and the next turn or swipe goes on from there.
  void _landNow() {
    final l = _landing;
    if (l == null) return;
    _landing = null;
    _settle.stop();
    _afterSettle = null;
    _dragTurnPage = l.target;
    _swipeDx += l.dir * _swipeSpan;
    widget.onTurn(l.dir);
  }

  void _swipeStart() {
    if (_landing != null) {
      _landNow();
    } else if (_arriving != 0) {
      _landArrival();
    } else {
      _settle.stop();
      _afterSettle = null;
    }
    _drag = Offset(_swipeDx, 0);
    _swipeFromDx = _swipeDx;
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
        _hasSpread(_turnFrom + dir * _swipeStep) || _piece(dir) != null;
    final w = _swipeSpan;
    // Only the sliding sheets follow this ([_swipeStrip]).
    _swipeDx = (hasNext ? dx : dx * 0.3).clamp(-w, w);
  }

  void _swipeEnd(double velocity) {
    if (_quickSwipe) return _quickSwipeEnd();
    final dx = _swipeDx;
    final cancelled = _swipeAxis == -1;
    _swipeAxis = 0;
    _drag = Offset.zero;
    if (dx == 0) return;
    if (cancelled) return _settleTo(0);
    // The way this swipe went, not where the sheets ended up: a swipe that
    // began on a page still sliding in ([_landNow], [_landArrival]) starts
    // off-centre, and one flick is one page on from that page.
    final moved = dx - _swipeFromDx;
    final flungDir = velocity.abs() > 300 ? (velocity < 0 ? 1 : -1) : 0;
    final int dir;
    if (flungDir != 0 && moved.abs() > 20 && (moved < 0) == (flungDir > 0)) {
      dir = flungDir;
    } else if (moved.abs() >= _swipeWidth * 0.25) {
      dir = moved < 0 ? 1 : -1;
    } else if (dx.abs() > _swipeSpan / 2) {
      // Let go part-way: whichever sheet shows most.
      dir = dx < 0 ? 1 : -1;
    } else {
      return _settleTo(0);
    }
    final target = _turnFrom + dir * _swipeStep;
    if (!_hasSpread(target)) {
      final onPast = widget.onSwipedPast;
      if (_piece(dir) != null && onPast != null) {
        // The neighbouring piece stays where the swipe left it until the
        // reader for it takes over.
        return _arrive(dir, onPast);
      }
      _settleTo(0);
      return widget.onTurn(dir);
    }
    // The neighbour is already in place: no turn animation for it.
    _slideTo(target, dir);
  }

  /// A tap, key or pedal turn slides the next spread in as a swipe would
  /// bring it (Settings › Page transitions › Slide), and past this piece's
  /// end slides the neighbouring piece in (any transition but off). False
  /// when the caller should turn without it.
  ///
  /// A turn while one is still sliding in lands that one at once and
  /// slides on from where the sheets are, so however fast the turns come
  /// the pages keep up, and stop as soon as the turns do.
  bool _slideTurn(int dir) {
    final g = GeneralSettings.shared;
    if (_quickSwipe || g.reduceMotion || g.transition == PageTransition.off) {
      return false;
    }
    if (_settle.isAnimating) {
      if (_landing != null) {
        _landNow();
      } else if (_arriving != 0) {
        // A piece on its way in lands at once, as a page does: a turn the
        // same way carries on into it, the other way sends it back.
        if (dir != _arriving) {
          _settleTo(0);
          return true;
        }
        _landArrival(more: 1);
        return true;
      } else if (_afterSettle != null) {
        return true;
      } else {
        _settle.stop(); // a swipe springing back
      }
    }
    final target = _turnFrom + dir * _swipeStep;
    if (!_hasSpread(target)) {
      final onPast = widget.onSwipedPast;
      if (_piece(dir) == null || onPast == null) {
        // Nothing to slide in: what landed settles, then the reader
        // turns (a toast, or the next score).
        if (_swipeDx != 0) _settleTo(0);
        return false;
      }
      _arrive(dir, onPast);
      return true;
    }
    if (g.transition != PageTransition.slide) {
      if (_swipeDx != 0) _settleTo(0);
      return false;
    }
    _slideTo(target, dir);
    return true;
  }

  /// Slides the neighbouring piece [dir] in; once it's in place the reader
  /// moves on to it.
  void _arrive(int dir, void Function(int dir, int more) onPast) {
    // Its own way, not [_arriving]: a settle clears that as it ends.
    _settleTo(-dir * _swipeSpan, then: () => _landArrival(way: dir));
    _arriving = dir;
  }

  /// The piece sliding in lands now, wherever it is: the reader moves on
  /// to it, its page becomes the current one (a whole span over, so
  /// nothing moves on screen), and a swipe under the finger goes on from
  /// there. [more] turns follow it, asked for while it slid in.
  void _landArrival({int? way, int more = 0}) {
    final dir = way ?? _arriving;
    if (dir == 0) return;
    _arriving = 0;
    _settle.stop();
    _afterSettle = null;
    _swipeDx += dir * _swipeSpan;
    widget.onSwipedPast?.call(dir, more);
  }

  /// Slides the spread at [target] in, from wherever the sheets are.
  void _slideTo(int target, int dir) {
    _settleTo(-dir * _swipeSpan, then: () => _landTurn(target, dir));
    _landing = (target: target, dir: dir);
  }

  /// The spread at [target] has slid into place: it becomes the current
  /// one without a turn animation.
  void _landTurn(int target, int dir) {
    _landing = null;
    _dragTurnPage = target;
    _swipeDx = 0;
    _settle.value = 0;
    widget.onTurn(dir);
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
    _landing = null;
    _arriving = 0;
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
          _arriving = 0;
          then?.call();
        });
  }

  /// [current] with the previous and next spreads beside it, offset by the
  /// swipe. Each is keyed by its first page, so the one swiped in keeps
  /// its pages when it becomes the current one; pages further on are
  /// drawn ahead by [PageRenders] ([_Ahead]).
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
              // Its own layer: a slide only moves the finished spread,
              // never draws it again.
              child: RepaintBoundary(
                child: IgnorePointer(
                  ignoring: first != widget.page,
                  child: child,
                ),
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
        // The spreads above are built once; a swipe or slide only moves
        // them, frame by frame, from here.
        return ListenableBuilder(
          listenable: Listenable.merge([_zoom, _slide]),
          builder: (context, _) => Stack(
            children: [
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
