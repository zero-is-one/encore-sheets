part of 'score_view.dart';

/// A neighbouring setlist piece, as [ScoreView] shows it beside the first
/// or last page while swiping: its document, with its own ink and marks.
class ScoreNeighbour {
  const ScoreNeighbour({
    required this.document,
    required this.first,
    required this.twoUp,
    required this.continuous,
    required this.layout,
    required this.paper,
    this.zoom,
    this.pageOverlay,
    this.pageCrop,
  });

  final PdfDocument document;
  final int first;
  final bool twoUp;
  final bool continuous;
  final ScoreLayout layout;
  final Paper paper;
  final PageZoom? zoom;

  /// Drawn over each page (0-based index), inside its bounds.
  final Widget Function(int page)? pageOverlay;

  /// Each page's crop and straightening (0-based page), if any.
  final ({Rect? rect, double angle}) Function(int page)? pageCrop;

  int get pageCount => document.pages.length;

  /// Page [i]'s (0-based) width over height as it shows, cropped.
  double aspectOf(int i) =>
      shownAspect(pageAspect(document, i), pageCrop?.call(i).rect);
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
  ScoreNeighbour? _piece(int dir) {
    final piece = dir > 0 ? widget.nextPiece : widget.previousPiece;
    return piece?.continuous == true ? null : piece;
  }

  /// The neighbouring piece's spread nearest this score: the next piece's
  /// first, or the previous piece's last.
  Widget _pieceSpread(ScoreNeighbour n) => _spreadOf(
    n.first,
    n.pageCount,
    (index, {shadow = false}) => _piecePage(n, index, shadow: shadow),
    twoUp: n.twoUp,
    layout: n.layout,
  );

  /// Page [index] (0-based) of the neighbouring piece [n].
  ScorePage _piecePage(ScoreNeighbour n, int index, {bool shadow = false}) {
    final crop = n.pageCrop?.call(index);
    return ScorePage(
      document: n.document,
      pageNumber: index + 1,
      paper: n.paper,
      shadow: shadow,
      overlay: n.pageOverlay?.call(index),
      crop: crop?.rect,
      angle: crop?.angle ?? 0,
    );
  }

  /// Alternate sides, two-up: past the last spread, this score's last page
  /// stays on its side while the next piece's first page takes the other,
  /// before the turn goes on into it. Null when that doesn't apply.
  Widget? _bridgeSpread(int first) {
    final l = widget.layout;
    final next = widget.nextPiece;
    if (!widget.twoUp || !l.alternate || next == null || !next.twoUp) {
      return null;
    }
    if (_pageCount < 2 || first != _pageCount - 1) return null;
    final last = _scorePage(first, shadow: true);
    final incoming = _piecePage(next, 0, shadow: true);
    return Padding(
      padding: const EdgeInsets.all(_spreadPadding),
      child: SpreadRow(
        pages: incomingOnLeft(first) ? [incoming, last] : [last, incoming],
        gap: _spreadGap,
        alignment: GeneralSettings.shared.pageAlign.alignment,
      ),
    );
  }
}
