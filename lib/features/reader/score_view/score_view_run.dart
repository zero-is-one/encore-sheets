part of 'score_view.dart';

/// The setlist around this score in Scroll view, as the reader gives it
/// ([ScoreView.scrollRun]): pieces are asked for only as the list reaches
/// them, so a setlist of hundreds of scores costs what a few do.
class ScoreRun {
  const ScoreRun({
    required this.index,
    required this.count,
    required this.pieceAt,
    required this.passedOver,
    required this.onScrolledInto,
    this.shapesAt,
    this.onPending,
    this.preview,
  });

  /// This score's place in the setlist, and the setlist's length.
  final int index;
  final int count;

  /// Setlist piece [i], or null while it isn't open (the list stops there
  /// until it is).
  final ScoreNeighbour? Function(int i) pieceAt;

  /// Piece [i] won't open: the list passes over it, as turns do.
  final bool Function(int i) passedOver;
  final ValueChanged<int>? onPending;
  final Widget? Function(int, int)? preview;

  /// The shapes (width over height, as they show) of piece [i]'s pages
  /// while it isn't open, if known: the list shows them blank, at their
  /// size, until it opens, so the music around them doesn't move.
  final List<double>? Function(int i)? shapesAt;

  /// The music scrolled on into setlist piece [piece], at [page]: the
  /// reader moves on into it, and the list stays where it is.
  final void Function(int piece, int page) onScrolledInto;
}

/// Scroll view through a setlist: every piece's pages under the last
/// piece's, in one list, so the setlist scrolls as one long score with no
/// stop between pieces ([ScrollRun]). The piece under the reading line is
/// this score: scrolled into another, the reader moves on into it
/// ([ScoreRun.onScrolledInto]) and the list doesn't move.
///
/// The list's offsets count from one piece's first page ([_runAnchor]).
/// It stays put while the music moves, so moving on never shifts the list
/// under a fling; once scrolling stops, it moves to the piece showing
/// ([_reanchorSoon]). Only the pieces from the anchor to this one, and
/// [_reach] either side, are in the list.
extension _Run on ScoreViewState {
  /// Pieces past this one (and the anchor) the list holds.
  static const _reach = 3;

  // Weak document keys let eviction release geometry too. Only a measured
  // document with a known crop revision can reuse a previous layout.
  static final _geometry = Expando<({Object revision, ScrollPages pages})>();

  ScrollPages _neighbourPages(ScoreNeighbour n, double width) {
    final revision = n.geometryRevision;
    final cached = _geometry[n.document];
    if (revision != null &&
        cached != null &&
        cached.revision == revision &&
        cached.pages.width == width &&
        cached.pages.count == n.pageCount) {
      return cached.pages;
    }
    final pages = ScrollPages(
      width: width,
      aspects: [for (var p = 0; p < n.pageCount; p++) n.aspectOf(p)],
      gap: _Scroll._pageGap,
    );
    if (revision != null) {
      _geometry[n.document] = (revision: revision, pages: pages);
    }
    return pages;
  }

  /// Space under the list's last page.
  static const _endPad = 80.0;

  /// How far a drag pulls past the end before it moves on.
  static const _pullToMove = 96.0;

  /// The setlist around this score, in Scroll view.
  ScoreRun? get _source =>
      widget.scrollMode && widget.reflow == null ? widget.scrollRun : null;

  /// This score's index in the run (0 outside a setlist).
  int get _here => _source?.index ?? 0;

  /// The pieces in the list and where they sit. Worked out once for each
  /// build of this view, width and anchor.
  ScrollRun get _run {
    final width = _scrollSize?.width ?? 0;
    final here = _here;
    final anchor = _runAnchor ??= here;
    final own = _pages;
    final c = _runCache;
    if (c != null &&
        identical(c.widget, widget) &&
        identical(c.own, own) &&
        c.width == width &&
        c.anchor == anchor) {
      return c.run;
    }
    final pieces = <RunPiece>[(index: here, pages: own)];
    final shown = <int, ScoreNeighbour>{};
    final blank = <int>{};
    if (_source case final src?) {
      final lo = math.max(0, math.min(here, anchor) - _reach);
      final hi = math.min(src.count - 1, math.max(here, anchor) + _reach);
      RunPiece? piece(int i) {
        final n = src.pieceAt(i);
        final List<double> aspects;
        if (n != null) {
          if (!n.continuous || n.pageCount == 0) return null;
          shown[i] = n;
          return (index: i, pages: _neighbourPages(n, width));
        } else {
          // Not open yet: blank pages at its size, if it's known.
          final shapes = src.shapesAt?.call(i);
          if (shapes == null || shapes.isEmpty) return null;
          blank.add(i);
          aspects = shapes;
        }
        return (
          index: i,
          pages: ScrollPages(
            width: width,
            aspects: aspects,
            gap: _Scroll._pageGap,
          ),
        );
      }

      for (var i = here - 1; i >= lo; i--) {
        if (src.passedOver(i)) continue;
        final p = piece(i);
        if (p == null) break;
        pieces.insert(0, p);
      }
      for (var i = here + 1; i <= hi; i++) {
        if (src.passedOver(i)) continue;
        final p = piece(i);
        if (p == null) break;
        pieces.add(p);
      }
    }
    // The anchor can't be reached (the display changed under it): the
    // list counts from this score again.
    final a = pieces.any((p) => p.index == anchor) ? anchor : here;
    _runAnchor = a;
    final run = ScrollRun(pieces, anchor: a);
    _runCache = (
      widget: widget,
      own: own,
      width: width,
      anchor: a,
      run: run,
      shown: shown,
      blank: blank,
    );
    return run;
  }

