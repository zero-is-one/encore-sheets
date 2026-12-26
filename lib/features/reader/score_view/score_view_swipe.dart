part of 'score_view.dart';

/// Paged mode: while swiping, the page follows the finger with the
/// neighbouring page (or spread) beside it, then settles on whichever one
/// the swipe chose. Past the first or last page of a setlist piece, the
/// neighbouring piece comes in the same way ([ScoreView.onSwipedPast]).
/// Past the ends of anything else the page only gives a little, and
/// letting go hands the turn to [ScoreView.onTurn] (a toast, or the next
/// score in the library).
extension _Swipe on ScoreViewState {
  /// Zoomed or not: a zoomed page slides as a whole sheet.
  bool get _canSwipe => widget.enabled && widget.prefs.swipe;

  /// Pages per turn, as [ScoreView.onTurn] counts them.
  int get _swipeStep =>
      widget.leadsSpread ||
          widget.twoUp &&
              switch (widget.layout.advance) {
                PageAdvance.single || PageAdvance.alternate => false,
                _ => true,
              }
      ? 2
      : 1;

  /// Half-page and alternate turns change part of the screen, so a swipe
  /// just turns: nothing slides in beside the page.
  bool get _quickSwipe => widget.layout.halfView || widget.layout.alternate;

  bool _hasSpread(int first) {
    if (first < 0 || first >= _pageCount) return false;
    return !widget.twoUp ||
        _swipeStep == 2 ||
        first < _pageCount - 1 ||
        widget.nextPiece != null;
  }

  double get _swipeWidth => context.size?.width ?? 1;

  /// Stage between one sheet and the next as they slide.
  static const _sheetGap = 16.0;

  /// How far a whole turn slides: a screen and the gap.
  double get _swipeSpan => _swipeWidth + _sheetGap;

  /// The spread turns start from: the one showing, or the one a turn just
  /// landed on before the reader has caught up with it.
  int get _turnFrom => _dragTurnPage ?? widget.page;

  /// Commit the running slide. Carry its relative position into a new drag
  /// or into another slide within the same piece.
  void _landSlide({bool carry = false}) {
    final turn = _pendingSlide;
    if (turn == null) return;
    _pendingSlide = null;
    _settle.stop();
    _slide.value = carry ? _slide.value + turn.dir : 0;
    if (turn.page case final page?) {
      _dragTurnPage = page;
      widget.onTurn(turn.dir);
    } else {
      widget.onSwipedPast?.call(turn.dir);
      if (!_awaitingPiece) {
        // No piece came in: nothing to turn on from.
        _slide.value = 0;
        _queuedSteps.clear();
      }
    }
  }

  /// The rest of a slide into the neighbouring piece, quicker: another
  /// turn is waiting on it.
  void _hurrySlide(({int dir, int? page}) turn) {
    final target = -turn.dir.toDouble();
    final left = (target - _slide.value).abs();
    if (left == 0) return;
    _settleTo(
      target,
      turn: turn,
      button: true,
      duration: Duration(milliseconds: (120 * left).round().clamp(40, 120)),
    );
  }

  void _swipeStart() {
    if (_pendingSlide != null) {
      _landSlide(carry: true);
    } else {
      _settle.stop();
    }
    _drag = Offset(_swipeDx, 0);
    _swipeFrom = _slide.value;
    _swipeAxis = _swipeDx == 0 ? 0 : 1;
  }

  void _swipeUpdate(Offset delta) {
    _drag += delta;
    _updateSwipeOffset();
  }

