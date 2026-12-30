part of 'score_view.dart';

/// Turns and automatic scrolling while the pages scroll (Scroll and
/// Reflow, which goes to its [ReflowStrip]); a tall page steps down itself first ([_Zoom._stepTallPage]). A turn goes to the next page's top
/// when it's at most a screen away, so no music is skipped and pages land
/// square; with half-page turns ([ScoreLayout.halfTurns]) it also stops at
/// each page's split line.
extension _Scroll on ScoreViewState {
  void _step(int dir) {
    if (_awaitingPiece || _awaitingPage) {
      _queuedSteps.add(dir);
      return;
    }
    if (!widget.scrollMode) {
      _interruptPointerSwipe();
      if (_stepIncoming(dir)) return;
      // A page sliding out has been left: the turn isn't about it.
      if (_pendingSlide == null && _stepTallPage(dir)) {
        // The turn stayed on this page: a sheet left off centre by the
        // swipe it interrupted goes back.
        if (_swipeDx != 0 && !_settle.isAnimating) _settleTo(0);
        return widget.onStepped?.call();
      }
      if (_slideTurn(dir)) return;
      return widget.onTurn(dir);
    }
    if (widget.reflow != null) {
      if (!(_strip.currentState?.step(dir) ?? true)) {
        return widget.onPastEnd(dir);
      }
      return widget.onStepped?.call();
    }
    if (!_scroll.hasClients) return;
    final p = _scroll.position;
    final offset = _scrollTarget ?? p.pixels;
    final run = _run;
    // In a setlist a turn runs on across a piece's end as across a page's
    // ([_Run]): the reader moves on as the music does.
    final target = _turnTarget(
      offset: offset,
      viewport: p.viewportDimension,
      min: run.start,
      max: p.maxScrollExtent,
      stops: run.nearbyStops(
        offset,
        splitOf: _splitOf,
        // A split lands just under the top bar, or at the very top of the
        // screen while the bars are hidden.
        splitShift: _barsHidden ? _scrollTopPad : 0,
      ),
      dir: dir,
      covered: _scrollTopPad,
      lines: () => _scrollLines(offset, p.viewportDimension),
    );
    if (target == null) return widget.onPastEnd(dir);
    _scrollAsked = null;
    _scrollTo(target, duration: const Duration(milliseconds: 190), turn: true);
    widget.onStepped?.call();
  }

  /// Where setlist piece [index]'s page [page] stops a half-page turn
  /// (a fraction of its height), or null.
  double? _splitOf(int index, int page) {
    if (_runBlank(index)) return null;
    final layout = switch (_runPiece(index)) {
      final n? => n.layout,
      null => widget.layout,
    };
    return layout.halfTurns ? layout.stopOf(page) : null;
  }

  void _showPoint(int page, double fy, {bool jump = false}) {
    if (widget.scrollMode) {
      if (widget.reflow != null || !_scroll.hasClients) return;
      if (page < 0 || page >= _pages.count) return;
      _scrollPage = _scrollAsked = page;
      _scrollTo(
        _pageTop(page) + landingOffset(fy, _pages.heights[page]),
        jump: jump,
      );
      return;
    }
    final size = _viewSize;
    if (size == null || !widget.layout.tallPage || widget.page != page) return;
    final shown =
        _zoom.value.getMaxScaleOnAxis() *
        math.min(size.height, size.width / _aspectAt(page));
    final y = landingOffset(
      fy,
      shown,
    ).clamp(0.0, math.max(0.0, shown - size.height)).toDouble();
    _stopTallStep();
    _setTallY(-y);
  }

  /// Back to the top of [page], the page being read: a jump there when the
  /// pages scroll, or the page is taller than the view (it changes nothing
  /// the widget would hear of).
  void _showTop(int page) {
    if (widget.reflow != null) return _strip.currentState?.showPage(page);
    if (widget.scrollMode || widget.layout.tallPage) {
      _showPoint(page, 0, jump: true);
    }
  }

