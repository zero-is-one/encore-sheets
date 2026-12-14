part of 'score_view.dart';

/// Turns and automatic scrolling while the pages scroll (Scroll and
/// Reflow, which goes to its [ReflowStrip]); a tall page steps down itself first ([_Zoom._stepTallPage]). A turn goes to the next page's top
/// when it's at most a screen away, so no music is skipped and pages land
/// square; with half-page turns ([ScoreLayout.halfTurns]) it also stops at
/// each page's split line.
extension _Scroll on ScoreViewState {
  void _step(int dir) {
    if (_awaitingPiece) {
      // Kept to a couple, so the pages stop soon after the tapping does.
      if (_queuedSteps.length < _Swipe._maxQueuedPieceTurns) {
        _queuedSteps.add(dir);
      }
      return;
    }
    if (!widget.scrollMode) {
      _interruptPointerSwipe();
      if (_stepTallPage(dir)) {
        // The turn stayed on this page: a sheet left off centre by the
        // swipe it interrupted goes back.
        if (_swipeDx != 0 && !_settle.isAnimating) _settleTo(0);
        return;
      }
      if (_slideTurn(dir)) return;
      return widget.onTurn(dir);
    }
    if (widget.reflow != null) {
      if (widget.reflowScroll) return widget.onReflowSpeed?.call(dir);
      if (!(_strip.currentState?.step(dir) ?? true)) widget.onPastEnd(dir);
      return;
    }
    if (!_scroll.hasClients) return;
    final p = _scroll.position;
    final offset = _scrollTarget ?? p.pixels;
    // In a setlist the neighbouring pieces' pages hung over the first page
    // and under the last are turned into as pages are: once there, the
    // reader moves on into their piece ([_ScrollPieces]).
    final target = _turnTarget(
      offset: offset,
      viewport: p.viewportDimension,
      min: _ownMin,
      max: _onwardMax(p),
      stops: [
        ..._pages.nearbyStops(
          offset,
          splitOf: widget.layout.halfTurns ? widget.layout.stopOf : null,
          // A split lands just under the top bar, or at the very top of
          // the screen while the bars are hidden.
          splitShift: _barsHidden ? _scrollTopPad : 0,
        ),
        for (final h in _hungPages()) h.top,
      ],
      dir: dir,
      lines: () => _scrollLines(offset, p.viewportDimension),
    );
    if (target == null) return widget.onPastEnd(dir);
    _scrollTo(target, duration: const Duration(milliseconds: 190));
  }

  void _showPoint(int page, double fy) {
    if (widget.scrollMode) {
      if (widget.reflow != null || !_scroll.hasClients) return;
      if (page < 0 || page >= _pages.count) return;
      _scrollPage = page;
      _scrollTo(_pageTop(page) + landingOffset(fy, _pages.heights[page]));
      return;
    }
    final size = _viewSize;
    if (size == null || !widget.layout.tallPage || widget.page != page) return;
    final shown =
        _zoom.value.getMaxScaleOnAxis() *
        math.min(size.height, size.width / _scorePage(page).aspect);
    final y = landingOffset(
      fy,
      shown,
    ).clamp(0.0, math.max(0.0, shown - size.height)).toDouble();
    _stopTallStep();
    _setTallY(-y);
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
    final p = _scroll.position;
    final end = arrived && widget.fromEnd && widget.page >= _pageCount - 1;
    _scroll.jumpTo(
      (end ? _ownMax(p) : _pageTop(widget.page)).clamp(0.0, p.maxScrollExtent),
    );
  }

  void _scrollTo(
    double offset, {
    Duration duration = const Duration(milliseconds: 280),
  }) {
    // Down to the head over the first page, in a setlist.
    final p = _scroll.position;
    final target = offset.clamp(p.minScrollExtent, p.maxScrollExtent);
    final revision = ++_scrollRevision;
    _scrollTarget = target;
    if (GeneralSettings.shared.reduceMotion || Motion.reduced) {
      // A seek can call this during didUpdateWidget. Publish the jump
      // after layout so its scroll notification can update the reader.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || revision != _scrollRevision || !_scroll.hasClients) {
          return;
        }
        _clearScrollTarget();
        final now = _scroll.position;
        _scroll.jumpTo(target.clamp(now.minScrollExtent, now.maxScrollExtent));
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

    final offset = _scrollTarget ?? _scroll.offset;
    final anchor = _pagesAt(oldWidth).anchorAt(offset);
    _clearScrollTarget();
    final revision = _scrollRevision;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || revision != _scrollRevision || !_scroll.hasClients) {
        return;
      }
      _scroll.jumpTo(
        _pages.yOf(anchor).clamp(0.0, _scroll.position.maxScrollExtent),
      );
    });
  }

  /// Automatic scrolling ([ScoreViewState.scrollBy]). With [onward] it
  /// runs on into the next piece's page hung under the last, and the move
  /// into that piece happens as it reaches the top ([_ScrollPieces]).
  bool _scrollBy(double fraction, {bool onward = false}) {
    if (widget.reflow != null) {
      return _strip.currentState?.scrollBy(fraction) ?? true;
    }
    if (!widget.scrollMode || !_scroll.hasClients) return false;
    // Moving on into the next piece: the pages hold still till it's here.
    if (_awaitingPiece) return true;
    final p = _scroll.position;
    final max = onward ? _onwardMax(p) : _ownMax(p);
    if (p.pixels >= max - 1) return false;
    _clearScrollTarget();
    _scroll.jumpTo(
      (p.pixels + p.viewportDimension * fraction).clamp(p.minScrollExtent, max),
    );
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

  double _pageTop(int page) => _pages.topOf(page);

  /// Page [i]'s height in the list with the gap under it (none under the
  /// last); null past the end.
  double? _scrollExtent(int i) {
    final pages = _pages;
    if (i < 0 || i >= pages.count) return null;
    final gap = i < pages.count - 1 ? pages.gap : 0.0;
    return math.max(0.0, pages.heights[i]) + gap;
  }

  /// Space above the first page in the list, clear of the top bar.
  double get _scrollTopPad => 56 + MediaQuery.paddingOf(context).top;

  /// The top bar is out of the way.
  bool get _barsHidden =>
      widget.performing || (widget.controlsHidden?.call() ?? false);
}