  void _updateSwipeOffset() {
    if (_awaitingPiece || !_canSwipe || _quickSwipe) return;
    // Decide once whether this is a sideways swipe.
    if (_swipeAxis == 0 && _drag.distance > 12) {
      _swipeAxis = _drag.dx.abs() > _drag.dy.abs() ? 1 : -1;
    }
    if (_swipeAxis != 1) return;
    final dx = _drag.dx;
    final dir = dx < 0 ? 1 : -1;
    final hasNext =
        _hasSpread(_turnFrom + dir * _swipeStep) ||
        (widget.canCross?.call(dir) ?? (_piece(dir) != null));
    final w = _swipeSpan;
    // Only the sliding sheets follow this ([_swipeStrip]).
    _swipeDx = (hasNext ? dx : dx * 0.3).clamp(-w, w);
  }

  void _swipeEnd(double velocity) {
    if (_swipeAxis == -1) {
      _swipeAxis = 0;
      _drag = Offset.zero;
      if (_swipeDx != 0) _settleTo(0);
      return;
    }
    if (_awaitingPiece) {
      _queuedSwipeEnd = velocity;
      return;
    }
    if (!_canSwipe) {
      _swipeAxis = 0;
      _drag = Offset.zero;
      if (_swipeDx != 0) _settleTo(0);
      return;
    }
    if (_quickSwipe) {
      if (_swipeDx != 0) _settleTo(0);
      return _quickSwipeEnd();
    }
    final dx = _swipeDx;
    final dir = _swipeTurnDir(velocity);
    _swipeAxis = 0;
    _drag = Offset.zero;
    if (dx == 0) return;
    if (dir == 0) return _settleTo(0, releaseVelocity: velocity);
    final target = _turnFrom + dir * _swipeStep;
    if (!_hasSpread(target)) {
      if (_piece(dir) != null && widget.onSwipedPast != null) {
        return _slideTo(null, dir, releaseVelocity: velocity);
      }
      _settleTo(0);
      return widget.onTurn(dir);
    }
    // The neighbour is already in place: no turn animation for it.
    _slideTo(target, dir, releaseVelocity: velocity);
  }

  /// The turn a sideways swipe let go at [velocity] makes: 1 on, -1 back,
  /// 0 when the sheets spring back.
  int _swipeTurnDir(double velocity) {
    final dx = _swipeDx;
    if (dx == 0) return 0;
    // The way this swipe went, not where the sheets ended up: a swipe that
    // began on a page still sliding in ([_landSlide]) starts
    // off-centre, and one flick is one page on from that page.
    final moved = dx - _swipeFrom * _swipeSpan;
    final flungDir = velocity.abs() > 300 ? (velocity < 0 ? 1 : -1) : 0;
    // Zoomed in, a quick swipe a little way across is enough.
    final zoomedDir = _zoomed ? zoomedFlingTurn(moved, velocity) : 0;
    if (zoomedDir != 0) return zoomedDir;
    if (flungDir != 0 && moved.abs() > 20 && (moved < 0) == (flungDir > 0)) {
      return flungDir;
    }
    if (moved.abs() >= _swipeWidth * 0.25) return moved < 0 ? 1 : -1;
    // Let go part-way: whichever sheet shows most.
    if (dx.abs() > _swipeSpan / 2) return dx < 0 ? 1 : -1;
    return 0;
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
    if (_pendingSlide case final turn?) {
      if (turn.page == null) {
        if (dir != turn.dir && _queuedSteps.isEmpty) {
          _queuedSteps.clear();
          _settleTo(0, button: true);
        } else {
          // Opening the next piece builds the whole reader: done half-way
          // through the slide, the sheets stall there. So the slide lands
          // first (sped up), the piece arrives, and this turn slides on
          // from it ([_documentChanged] plays the queued turns).
          _queuedSteps.add(dir);
          if (_queuedSteps.length > 1) {
            _landSlide();
          } else {
            _hurrySlide(turn);
          }
        }
        return true;
      }
      _landSlide(carry: true);
    }
    if (_quickSwipe ||
        g.reduceMotion ||
        Motion.reduced ||
        g.transition == PageTransition.off) {
      if (_swipeDx != 0) _settleTo(0);
      return false;
    }
    final target = _turnFrom + dir * _swipeStep;
    if (!_hasSpread(target)) {
      if (_piece(dir) == null || widget.onSwipedPast == null) {
        // Nothing to slide in: what landed settles, then the reader
        // turns (a toast, or the next score).
        if (_swipeDx != 0) _settleTo(0);
        return false;
      }
      _slideTo(null, dir, button: true);
      return true;
    }
    if (g.transition != PageTransition.slide) {
      if (_swipeDx != 0) _settleTo(0);
      return false;
    }
    _slideTo(target, dir, button: true);
    return true;
  }

