part of 'score_view.dart';

/// Scrolling pages (Continuous) through a setlist, as through a score's
/// own pages. The next piece's first page hangs under this score's last
/// ([_scrollTail]), and the previous piece's last page over this score's
/// first ([_scrollHead]), so the music scrolls on into either. Once the
/// tail is up at the top, or the head has come down into view, the reader
/// moves on into that piece with the pages left where they are
/// ([_scrollSettled]). Pulling past an end with nothing hung there moves
/// on to the neighbouring piece ([_scrollPulled]).
extension _ScrollPieces on ScoreViewState {
  /// How far a drag pulls past the end before it moves on.
  static const _pullToMove = 96.0;

  /// The neighbouring piece [n], when it scrolls too.
  ScoreNeighbour? _scrolling(ScoreNeighbour? n) {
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

  /// The next piece, hung under the last page.
  ScoreNeighbour? get _scrollTail => _scrolling(widget.nextPiece);

  /// The previous piece, its last page hung over the first.
  ScoreNeighbour? get _scrollHead => _scrolling(widget.previousPiece);

  /// Page [i] of [n] as tall as the list is wide (0 before it's laid out).
  double _pieceHeight(ScoreNeighbour n, int i) {
    final width = _scrollSize?.width ?? 0;
    if (width <= 0) return 0;
    final aspect = n.aspectOf(i);
    return aspect > 0 ? width / aspect : 0;
  }

  /// The tail's page height in the list (0 without one).
  double get _tailHeight {
    final n = _scrollTail;
    return n == null ? 0 : _pieceHeight(n, 0);
  }

  /// The head's page height in the list (0 without one).
  double get _headHeight {
    final n = _scrollHead;
    return n == null ? 0 : _pieceHeight(n, n.pageCount - 1);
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
    min: math.max(0, p.minScrollExtent),
    gap: _Scroll._pageGap,
    bottomPad: _scrollBottomPad,
    tailHeight: _scrollTail == null ? null : _tailHeight,
  );

  /// How far the list scrolls on: into the tail, with its top up at the
  /// top of the screen, where the move into its piece happens; else to the
  /// end of this score's own pages.
  double _onwardMax(ScrollPosition p) => _scrollTail == null
      ? _ownMax(p)
      : math.min(_pages.end, p.maxScrollExtent);

  /// How far the list scrolls back: up to the head's top, else this
  /// score's first page's.
  double get _ownMin => _scrollHead == null ? 0 : -_headExtent;

  /// The tail's page, under a gap, in the list after this score's pages.
  Widget _tailPage(ScoreNeighbour n) => Padding(
    padding: const EdgeInsets.only(top: _Scroll._pageGap),
    child: _piecePage(n, 0),
  );

  /// The tail's page height and the gap above it, for the list.
  double get _tailExtent => _Scroll._pageGap + _tailHeight;

  /// The head's page height and the gap under it, over the list.
  double get _headExtent => _Scroll._pageGap + _headHeight;

  /// The head's page with the gap under it, drawn from the bottom of the
  /// space over the first page ([_Layouts._scrollList]), so it sits where
  /// the page before the first would.
  Widget _headPage(ScoreNeighbour n) => OverflowBox(
    alignment: Alignment.bottomCenter,
    minHeight: _headExtent,
    maxHeight: _headExtent,
    child: Padding(
      padding: const EdgeInsets.only(bottom: _Scroll._pageGap),
      child: _piecePage(n, n.pageCount - 1),
    ),
  );

  /// The neighbouring pieces' pages near [offset] in the list's scroll
  /// offsets, with each one's top and height there: the head and the
  /// tail, for Line by line turns and the page edges.
  List<({ScoreNeighbour piece, int page, double top, double height})>
  _hungPages() => [
    if (_scrollHead case final h?)
      (piece: h, page: h.pageCount - 1, top: -_headExtent, height: _headHeight),
    if (_scrollTail case final t?)
      (piece: t, page: 0, top: _pages.end, height: _tailHeight),
  ];

  /// Scrolling stopped: with the tail's top at (or above) the top of the
  /// screen, the reader moves on into its piece; with the head come down
  /// into view and none of this score showing past its first page, into
  /// the previous one. The pages stay where they are ([_scrollCarry]).
  void _scrollSettled(ScrollMetrics m) {
    if (_awaitingPiece) return;
    if (_scrollTail != null) {
      final top = _pages.end;
      if (m.pixels >= top - 0.5) {
        return _moveOnScrolled(1, carry: m.pixels - top);
      }
    }
    if (_scrollHead == null || m.pixels >= -0.5) return;
    final pages = _pages;
    final firstBottom =
        _scrollTopPad + (pages.count == 0 ? 0 : pages.heights[0]);
    // The next page still showing would vanish with the move: it waits
    // until that page is off the screen, or the head is all the way down.
    if (m.pixels + m.viewportDimension > firstBottom + 0.5 &&
        m.pixels > m.minScrollExtent + 0.5) {
      return;
    }
    // In the previous piece this score's first page is its tail, its top
    // where it was: as far from the end of that piece's pages.
    _moveOnScrolled(-1, carry: m.pixels, fromEnd: true);
  }

  /// A drag past the top (-1) or the end (1) of the list, by [by] more
  /// pixels: pulled far enough, it moves on to that neighbouring piece.
  void _scrollPulled(int dir, double by) {
    if (_pullMoved || _awaitingPiece) return;
    final neighbour = dir > 0 ? widget.nextPiece : widget.previousPiece;
    if (neighbour == null || widget.onSwipedPast == null) return;
    // Past an end with a page hung there, scrolling into it moves on.
    if ((dir > 0 ? _scrollTail : _scrollHead) != null) return;
    _pulled += by.abs();
    if (_pulled < _pullToMove) return;
    _pullMoved = true;
    widget.onPastEnd(dir);
  }

  /// Moves on to the piece [dir] steps away, its list standing at [carry]
  /// (from the end of its own pages with [fromEnd]).
  void _moveOnScrolled(int dir, {required double carry, bool fromEnd = false}) {
    _scrollCarry = (by: carry, fromEnd: fromEnd);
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
