part of 'score_view.dart';

/// Pages drawn before they're reached: [PageRenders.ahead] turns on and
/// [PageRenders.behind] back from the pages showing, nearest first. The
/// window runs on into the setlist's neighbouring pieces, so the first
/// pages of the next piece are drawn by the time this one ends.
extension _Ahead on ScoreViewState {
  void _scheduleDrawAhead() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _drawAhead();
    });
  }

  void _drawAhead() {
    final renders = PageRenders.shared;
    final box = renders.readerBox;
    if (box == null || widget.reflow != null) return;
    final shown = widget.twoUp ? 2 : 1;
    final first = widget.page;
    final last = math.min(first + shown, _pageCount) - 1;

    PageRenderKey? at(int i) {
      final (PdfDocument, int)? place;
      if (i >= 0 && i < _pageCount) {
        place = (widget.document, i);
      } else if (i >= _pageCount) {
        final n = widget.nextPiece;
        final j = i - _pageCount;
        place = n != null && j < n.pageCount ? (n.document, j) : null;
      } else {
        final p = widget.previousPiece;
        final j = (p?.pageCount ?? 0) + i;
        place = p != null && j >= 0 ? (p.document, j) : null;
      }
      if (place == null) return null;
      final (doc, index) = place;
      return (
        document: doc,
        page: index + 1,
        width: PageRenders.widthFor(doc.pages[index], box),
      );
    }

    final ahead = renders.ahead * shown;
    final behind = renders.behind * shown;
    renders.setWindow([
      for (var i = first; i <= last; i++) ?at(i),
      for (var d = 1; d <= math.max(ahead, behind); d++) ...[
        if (d <= ahead) ?at(last + d),
        if (d <= behind) ?at(first - d),
      ],
    ]);
  }
}
