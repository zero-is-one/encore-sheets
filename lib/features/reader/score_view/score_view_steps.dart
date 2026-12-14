part of 'score_view.dart';

/// How far a turn scrolls where the music runs past the screen (Scroll
/// view, or a [ScoreLayout.tallPage]): the display mode's Scroll step, a share of
/// the screen or Line by line ([lineTurnTarget]). Also the moves to a
/// page's top or bottom edge, and auto-scroll's stepped moves.
extension _Steps on ScoreViewState {
  /// Where a turn in direction [dir] goes from [offset] (both in the
  /// scrolling content's pixels), or null at the end. [lines] gives the
  /// lines of music near it, or null when they aren't known; Line by line
  /// then takes the default step. [min] is the smallest offset: below 0
  /// with the previous setlist piece's page hung over the first.
  double? _turnTarget({
    required double offset,
    required double viewport,
    required double max,
    required List<double> stops,
    required int dir,
    required List<({double top, double bottom})>? Function() lines,
    double min = 0,
  }) {
    final step = widget.layout.scrollStep;
    if (step == ScrollStep.line) {
      final near = lines();
      if (near != null) {
        final target = lineTurnTarget(
          offset: offset,
          viewport: viewport,
          min: min,
          max: max,
          lines: near,
          dir: dir,
        );
        if (target != null) return target;
      }
    }
    return scrollTurnTarget(
      offset: offset,
      viewport: viewport,
      min: min,
      max: max,
      stops: stops,
      dir: dir,
      step: step.fraction ?? scrollStepFraction,
    );
  }

  /// The lines of music on [page] drawn [height] tall from [top], in the
  /// same pixels; null while they aren't known. A crop cuts off the lines
  /// outside it.
  List<({double top, double bottom})>? _linesOn(
    int page,
    double top,
    double height,
  ) => _linesFrom(
    widget.linesOf?.call(page),
    widget.pageCrop?.call(page).rect,
    top,
    height,
  );

  /// The lines [found] on a page (page fractions) cropped by [crop], drawn
  /// [height] tall from [top]; null while they aren't known.
  List<({double top, double bottom})>? _linesFrom(
    List<Rect>? found,
    Rect? crop,
    double top,
    double height,
  ) {
    if (found == null) return null;
    final from = crop?.top ?? 0;
    final span = crop?.height ?? 1;
    if (span <= 0) return const [];
    double y(double f) => top + (f - from) / span * height;
    return [
      for (final r in found)
        if (r.bottom > from && r.top < from + span)
          (top: y(r.top), bottom: y(r.bottom)),
    ];
  }

  /// Scroll view: the lines on the pages from a screen above [offset] to
  /// two screens below it, the neighbouring pieces' pages hung over the
  /// first and under the last included; null if any of them isn't known
  /// yet.
  List<({double top, double bottom})>? _scrollLines(
    double offset,
    double viewport,
  ) {
    final pages = _pages;
    if (pages.count == 0) return const [];
    final from = offset - viewport;
    final to = offset + 2 * viewport;
    final first = pages.pageAt(from);
    final last = pages.pageAt(to);
    final out = <({double top, double bottom})>[];
    for (final h in _hungPages()) {
      if (h.top > 0 || h.top + h.height < from) continue;
      final lines = _hungLines(h);
      if (lines == null) return null;
      out.addAll(lines);
    }
    for (var p = first; p <= last; p++) {
      final lines = _linesOn(p, pages.tops[p], pages.heights[p]);
      if (lines == null) return null;
      out.addAll(lines);
    }
    for (final h in _hungPages()) {
      if (h.top <= 0 || h.top > to) continue;
      final lines = _hungLines(h);
      if (lines == null) return null;
      out.addAll(lines);
    }
    return out;
  }

  /// A neighbouring piece's hung page's lines, where it hangs.
  List<({double top, double bottom})>? _hungLines(
    ({ScoreNeighbour piece, int page, double top, double height}) h,
  ) => _linesFrom(
    h.piece.linesOf?.call(h.page),
    h.piece.pageCrop?.call(h.page).rect,
    h.top,
    h.height,
  );

  /// Top of this page ([dir] -1) or bottom ([dir] 1): moves to that edge
  /// of the page under the middle of the screen. Never turns the page;
  /// nothing happens where there's nothing to scroll (a page that fits,
  /// two pages, Reflow) or when already there.
  void _pageEdge(int dir) {
    if (widget.reflow != null) return;
    if (widget.scrollMode) {
      if (!_scroll.hasClients) return;
      final p = _scroll.position;
      final offset = _scrollTarget ?? p.pixels;
      final viewport = p.viewportDimension;
      final pages = _pages;
      if (pages.count == 0) return;
      final middle = offset + viewport / 2;
      final page = pages.pageAt(middle);
      var (top, height) = (pages.tops[page], pages.heights[page]);
      // A neighbouring piece's page hung over the first or under the
      // last, when that's the one there.
      for (final h in _hungPages()) {
        if (middle >= h.top && middle < h.top + h.height + _Scroll._pageGap) {
          (top, height) = (h.top, h.height);
        }
      }
      final target = (dir < 0 ? top : math.max(top, top + height - viewport))
          .clamp(p.minScrollExtent, p.maxScrollExtent);
      if ((target - offset).abs() < 1) return;
      final screens = (target - offset).abs() / viewport;
      return _scrollTo(
        target,
        duration: Duration(
          milliseconds: (200 + 250 * screens).round().clamp(200, 600),
        ),
      );
    }
    final tall = _tallExtent();
    if (tall == null) return;
    final target = dir < 0 ? 0.0 : tall.max;
    if ((target - tall.offset).abs() < 1) return;
    _glideTall(target);
  }

  /// Auto-scroll's stepped moves: [fraction] of a screen down, stopping
  /// at the next page's top when that comes first. The share of a screen
  /// it moved, or null at the end (or when the pages don't scroll). With
  /// [onward] it goes on into the next piece's page hung under the last.
  double? _scrollMove(double fraction, {bool onward = false}) {
    if (widget.reflow != null || !widget.scrollMode || !_scroll.hasClients) {
      return null;
    }
    // Moving on into the next piece: the pages hold still till it's here.
    if (_awaitingPiece) return 0;
    final p = _scroll.position;
    final offset = _scrollTarget ?? p.pixels;
    // Otherwise this score's own pages: the end is the reader's to handle.
    final max = onward ? _onwardMax(p) : _ownMax(p);
    final viewport = p.viewportDimension;
    if (offset >= max - 1 || viewport <= 0) return null;
    final pages = _pages;
    var target = math.min(offset + viewport * fraction, max);
    final next = offset < 0 ? 0.0 : pages.topOf(pages.pageAt(offset) + 1);
    if (next > offset + 1 && next < target) target = next;
    _scrollTo(target, duration: const Duration(milliseconds: 600));
    return (target - offset) / viewport;
  }
}
