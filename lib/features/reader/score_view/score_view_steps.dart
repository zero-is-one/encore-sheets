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
  /// with the setlist's earlier pieces over this one. [covered] is how far
  /// down the screen [offset] is: the lines above it aren't whole.
  double? _turnTarget({
    required double offset,
    required double viewport,
    required double max,
    required List<double> stops,
    required int dir,
    required List<({double top, double bottom})>? Function() lines,
    double min = 0,
    double covered = 0,
  }) {
    final step = widget.layout.scrollStep;
    if (step == ScrollStep.line) {
      final near = lines();
      if (near != null) {
        final target = lineTurnTarget(
          offset: offset,
          viewport: viewport - covered,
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
  /// two screens below it, across the ends of setlist pieces ([_Run]);
  /// null if any of them isn't known yet.
  List<({double top, double bottom})>? _scrollLines(
    double offset,
    double viewport,
  ) {
    final run = _run;
    final from = run.locate(offset - viewport);
    final to = run.locate(offset + 2 * viewport);
    final out = <({double top, double bottom})>[];
    for (var s = from.slot; s <= to.slot; s++) {
      final piece = run.pieces[s];
      final pages = piece.pages;
      final first = s == from.slot ? from.page : 0;
      final last = s == to.slot ? to.page : pages.count - 1;
      for (var p = first; p <= last && p < pages.count; p++) {
        final lines = _runLinesOn(
          piece.index,
          p,
          run.tops[s] + pages.tops[p],
          pages.heights[p],
        );
        if (lines == null) return null;
        out.addAll(lines);
      }
    }
    return out;
  }

  /// The lines on page [page] of setlist piece [index] (this score's or
  /// another's), drawn [height] tall from [top].
  List<({double top, double bottom})>? _runLinesOn(
    int index,
    int page,
    double top,
    double height,
  ) => _runBlank(index)
      ? const []
      : switch (_runPiece(index)) {
          final n? => _linesFrom(
            n.linesOf?.call(page),
            n.pageCrop?.call(page).rect,
            top,
            height,
          ),
          null => _linesOn(page, top, height),
        };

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
      // The page there, in this score or another piece of the setlist.
      final run = _run;
      final at = run.locate(offset + viewport / 2);
      final pages = run.pieces[at.slot].pages;
      if (pages.count == 0) return;
      final top = run.pageTop(at.slot, at.page);
      final height = pages.heights[at.page];
      final target =
          (dir < 0
                  ? top
                  // The list's offsets count from under the top bar.
                  : math.max(top, top + height - (viewport - _scrollTopPad)))
              .clamp(p.minScrollExtent, p.maxScrollExtent);
      if ((target - offset).abs() < 1) return;
      final screens = (target - offset).abs() / viewport;
      _scrollTo(
        target,
        duration: Duration(
          milliseconds: (200 + 250 * screens).round().clamp(200, 600),
        ),
        turn: true,
      );
      return widget.onStepped?.call();
    }
    final tall = _tallExtent();
    if (tall == null) return;
    final target = dir < 0 ? 0.0 : tall.max;
    if ((target - tall.offset).abs() < 1) return;
    _glideTall(target);
    widget.onStepped?.call();
  }

  /// Auto-scroll's stepped moves: [fraction] of a screen down, stopping
  /// at the next page's top when that comes first. The share of a screen
  /// it moved, or null at the end (or when the pages don't scroll). With
  /// [onward] it goes on into the setlist's next piece ([_Run]).
  double? _scrollMove(double fraction, {bool onward = false}) {
    if (widget.reflow != null) return _strip.currentState?.move(fraction);
    if (!widget.scrollMode || !_scroll.hasClients) {
      return null;
    }
    final p = _scroll.position;
    final offset = _scrollTarget ?? p.pixels;
    // Otherwise this score's own pages: the end is the reader's to handle.
    final max = onward ? p.maxScrollExtent : _ownMax(p);
    final viewport = p.viewportDimension;
    if (offset >= max - 1 || viewport <= 0) return null;
    final run = _run;
    var target = math.min(offset + viewport * fraction, max);
    final at = run.locate(offset);
    final next = run.pageTop(at.slot, at.page + 1);
    if (next > offset + 1 && next < target) target = next;
    _scrollTo(target, duration: const Duration(milliseconds: 600), turn: true);
    return (target - offset) / viewport;
  }
}
