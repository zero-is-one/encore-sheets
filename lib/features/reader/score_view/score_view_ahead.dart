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
    List<ScoreNeighbour>? previous;
    List<ScoreNeighbour>? following;
    final reverse = _travel < 0;
    final fast = _rapid;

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
          // A one-page score alone; a longer one's last page keeps its
          // size in a spread ([spreadBlankAt]).
          singleInSpread:
              twoUp &&
              count == 1 &&
              index == first &&
              following?.firstOrNull?.twoUp != true,
        );
        return keyFor(
          document,
          index,
          wholePageSize(box, crop),
          sharpAt(index),
        );
      }
      var distance = index < 0 ? -index - 1 : index - count;
      ScoreNeighbour? piece;
      for (final candidate in index < 0 ? previous! : following!) {
        if (distance < candidate.pageCount) {
          piece = candidate;
          break;
        }
        distance -= candidate.pageCount;
      }
      if (piece == null) return null;
      final i = index < 0 ? piece.pageCount - distance - 1 : distance;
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
                piece.pageCount == 1 && !piece.bridge && piece.onward == null,
          ),
          crop,
        ),
        sharp,
      );
    }

    renders.setWindow(this, (ahead, behind) {
      final forward = math.min(ahead, fast ? 4 : 2) * shown;
      final back = math.min(behind, fast ? 2 : 1) * shown;
      final before = (reverse ? forward : back) - first;
      final after = last + (reverse ? back : forward) - count + 1;
      if (before > 0) {
        previous ??=
            widget.renderNeighbours?.call(-1, before) ??
            [?widget.previousPiece];
      }
      if (after > 0) {
        following ??=
            widget.renderNeighbours?.call(1, after) ?? [?widget.nextPiece];
      }
      return [
        for (var i = first; i <= last; i++) ?at(i),
        for (var d = 1; d <= forward; d++) ...[
          ?at(reverse ? first - d : last + d),
          if (d <= back) ?at(reverse ? last + d : first - d),
        ],
      ];
    });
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
