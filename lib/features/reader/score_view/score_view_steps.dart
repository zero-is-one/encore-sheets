part of 'score_view.dart';

/// How far a turn scrolls where the music runs past the screen (Scroll
/// view, or a [ScoreLayout.tallPage]): Settings' Scroll step, a share of
/// the screen or Line by line ([lineTurnTarget]). Also the moves to a
/// page's top or bottom edge, and auto-scroll's stepped moves.
extension _Steps on ScoreViewState {
  /// Where a turn in direction [dir] goes from [offset] (both in the
  /// scrolling content's pixels), or null at the end. [lines] gives the
  /// lines of music near it, or null when they aren't known; Line by line
  /// then takes the default step.
  double? _turnTarget({
    required double offset,
    required double viewport,
    required double max,
    required List<double> stops,
    required int dir,
    required List<({double top, double bottom})>? Function() lines,
  }) {
    final step = GeneralSettings.shared.scrollStep;
    if (step == ScrollStep.line) {
      final near = lines();
      if (near != null) {
        final target = lineTurnTarget(
          offset: offset,
          viewport: viewport,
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
  ) {
    final found = widget.linesOf?.call(page);
    if (found == null) return null;
    final crop = widget.pageCrop?.call(page).rect;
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
  /// two screens below it; null if any of them isn't known yet.
  List<({double top, double bottom})>? _scrollLines(
    double offset,
    double viewport,
  ) {
    final pages = _pages;
    if (pages.count == 0) return const [];
    final first = pages.pageAt(offset - viewport);
    final last = pages.pageAt(offset + 2 * viewport);
    final out = <({double top, double bottom})>[];
    for (var p = first; p <= last; p++) {
      final lines = _linesOn(p, pages.tops[p], pages.heights[p]);
      if (lines == null) return null;
      out.addAll(lines);
    }
    return out;
  }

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
      final page = pages.pageAt(offset + viewport / 2);
      final top = pages.tops[page];
      final target =
          (dir < 0 ? top : math.max(top, top + pages.heights[page] - viewport))
              .clamp(0.0, p.maxScrollExtent);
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
  /// it moved, or null at the end (or when the pages don't scroll).
  double? _scrollMove(double fraction) {
    if (widget.reflow != null || !widget.scrollMode || !_scroll.hasClients) {
      return null;
    }
    final p = _scroll.position;
    final offset = _scrollTarget ?? p.pixels;
    // This score's own pages: auto-scroll's end is the reader's to handle.
    final max = _ownMax(p);
    final viewport = p.viewportDimension;
    if (offset >= max - 1 || viewport <= 0) return null;
    final pages = _pages;
    var target = math.min(offset + viewport * fraction, max);
    final next = pages.topOf(pages.pageAt(offset) + 1);
    if (next > offset + 1 && next < target) target = next;
    _scrollTo(target, duration: const Duration(milliseconds: 600));
    return (target - offset) / viewport;
  }
}
