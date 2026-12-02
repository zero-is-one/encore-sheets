part of 'score_view.dart';

/// Turns and automatic scrolling while the pages scroll (Scroll and
/// Reflow, which goes to its [ReflowStrip]); a tall page steps down itself first ([_Zoom._stepTallPage]). A turn goes to the next page's top
/// when it's at most a screen away, so no music is skipped and pages land
/// square; with half-page turns ([ScoreLayout.halfTurns]) it also stops at
/// each page's split line.
extension _Scroll on ScoreViewState {
  void _step(int dir) {
    if (!widget.scrollMode) {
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
    final target = scrollTurnTarget(
      offset: p.pixels,
      viewport: p.viewportDimension,
      max: p.maxScrollExtent,
      stops: scrollStops(
        count: _pageCount,
        pageHeight: _pageHeight() - _pageGap,
        gap: _pageGap,
        splitOf: widget.layout.halfTurns ? widget.layout.split : null,
      ),
      dir: dir,
    );
    if (target == null) return widget.onPastEnd(dir);
    unawaited(
      _scroll.animateTo(
        target,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      ),
    );
  }

  bool _scrollBy(double fraction) {
    if (widget.reflow != null) {
      return _strip.currentState?.scrollBy(fraction) ?? true;
    }
    if (!widget.scrollMode || !_scroll.hasClients) return false;
    final p = _scroll.position;
    if (p.pixels >= p.maxScrollExtent - 1) return false;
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
      MediaQuery.sizeOf(context).width / ScorePage.aspectRatio + _pageGap;
  double _pageTop(int page) => page * _pageHeight();
}
