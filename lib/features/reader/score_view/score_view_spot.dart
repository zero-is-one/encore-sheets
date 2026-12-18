part of 'score_view.dart';

/// Whether a page is on screen, and bringing a spot on one into view (undo
/// going to the page it changes).
extension ScoreViewSpot on ScoreViewState {
  /// Scrolling: whether any of [page] is on screen, or will be once a
  /// scroll under way gets there. Other views show [ScoreView.page].
  bool pageOnScreen(int page) {
    if (!widget.scrollMode || widget.reflow != null) {
      return page == widget.page;
    }
    if (!_scroll.hasClients || page < 0 || page >= _pages.count) return false;
    final p = _scroll.position;
    final top = _scrollTopPad + _pageTop(page) - (_scrollTarget ?? p.pixels);
    return top < p.viewportDimension - 1 && top + _pages.heights[page] > 1;
  }

  /// After a jump to [page]: moves down to [spot] (page fractions) once
  /// the page shows, if it's below the screen from the page's top.
  void showSpot(int page, Rect spot) =>
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _showSpot(page, spot);
      });

  void _showSpot(int page, Rect spot) {
    if (widget.reflow != null) return;
    final double shown;
    final double room;
    if (widget.scrollMode) {
      if (!_scroll.hasClients || page < 0 || page >= _pages.count) return;
      shown = _pages.heights[page];
      room = _scroll.position.viewportDimension - _scrollTopPad;
    } else {
      final tall = _tallExtent();
      if (tall == null || widget.page != page) return;
      shown = tall.shown;
      room = tall.viewport;
    }
    // Down the page as it shows, cropped or not.
    final crop = widget.pageCrop?.call(page).rect;
    double down(double y) =>
        crop == null ? y : (y - crop.top) / math.max(0.01, crop.height);
    if (down(spot.bottom) * shown <= room) return;
    _showPoint(page, down(spot.top), jump: true);
  }
}
