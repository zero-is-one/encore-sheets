part of 'score_view.dart';

/// Turns and automatic scrolling while the pages scroll (Scroll and
/// Reflow, which goes to its [ReflowStrip]); a tall page steps down itself first ([_Zoom._stepTallPage]). A turn goes to the next page's top
/// when it's at most a screen away, so no music is skipped and pages land
/// square; with half-page turns ([ScoreLayout.halfTurns]) it also stops at
/// each page's split line.
extension _Scroll on ScoreViewState {
  void _step(int dir) {
    if (_awaitingPiece) {
      _queuedSteps.add(dir);
      return;
    }
    if (!widget.scrollMode) {
      _interruptPointerSwipe();
      if (_stepTallPage(dir)) return;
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
    final target = scrollTurnTarget(
      offset: offset,
      viewport: p.viewportDimension,
      max: p.maxScrollExtent,
      stops: nearbyScrollStops(
        offset: offset,
        count: _pageCount,
        pageHeight: _pageHeight() - _pageGap,
        gap: _pageGap,
        splitOf: widget.layout.halfTurns ? widget.layout.split : null,
      ),
      dir: dir,
    );
    if (target == null) return widget.onPastEnd(dir);
    _scrollTo(target, duration: const Duration(milliseconds: 190));
  }

  void _showPoint(int page, double fy) {
    if (widget.scrollMode) {
      if (widget.reflow != null || !_scroll.hasClients) return;
      _scrollPage = page;
      _scrollTo(_pageTop(page) + landingOffset(fy, _pageHeight() - _pageGap));
      return;
    }
    final size = _viewSize;
    if (size == null || !widget.layout.tallPage || widget.page != page) return;
    final shown =
        _zoom.value.getMaxScaleOnAxis() *
        math.min(size.height, size.width / ScorePage.aspectRatio);
    final y = landingOffset(
      fy,
      shown,
    ).clamp(0.0, math.max(0.0, shown - size.height)).toDouble();
    _stopTallStep();
    _setTallY(-y);
  }

  void _restoreScrollPage() {
    if (!mounted ||
        _awaitingPiece ||
        !widget.scrollMode ||
        !_scroll.hasClients) {
      return;
    }
    _scroll.jumpTo(
      _pageTop(widget.page).clamp(0.0, _scroll.position.maxScrollExtent),
    );
  }

  void _scrollTo(
    double offset, {
    Duration duration = const Duration(milliseconds: 280),
  }) {
    final target = offset.clamp(0.0, _scroll.position.maxScrollExtent);
    final revision = ++_scrollRevision;
    _scrollTarget = target;
    if (GeneralSettings.shared.reduceMotion) {
      // A seek can call this during didUpdateWidget. Publish the jump
      // after layout so its scroll notification can update the reader.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || revision != _scrollRevision || !_scroll.hasClients) {
          return;
        }
        _clearScrollTarget();
        _scroll.jumpTo(target.clamp(0.0, _scroll.position.maxScrollExtent));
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
    final oldHeight = oldWidth / ScorePage.aspectRatio + _pageGap;
    final anchor = offset / oldHeight;
    _clearScrollTarget();
    final revision = _scrollRevision;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || revision != _scrollRevision || !_scroll.hasClients) {
        return;
      }
      _scroll.jumpTo(
        (anchor * _pageHeight()).clamp(0.0, _scroll.position.maxScrollExtent),
      );
    });
  }

  bool _scrollBy(double fraction) {
    if (widget.reflow != null) {
      return _strip.currentState?.scrollBy(fraction) ?? true;
    }
    if (!widget.scrollMode || !_scroll.hasClients) return false;
    final p = _scroll.position;
    if (p.pixels >= p.maxScrollExtent - 1) return false;
    _clearScrollTarget();
    _scroll.jumpTo(
      (p.pixels + p.viewportDimension * fraction).clamp(0.0, p.maxScrollExtent),
    );
    return true;
  }

  Widget _reflowStrip(List<ReflowZone> zones) => ReflowStrip(
    key: _strip,
    zones: zones,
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

  /// A page and the gap after it.
  double _pageHeight() =>
      (_scrollSize?.width ?? 0) / ScorePage.aspectRatio + _pageGap;
  double _pageTop(int page) => page * _pageHeight();
}
