part of 'score_view.dart';

/// Turns and automatic scrolling while the pages scroll (Scroll and
/// Reflow); a tall page steps down itself first ([_Zoom._stepTallPage]). A turn goes to the next page's top
/// when it's at most a screen away, so no music is skipped and pages land
/// square; with half-page turns ([ScoreLayout.halfTurns]) it also stops at
/// each page's split line.
extension _Scroll on ScoreViewState {
  void _step(int dir) {
    if (!widget.scrollMode) {
      if (_stepTallPage(dir)) return;
      return widget.onTurn(dir);
    }
    if (!_scroll.hasClients) return;
    final p = _scroll.position;
    final target = scrollTurnTarget(
      offset: p.pixels,
      viewport: p.viewportDimension,
      max: p.maxScrollExtent,
      // Reflow strips aren't whole pages: they step a screen at a time.
      stops: widget.reflow != null
          ? const []
          : scrollStops(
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
    if (!widget.scrollMode || !_scroll.hasClients) return false;
    final p = _scroll.position;
    if (p.pixels >= p.maxScrollExtent - 1) return false;
    _scroll.jumpTo(
      (p.pixels + p.viewportDimension * fraction).clamp(0.0, p.maxScrollExtent),
    );
    return true;
  }

  /// Space between pages in the scrolling list.
  static const _pageGap = 12.0;

  /// A page and the gap after it.
  double _pageHeight() =>
      MediaQuery.sizeOf(context).width / ScorePage.aspectRatio + _pageGap;
  double _pageTop(int page) => page * _pageHeight();
}