  /// Setlist piece [index] as the list shows it; null for this score.
  ScoreNeighbour? _runPiece(int index) =>
      index == _here ? null : _runCache?.shown[index];

  /// Setlist piece [index] isn't open yet: its pages show blank.
  bool _runBlank(int index) => _runCache?.blank.contains(index) ?? false;

  /// This score's first page's top in the list.
  double get _base => _run.topOf(_here) ?? 0;

  /// The furthest the list scrolls showing this score's own music: its
  /// last page's bottom at the bottom of the screen, less [_endPad].
  double _ownMax(ScrollPosition p) {
    final end =
        _base + _scrollTopPad + _pages.end + _endPad - p.viewportDimension;
    return math.min(p.maxScrollExtent, math.max(_base, end));
  }

  /// The list's pieces: those before the anchor grow up from it, the rest
  /// down. Offset 0 sits just under the top bar ([_Layouts._scrollList]).
  List<Widget> _runSlivers() {
    final run = _run;
    return [
      // Clear of the top bar over the first piece.
      SliverToBoxAdapter(child: SizedBox(height: _scrollTopPad)),
      for (var s = 0; s < run.pieces.length; s++)
        _pieceSliver(
          run.pieces[s],
          _scrollTopPad + run.tops[s],
          reversed: s < run.anchorSlot,
        ),
      // End above the seek bar.
      const SliverToBoxAdapter(child: SizedBox(height: _endPad)),
    ];
  }

  /// The key of piece [index]'s pages in the list.
  static ValueKey<(String, int)> _pieceKey(int index) =>
      ValueKey(('runPiece', index));

  /// One piece's pages, each a gap over the next. Over the anchor the list
  /// grows upward, its last page first ([reversed]); each page is keyed,
  /// so when the anchor moves past it its pages are kept, not drawn again.
  Widget _pieceSliver(RunPiece piece, double top, {required bool reversed}) {
    final pages = piece.pages;
    final count = pages.count;
    int pageOf(int i) => reversed ? count - 1 - i : i;
    return SliverVariedExtentList.builder(
      key: _pieceKey(piece.index),
      itemCount: count,
      // Each page's height is known: a jump far down a long setlist lays
      // out only the pages it lands on.
      itemExtentBuilder: (i, _) => i < count
          ? math.max(0.0, pages.heights[pageOf(i)]) + pages.gap
          : null,
      findChildIndexCallback: (key) => switch (key) {
        ValueKey<int>(:final value) when value < count => pageOf(value),
        _ => null,
      },
      itemBuilder: (_, i) {
        final page = pageOf(i);
        return KeyedSubtree(
          key: ValueKey(page),
          child: Padding(
            padding: EdgeInsets.only(bottom: pages.gap),
            child: _runBlank(piece.index)
                ? _blankPage(piece.index, pages, page)
                : ScrollPageDemand(
                    forward: () => _scroll.forward,
                    top: top + pages.topOf(page),
                    height: pages.heights[page],
                    sharpness: _fitSharpness,
                    child: switch (_runPiece(piece.index)) {
                      final n? => _piecePage(n, page),
                      null => _scorePage(page),
                    },
                  ),
          ),
        );
      },
    );
  }

  /// Page [page] of a piece not open yet: grey, at the page's size.
  Widget _blankPage(int index, ScrollPages pages, int page) => SizedBox(
    height: math.max(0.0, pages.heights[page]),
    child: ColoredBox(
      color: Color.alphaBlend(EncoreColors.pageWaiting, widget.paper.blank),
      child: _source?.preview?.call(index, page),
    ),
  );