  /// The list back on [ScoreView.page]'s top; just [arrived] in this
  /// setlist piece turning back ([ScoreView.fromEnd]), at its end.
  void _restoreScrollPage({bool arrived = false}) {
    if (!mounted ||
        _awaitingPiece ||
        !widget.scrollMode ||
        !_scroll.hasClients) {
      return;
    }
    _scrollAsked = widget.page;
    final p = _scroll.position;
    final end = arrived && widget.fromEnd && widget.page >= _pageCount - 1;
    _scroll.jumpTo(
      (end ? _ownMax(p) : _pageTop(widget.page)).clamp(
        p.minScrollExtent,
        p.maxScrollExtent,
      ),
    );
  }

  /// [turn]: the music moves on by it ([ScoreViewState.movesOn]), rather
  /// than going to a page it was told to.
  void _scrollTo(
    double offset, {
    Duration duration = const Duration(milliseconds: 280),
    bool jump = false,
    bool turn = false,
  }) {
    // Down to the head over the first page, in a setlist.
    final p = _scroll.position;
    final target = offset.clamp(p.minScrollExtent, p.maxScrollExtent);
    final revision = ++_scrollRevision;
    _scrollTarget = target;
    _movingOn = turn;
    if (jump || GeneralSettings.shared.reduceMotion || Motion.reduced) {
      // A seek can call this during didUpdateWidget. Publish the jump
      // after layout so its scroll notification can update the reader.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || revision != _scrollRevision) return;
        _clearScrollTarget();
        if (!_scroll.hasClients) return;
        final now = _scroll.position;
        _movingOn = turn;
        _scroll.jumpTo(target.clamp(now.minScrollExtent, now.maxScrollExtent));
        _movingOn = false;
      });
      WidgetsBinding.instance.ensureVisualUpdate();
      return;
    }
    unawaited(
      _scroll
          .animateTo(target, duration: duration, curve: Curves.easeOutCubic)
          .whenComplete(() {
            if (revision == _scrollRevision) _clearScrollTarget();
          }),
    );
  }

  void _clearScrollTarget() {
    _scrollRevision++;
    _scrollTarget = null;
    _movingOn = false;
  }

  void _scrollLaidOut(Size size) {
    final oldSize = _scrollSize;
    if (oldSize == size) return;
    _scrollSize = size;
    _scheduleDrawAhead();
    final oldWidth = oldSize?.width;
    if (oldWidth == null || oldWidth == size.width || !_scroll.hasClients) {
      return;
    }

    // The place in the music at the old width, in whichever piece.
    final old = _runCache;
    if (old == null || old.width != oldWidth) return;
    _keepPlace(old.run.placeAt(_scrollTarget ?? _scroll.offset));
  }

  /// The same score with other page heights (measured after it opened, a
  /// crop undone or synced in): the music showing stays where it is. Asked
  /// to go to another page meanwhile, the list goes there instead.
  void _followHeights(ScoreView old) {
    final was = _runCache;
    if (was == null ||
        !_scroll.hasClients ||
        !widget.scrollMode ||
        !old.scrollMode ||
        widget.reflow != null ||
        old.reflow != null) {
      return;
    }
    final (before, now) = (old.scrollRun, widget.scrollRun);
    if (before?.index != now?.index || before?.count != now?.count) {
      // Pieces came into the setlist around this score, so the anchor's
      // index may be another piece's: the list counts from this score, read
      // before it is laid out again so nothing on the screen moves.
      final p = _scroll.position;
      final base = was.run.topOf(before?.index ?? 0) ?? 0;
      _runRestarted();
      p.correctPixels(p.pixels - base);
      return;
    }
    if (widget.page != _scrollPage ||
        listEquals(was.own.heights, _pages.heights)) {
      return;
    }
    final y = _scrollTarget ?? _scroll.offset;
    var place = was.run.placeAt(y);
    // Sent to one of the last pages, the list's end held it short of it.
    final asked = _scrollAsked;
    if (asked != null &&
        place.index == _here &&
        asked > place.page &&
        y >= _scroll.position.maxScrollExtent - 1) {
      place = (index: _here, page: asked, t: 0);
    }
    _keepPlace(place);
  }

  /// Back to [place] in the music once the list is laid out again.
  void _keepPlace(RunPlace place) {
    _clearScrollTarget();
    final revision = _scrollRevision;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || revision != _scrollRevision || !_scroll.hasClients) {
        return;
      }
      final y = _run.yOf(place);
      if (y == null) return;
      final p = _scroll.position;
      _scroll.jumpTo(y.clamp(p.minScrollExtent, p.maxScrollExtent));
    });
  }

  /// Something else is moving the pages: a drag, a fling, or a turn.
  /// Asked of the list itself, so it ends when the movement does.
  bool get _scrollHeld =>
      _scroll.hasClients &&
      (_scrollTarget != null || _scroll.position.isScrollingNotifier.value);

  /// Automatic scrolling ([ScoreViewState.scrollBy]). It waits while the
  /// pages move otherwise ([_scrollHeld]). With [onward] it
  /// runs on into the setlist's next piece, as through a page ([_Run]);
  /// otherwise it stops at the end of this score's music.
  bool _scrollBy(double fraction, {bool onward = false}) {
    if (widget.reflow != null) {
      return _strip.currentState?.scrollBy(fraction) ?? true;
    }
    if (!widget.scrollMode || !_scroll.hasClients) return false;
    if (_scrollHeld) return true;
    final p = _scroll.position;
    final max = onward || fraction < 0 ? p.maxScrollExtent : _ownMax(p);
    if (fraction > 0 && p.pixels >= max - 1) return false;
    if (fraction < 0 && p.pixels <= p.minScrollExtent + 1) return false;
    _scrollAsked = null;
    _movingOn = true;
    _scroll.jumpTo(
      (p.pixels + p.viewportDimension * fraction).clamp(p.minScrollExtent, max),
    );
    _movingOn = false;
    return true;
  }

  Widget _reflowStrip(List<ReflowZone> zones) => ReflowStrip(
    key: _strip,
    // Turned back into this setlist piece: at the end of its music.
    fromEnd: widget.fromEnd && widget.page >= _pageCount - 1,
    zones: zones,
    finding: widget.reflowFinding,
    document: widget.document,
    paper: widget.paper.color,
    zoom: widget.reflowZoom,
    page: widget.page,
    jumped: widget.jumped,
    enabled: widget.enabled,
    onPageChanged: widget.onPageChanged,
    onZoom: (z) => widget.onReflowZoom?.call(z),
  );

  /// Space between pages in the scrolling list.
  static const _pageGap = 12.0;

  /// Where each page sits in the list, each at its own shape.
  ScrollPages get _pages {
    final width = _scrollSize?.width ?? 0;
    final c = _scrollPagesCache;
    final revision = widget.geometryRevision ?? widget.pageCrop;
    if (c != null &&
        identical(c.document, widget.document) &&
        c.revision == revision &&
        c.pages.width == width &&
        c.pages.count == _pageCount) {
      return c.pages;
    }
    final pages = _pagesAt(width);
    _scrollPagesCache = (
      document: widget.document,
      revision: revision,
      pages: pages,
    );
    return pages;
  }

  ScrollPages _pagesAt(double width) => ScrollPages(
    width: width,
    aspects: [
      for (var i = 0; i < _pageCount; i++)
        shownAspect(
          pageAspect(widget.document, i),
          widget.pageCrop?.call(i).rect,
        ),
    ],
    gap: _pageGap,
  );

  /// Page [page]'s top in the list: in a setlist, the pieces before this
  /// one may come first ([_Run]).
  double _pageTop(int page) => _base + _pages.topOf(page);

  /// Space above the first page in the list, clear of the top bar.
  double get _scrollTopPad =>
      ReaderTopBar.heightIn(context) + MediaQuery.paddingOf(context).top;

  /// The top bar is out of the way.
  bool get _barsHidden =>
      widget.performing || (widget.controlsHidden?.call() ?? false);
}
