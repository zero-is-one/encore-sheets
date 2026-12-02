part of 'score_view.dart';

/// Pages drawn before they're reached: [PageRenders.ahead] turns on and
/// [PageRenders.behind] back from the pages showing, nearest first. The
/// window runs on into the setlist's neighbouring pieces, so the first
/// pages of the next piece are drawn by the time this one ends.
extension _Ahead on ScoreViewState {
  void _scheduleDrawAhead() {
    if (_drawAheadScheduled) return;
    _drawAheadScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _drawAheadScheduled = false;
      if (mounted) _drawAhead();
    });
  }

  void _drawAhead() {
    final renders = PageRenders.shared;
    final scroll = widget.scrollMode;
    final size = scroll ? _scrollSize : _viewSize;
    if (widget.reflow != null || size == null || size.isEmpty) {
      renders.clearWindow(this);
      return;
    }
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final document = widget.document;
    final count = _pageCount;
    final twoUp = widget.twoUp && !scroll;
    final layout = widget.layout;
    final shown = twoUp || layout.halfView && layout.half ? 2 : 1;
    final first = widget.page;
    final last = math.min(first + shown, count) - 1;
    final previous = widget.previousPiece;
    final next = widget.nextPiece;

    PageRenderKey? keyFor(PdfDocument doc, int index, Size box) {
      if (index < 0 || index >= doc.pages.length || box.isEmpty) return null;
      return (
        document: doc,
        page: index + 1,
        width: PageRenders.widthFor(doc.pages[index], box * dpr),
      );
    }

    PageRenderKey? at(int index) {
      if (index >= 0 && index < count) {
        final box = _pageBox(
          size,
          continuous: scroll,
          twoUp: twoUp,
          singleInSpread: twoUp && first == count - 1 && index == first,
          fit: layout.fit,
        );
        return keyFor(document, index, box);
      }
      final piece = index < 0 ? previous : next;
      if (piece == null) return null;
      return keyFor(
        piece.document,
        index < 0 ? piece.pageCount + index : index - count,
        _pageBox(
          size,
          continuous: piece.continuous,
          twoUp: piece.twoUp,
          singleInSpread: piece.first == piece.pageCount - 1,
          fit: piece.layout.fit,
        ),
      );
    }

    renders.setWindow(
      this,
      (ahead, behind) => [
        for (var i = first; i <= last; i++) ?at(i),
        for (var d = 1; d <= math.max(ahead, behind) * shown; d++) ...[
          if (d <= ahead * shown) ?at(last + d),
          if (d <= behind * shown) ?at(first - d),
        ],
      ],
    );
  }

  Size _pageBox(
    Size size, {
    required bool continuous,
    required bool twoUp,
    required bool singleInSpread,
    required FitMode fit,
  }) {
    if (continuous || (!twoUp && fit == FitMode.stretch)) {
      return Size(size.width, size.width / ScorePage.aspectRatio);
    }
    final height = twoUp ? size.height - 2 * _spreadPadding : size.height;
    final width = !twoUp
        ? size.width
        : singleInSpread
        ? size.width - 2 * _spreadPadding
        : (size.width - 2 * _spreadPadding - _spreadGap) / 2;
    final fittedWidth = math.min(width, height * ScorePage.aspectRatio);
    return Size(fittedWidth, fittedWidth / ScorePage.aspectRatio);
  }
}
