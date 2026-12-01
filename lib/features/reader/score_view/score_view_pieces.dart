part of 'score_view.dart';

/// A neighbouring setlist piece, as [ScoreView] shows it beside the first
/// or last page while swiping: its document, with its own ink and marks.
class ScoreNeighbour {
  const ScoreNeighbour({
    required this.document,
    this.pageOverlay,
    this.pageCrop,
  });

  final PdfDocument document;

  /// Drawn over each page (0-based index), inside its bounds.
  final Widget Function(int page)? pageOverlay;

  /// Each page's crop and straightening (0-based page), if any.
  final ({Rect? rect, double angle}) Function(int page)? pageCrop;

  int get pageCount => document.pages.length;
}

/// Pages of this score and of the neighbouring pieces.
extension _Pieces on ScoreViewState {
  ScorePage _scorePage(int index, {bool shadow = false}) {
    final crop = widget.pageCrop?.call(index);
    return ScorePage(
      document: widget.document,
      pageNumber: index + 1,
      paper: widget.paper,
      shadow: shadow,
      overlay: widget.pageOverlay?.call(index),
      crop: crop?.rect,
      angle: crop?.angle ?? 0,
    );
  }

  /// The piece [dir] steps past this score's ends (+1 next, -1 previous),
  /// if the reader gave one.
  ScoreNeighbour? _piece(int dir) =>
      dir > 0 ? widget.nextPiece : widget.previousPiece;

  /// The neighbouring piece's spread nearest this score: the next piece's
  /// first, or the previous piece's last.
  Widget _pieceSpread(ScoreNeighbour n, int dir) {
    final last = n.pageCount - 1;
    final first = dir > 0
        ? 0
        : widget.twoUp
        ? last - last % 2
        : last;
    ScorePage page(int index, {bool shadow = false}) {
      final crop = n.pageCrop?.call(index);
      return ScorePage(
        document: n.document,
        pageNumber: index + 1,
        paper: widget.paper,
        shadow: shadow,
        overlay: n.pageOverlay?.call(index),
        crop: crop?.rect,
        angle: crop?.angle ?? 0,
        // The next reader starts on this page: hand it the drawing.
        keep: true,
      );
    }

    return _spreadOf(first, n.pageCount, page);
  }
}