  /// The music under the reading line, a third of the way down the
  /// screen, at [offset]: this score's page, or another piece to move on
  /// into. At the end of the list, where the last pages may never reach
  /// that line, it is the page the list was sent to, or the last one.
  void _scrollReading(double offset, double viewport, double max) {
    final run = _run;
    var at = run.locate(offset + viewport / 3);
    if (offset >= max - 1 && at.slot == run.pieces.length - 1) {
      final last = run.pieces[at.slot].pages.count - 1;
      final asked = run.pieces[at.slot].index == _here ? _scrollAsked : null;
      final there = asked != null && asked >= at.page && asked <= last;
      at = (slot: at.slot, page: there ? asked : last);
    }
    final index = run.pieces[at.slot].index;
    // Not open yet: this score stays until it is.
    if (_runBlank(index)) {
      _runPending = index;
      _source?.onPending?.call(index);
      return;
    }
    _runPending = null;
    if (index != _here) return _scrolledInto(index, at.page);
    _scrollingInto = null;
    if (at.page != _scrollPage) {
      _scrollPage = at.page;
      widget.onPageChanged(at.page);
    }
  }

  /// The piece the music came to rest on opened since: no more scrolling
  /// may come to move the reader on into it.
  void _readPending() {
    final pending = _runPending;
    if (!mounted ||
        pending == null ||
        _source == null ||
        _runBlank(pending) ||
        !_scroll.hasClients ||
        _scrollHeld) {
      return;
    }
    final p = _scroll.position;
    _scrollReading(p.pixels, p.viewportDimension, p.maxScrollExtent);
  }

  /// Scrolled on into setlist piece [index]: the reader moves on into it,
  /// once ([_scrollingInto]), and the list stays where it is.
  void _scrolledInto(int index, int page) {
    final src = _source;
    if (src == null || _scrollingInto == index) return;
    _scrollingInto = index;
    src.onScrolledInto(index, page);
  }

  /// Scrolling stopped: the list counts from the piece showing again, so
  /// its pieces stay few however far the music has gone. Nothing on the
  /// screen moves.
  void _reanchorSoon() {
    if (_reanchorDue || _runAnchor == null || _runAnchor == _here) return;
    _reanchorDue = true;
    // After the frame: the scrolling that stopped has let go of the list.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _reanchorDue = false;
      if (mounted) _reanchor();
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  void _reanchor() {
    final anchor = _runAnchor;
    if (anchor == null ||
        anchor == _here ||
        _source == null ||
        _scrollingInto != null ||
        _scrollTarget != null ||
        !_scroll.hasClients) {
      return;
    }
    final p = _scroll.position;
    // Scrolling again: the next stop does it.
    if (p.isScrollingNotifier.value) return;
    final base = _base;
    _rebuild(() {
      _runAnchor = _here;
      // Read before the list is laid out again from its new anchor, so no
      // frame shows it anywhere else.
      p.correctPixels(p.pixels - base);
    });
  }

  /// The reader moved to another piece by other means than scrolling
  /// (a seek, a jump, a turn into a piece not yet open): the list counts
  /// from it.
  void _runRestarted() {
    _runAnchor = null;
    _runCache = null;
    _scrollingInto = null;
    _runPending = null;
  }

  /// A drag past the top (-1) or the end (1) of the list, by [by] more
  /// pixels: pulled far enough, it moves on past the list's end (into a
  /// piece not open yet, or to the end of the setlist).
  void _scrollPulled(int dir, double by) {
    if (_pullMoved || _awaitingPiece) return;
    _pulled += by.abs();
    if (_pulled < _pullToMove) return;
    _pullMoved = true;
    widget.onPastEnd(dir);
  }

  /// A scroll notification from the list: the reading line moving, a drag
  /// beginning or pulling past an end, or the scrolling stopping.
  void _scrollNotified(ScrollNotification n) {
    if (n is ScrollStartNotification && n.dragDetails != null) {
      _pulled = 0;
      _pullMoved = false;
      _scrollAsked = null;
    } else if (n is OverscrollNotification && n.dragDetails != null) {
      // Clamping physics: the list stays put and reports the overscroll.
      _scrollPulled(n.overscroll < 0 ? -1 : 1, n.overscroll);
    } else if (n is ScrollUpdateNotification) {
      final m = n.metrics;
      _scrollReading(m.pixels, m.viewportDimension, m.maxScrollExtent);
      if (n.dragDetails == null) return;
      // Bouncing physics: the list itself goes past the end.
      final delta = n.scrollDelta ?? 0;
      if (m.pixels < m.minScrollExtent && delta < 0) _scrollPulled(-1, delta);
      if (m.pixels > m.maxScrollExtent && delta > 0) _scrollPulled(1, delta);
    } else if (n is ScrollEndNotification) {
      _reanchorSoon();
      if (_runPending != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _readPending());
      }
    }
  }
}