  /// A turn while a tall page is sliding in, which it would step down (or
  /// up) first: the slide lands at once, and the turn is taken on that page
  /// once it's built. Sliding on from it, as from a page that shows whole,
  /// would skip its music. False (and nothing done) otherwise.
  bool _stepIncoming(int dir) {
    final page = _pendingSlide?.page;
    if (page == null || !_tallStepsOn(page, dir)) return false;
    _queuedSteps.add(dir);
    _awaitingPage = true;
    _landSlide();
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        _awaitingPage = false;
        if (mounted && !_awaitingPiece) _playQueuedSteps();
      })
      ..ensureVisualUpdate();
    return true;
  }

  /// Takes the turns that waited, each once: one that starts a slide into
  /// yet another piece makes the next wait again (it goes back on the
  /// list), and playing the list until it's empty would then never end.
  void _playQueuedSteps() {
    final waiting = [..._queuedSteps];
    _queuedSteps.clear();
    for (final dir in waiting) {
      _step(dir);
    }
  }

  void _slideTo(
    int? page,
    int dir, {
    bool button = false,
    double releaseVelocity = 0,
  }) => _settleTo(
    -dir.toDouble(),
    turn: (dir: dir, page: page),
    button: button,
    releaseVelocity: releaseVelocity,
  );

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

  void _settleTo(
    double target, {
    ({int dir, int? page})? turn,
    bool button = false,
    double releaseVelocity = 0,
    Duration? duration,
  }) {
    final delta = target - _slide.value;
    duration = GeneralSettings.shared.reduceMotion || Motion.reduced
        ? Duration.zero
        : duration ??
              slideSettleDuration(
                distance: delta.abs(),
                button: button,
                speedTowardTarget: releaseVelocity * delta.sign / _swipeSpan,
              );
    final revision = ++_settleRevision;
    _settle.value = _slide.value;
    _pendingSlide = turn;
    // Even motion over the whole slide, easing off at the end: a steeper
    // curve does most of the move in the first frames and reads as a jump.
    _settle.animateTo(target, duration: duration, curve: Curves.easeOut).then((
      _,
    ) {
      if (mounted && _settleRevision == revision) _landSlide();
    });
  }

  /// [current] with the previous and next spreads beside it, offset by the
  /// swipe. Each is keyed by its document and first page, so the one
  /// swiped in keeps its pages when it becomes the current one, also when
  /// it's the next setlist piece's (it never shows blank paper while
  /// drawn again); pages further on are drawn ahead by [PageRenders]
  /// ([_Ahead]).
  Widget _swipeStrip(Widget current, Widget Function(int first) spread) {
    final step = _swipeStep;
    // Built whenever the page can slide (by swipe, tap, key or pedal), so
    // the page coming in is drawn before it shows.
    final peek = !_quickSwipe;
    // The zoom a neighbouring spread shows at: its own, or its piece's.
    Matrix4 ownZoom(int first) => _hasSpread(first)
        ? _zoomFor(first)
        : _neighbourZoom(_piece(first < 0 ? -1 : 1));

    // The strip sits inside the zoom, but each spread shows at its own
    // zoom ([own]), offset on the screen: undo the current zoom
    // ([undoZoom]), move, then apply the spread's own.
    Widget at(
      Object key,
      int first,
      double offset,
      Widget child, {
      required Matrix4 own,
      required Matrix4 undoZoom,
    }) {
      // Each spread is cut to its own screen, so a zoomed page never draws
      // over the one beside it.
      return Positioned.fill(
        key: ValueKey(key),
        child: Transform(
          transform: undoZoom.multiplied(
            Matrix4.translationValues(offset, 0, 0),
          ),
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
            ? _turning(_pieceSpread(before))
            : null;
        final following = peek && _hasSpread(next)
            ? spread(next)
            : peek && after != null
            ? _turning(_pieceSpread(after))
            : null;
        final prevFirst = _hasSpread(prev) ? prev : -1;
        final nextFirst = _hasSpread(next) ? next : _pageCount;
        final here = widget.document;
        final hereKey = (here, widget.page);
        Object prevKey = _hasSpread(prev) || before == null
            ? (here, prev)
            : (before.document, before.first);
        Object nextKey = _hasSpread(next) || after == null
            ? (here, next)
            : (after.document, after.first);
        // A neighbouring piece can open the same document at the same page
        // (the same score twice, or scores sharing one file): keep the keys
        // apart, at the cost of drawing that one again as it comes in.
        if (prevKey == hereKey) prevKey = (#previous, prevKey);
        if (nextKey == hereKey || nextKey == prevKey) {
          nextKey = (#next, nextKey);
        }
        // The neighbours' zooms don't change while the page pans or slides:
        // worked out once here, not every frame.
        final prevZoom = previous == null ? null : ownZoom(prevFirst);
        final nextZoom = following == null ? null : ownZoom(nextFirst);
        // The page showing follows its zoom as it settles ([_sharp]); the
        // ones beside it are drawn as sharp as the zoom they'll show at
        // (as [_Ahead] drew them ahead), so one landing at a fit-width zoom
        // isn't drawn again. Every spread is wrapped the same, so the one
        // swiped in keeps its pages as it becomes the current one.
        final shown = PageSharpness(notifier: _sharp, child: current);
        PageSharpness? preview(
          Widget? child,
          Matrix4? zoom,
          PageRenderDemand demand,
        ) => child == null
            ? null
            : PageSharpness(
                notifier: _fitSharpness,
                demand: demand,
                sharpness: PageSharpness.forZoom(
                  zoom?.getMaxScaleOnAxis() ?? 1,
                ),
                child: child,
              );
        final prevShown = preview(previous, prevZoom, PageRenderDemand.nearby);
        final nextShown = preview(following, nextZoom, PageRenderDemand.nearby);
        final incomingPrev = preview(
          previous,
          prevZoom,
          PageRenderDemand.incoming,
        );
        final incomingNext = preview(
          following,
          nextZoom,
          PageRenderDemand.incoming,
        );
        // The spreads above are built once; a swipe, slide or pan only
        // moves them, frame by frame, from here.
        return ListenableBuilder(
          listenable: Listenable.merge([_zoom, _slide]),
          builder: (context, _) {
            final zoom = _zoom.value;
            final undoZoom = Matrix4.inverted(zoom);
            final x = _slide.value * w;
            final direction = _pendingSlide?.dir ?? -x.sign.toInt();
            return Stack(
              children: [
                if (previous != null)
                  at(
                    prevKey,
                    prevFirst,
                    x - w,
                    (direction < 0 ? incomingPrev : prevShown)!,
                    own: prevZoom!,
                    undoZoom: undoZoom,
                  ),
                if (following != null)
                  at(
                    nextKey,
                    nextFirst,
                    x + w,
                    (direction > 0 ? incomingNext : nextShown)!,
                    own: nextZoom!,
                    undoZoom: undoZoom,
                  ),
                at(
                  hereKey,
                  widget.page,
                  x,
                  shown,
                  own: zoom,
                  undoZoom: undoZoom,
                ),
              ],
            );
          },
        );
      },
    );
  }
}
