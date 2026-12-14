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

    // Drawn as sharp as each page will show ([PageSharpness]): a page
    // zoomed to fit the width shows larger than its box, and drawn at the
    // box's size it would be drawn again on arrival.
    PageRenderKey? keyFor(PdfDocument doc, int index, Size box, double sharp) {
      if (index < 0 || index >= doc.pages.length || box.isEmpty) return null;
      return (
        document: doc,
        page: index + 1,
        width: PageRenders.widthFor(doc.pages[index], box * (dpr * sharp)),
      );
    }

    // Only single pages turned whole keep a zoom ([_keepsZoom]).
    double sharpAt(int index) {
      if (scroll) return 1;
      if (index >= first && index <= last) return _sharp.value;
      return PageSharpness.forZoom(_zoomFor(index).getMaxScaleOnAxis());
    }

    PageRenderKey? at(int index) {
      if (index >= 0 && index < count) {
        final crop = widget.pageCrop?.call(index).rect;
        final box = _pageBox(
          size,
          shownAspect(pageAspect(document, index), crop),
          continuous: scroll,
          twoUp: twoUp,
          // The last page alone, unless the next piece's first shares it.
          singleInSpread:
              twoUp &&
              first == count - 1 &&
              index == first &&
              next?.twoUp != true,
        );
        return keyFor(
          document,
          index,
          wholePageSize(box, crop),
          sharpAt(index),
        );
      }
      final piece = index < 0 ? previous : next;
      if (piece == null) return null;
      final i = index < 0 ? piece.pageCount + index : index - count;
      if (i < 0 || i >= piece.pageCount) return null;
      final crop = piece.pageCrop?.call(i).rect;
      // The piece's spread nearest this score shows at its own zoom.
      final sharp = scroll || i != piece.first
          ? 1.0
          : PageSharpness.forZoom(_neighbourZoom(piece).getMaxScaleOnAxis());
      return keyFor(
        piece.document,
        i,
        wholePageSize(
          _pageBox(
            size,
            shownAspect(pageAspect(piece.document, i), crop),
            continuous: piece.continuous,
            twoUp: piece.twoUp,
            singleInSpread:
                piece.first == piece.pageCount - 1 &&
                !piece.bridge &&
                piece.onward == null,
          ),
          crop,
        ),
        sharp,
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

  /// The box a page of [aspect] (width over height) shows in. In a spread
  /// its partner is taken to be the same shape: near enough for how
  /// sharply to draw it.
  Size _pageBox(
    Size size,
    double aspect, {
    required bool continuous,
    required bool twoUp,
    required bool singleInSpread,
  }) {
    if (continuous) return Size(size.width, size.width / aspect);
    final height = twoUp ? size.height - 2 * _spreadPadding : size.height;
    final width = !twoUp
        ? size.width
        : singleInSpread
        ? size.width - 2 * _spreadPadding
        : (size.width - 2 * _spreadPadding - _spreadGap) / 2;
    final fittedWidth = math.max(0.0, math.min(width, height * aspect));
    return Size(fittedWidth, fittedWidth / aspect);
  }
}
