part of 'score_view.dart';

/// Scrolling pages (Continuous) through a setlist, as through a score's
/// own pages. The next piece's first page hangs under this score's last
/// ([_scrollTail]), so the music scrolls on into it; once it's up at the
/// top, the reader moves on into that piece with the pages left where
/// they are ([_scrollSettled]). Pulling on past the top, or past the end
/// with nothing hung there, moves on to the neighbouring piece
/// ([_scrollPulled]); back into the previous one lands at its end.
extension _ScrollPieces on ScoreViewState {
  /// How far a drag pulls past the end before it moves on.
  static const _pullToMove = 96.0;

  /// The next piece, hung under the last page: when it scrolls too.
  ScoreNeighbour? get _scrollTail {
    final n = widget.nextPiece;
    if (!widget.scrollMode ||
        widget.reflow != null ||
        widget.onSwipedPast == null ||
        n == null ||
        !n.continuous ||
        n.pageCount == 0) {
      return null;
    }
    return n;
  }

  /// The tail's page height in the list (0 without one).
  double get _tailHeight {
    final n = _scrollTail;
    final width = _scrollSize?.width ?? 0;
    if (n == null || width <= 0) return 0;
    final aspect = n.aspectOf(0);
    return aspect > 0 ? width / aspect : 0;
  }

  /// Space under the last item: room for the tail to reach the top of the
  /// screen, where the move into its piece happens.
  double get _scrollBottomPad => listBottomPad(
    viewport: _scrollSize?.height ?? 0,
    topPad: _scrollTopPad,
    tailHeight: _scrollTail == null ? null : _tailHeight,
  );

  /// The furthest this score's own pages scroll, the tail aside: where its
  /// turns and automatic scrolling end.
  double _ownMax(ScrollPosition p) => ownScrollMax(
    max: p.maxScrollExtent,
    min: p.minScrollExtent,
    gap: _Scroll._pageGap,
    bottomPad: _scrollBottomPad,
    tailHeight: _scrollTail == null ? null : _tailHeight,
  );

  /// The tail's page, under a gap, in the list after this score's pages.
  Widget _tailPage(ScoreNeighbour n) => Padding(
    padding: const EdgeInsets.only(top: _Scroll._pageGap),
    child: _piecePage(n, 0),
  );

  /// The tail's page height and the gap above it, for the list.
  double get _tailExtent => _Scroll._pageGap + _tailHeight;

  /// A turn down past this score's last page with the tail hung under it:
  /// the tail scrolls up to the top, as the next page would, and the move
  /// into its piece follows once it's there. False without a tail.
  bool _scrollIntoTail() {
    if (_scrollTail == null || !_scroll.hasClients) return false;
    _scrollTo(_pages.end, duration: const Duration(milliseconds: 280));
    return true;
  }

  /// Scrolling stopped: with the tail's top at (or above) the top of the
  /// screen, the reader moves on into its piece, the pages where they are
  /// ([_scrollCarry]).
  void _scrollSettled(ScrollMetrics m) {
    if (_scrollTail == null || _awaitingPiece) return;
    final top = _pages.end;
    if (m.pixels < top - 0.5) return;
    _moveOnScrolled(1, carry: m.pixels - top);
  }

  /// A drag past the top (-1) or the end (1) of the list, by [by] more
  /// pixels: pulled far enough, it moves on to that neighbouring piece.
  void _scrollPulled(int dir, double by) {
    if (_pullMoved || _awaitingPiece) return;
    final neighbour = dir > 0 ? widget.nextPiece : widget.previousPiece;
    if (neighbour == null || widget.onSwipedPast == null) return;
    // Past the end with the tail hung there, scrolling into it moves on.
    if (dir > 0 && _scrollTail != null) return;
    _pulled += by.abs();
    if (_pulled < _pullToMove) return;
    _pullMoved = true;
    widget.onPastEnd(dir);
  }

  void _moveOnScrolled(int dir, {required double carry}) {
    _scrollCarry = carry;
    widget.onSwipedPast?.call(dir);
    // Nothing moved on (audio holding this score): nothing to carry.
    if (!_awaitingPiece) _scrollCarry = null;
  }

  /// A scroll notification from the list: a drag beginning, pulling past
  /// an end, or the scrolling stopping.
  void _scrollNotified(ScrollNotification n) {
    if (n is ScrollStartNotification && n.dragDetails != null) {
      _pulled = 0;
      _pullMoved = false;
    } else if (n is OverscrollNotification && n.dragDetails != null) {
      // Clamping physics: the list stays put and reports the overscroll.
      _scrollPulled(n.overscroll < 0 ? -1 : 1, n.overscroll);
    } else if (n is ScrollUpdateNotification && n.dragDetails != null) {
      // Bouncing physics: the list itself goes past the end.
      final m = n.metrics;
      final delta = n.scrollDelta ?? 0;
      if (m.pixels < m.minScrollExtent && delta < 0) _scrollPulled(-1, delta);
      if (m.pixels > m.maxScrollExtent && delta > 0) _scrollPulled(1, delta);
    } else if (n is ScrollEndNotification) {
      _scrollSettled(n.metrics);
    }
  }
}
