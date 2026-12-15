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
    this.geometryRevision,
    this.zoom,
    this.pageOverlay,
    this.pageCrop,
    this.bridge = false,
    this.onward,
    this.linesOf,
  });

  final PdfDocument document;
  final int first;
  final bool twoUp;
  final bool continuous;
  final ScoreLayout layout;
  final Paper paper;
  final Object? geometryRevision;
  final PageZoom? zoom;

  /// Drawn over each page (0-based index), inside its bounds.
  final Widget Function(int page)? pageOverlay;

  /// Each page's crop and straightening (0-based page), if any.
  final ({Rect? rect, double angle}) Function(int page)? pageCrop;

  /// The previous piece, two-up: its spread at [first] is its last page
  /// beside this score's first, as they showed together.
  final bool bridge;

  /// The next piece, two-up: its spread at [first] is its last page beside
  /// the first page of [onward], the piece after it, as they'll show once
  /// turned to.
  final ScoreNeighbour? onward;

  /// The lines of music found on a page (0-based), as
  /// [ScoreView.linesOf] gives them: for Line by line turns into it.
  final List<Rect>? Function(int page)? linesOf;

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
    if (widget.slidePiece case final resolve?) return resolve(dir);
    final piece = dir > 0 ? widget.nextPiece : widget.previousPiece;
    return piece?.continuous == true ? null : piece;
  }

  /// The neighbouring piece's spread nearest this score: the next piece's
  /// first, or the previous piece's last. A last page beside its partner in
  /// the next piece or this one, as [_bridgeSpread] shows it once turned to.
  Widget _pieceSpread(ScoreNeighbour n) {
    final onward = n.onward;
    if ((n.bridge && widget.twoUp) || (onward != null && n.twoUp)) {
      return _bridgeRow([
        _piecePage(n, n.first, shadow: true),
        if (onward != null)
          _piecePage(onward, 0, shadow: true)
        else
          _scorePage(0, shadow: true),
      ]);
    }
    return _spreadOf(
      n.first,
      n.pageCount,
      (index, {shadow = false}) => _piecePage(n, index, shadow: shadow),
      twoUp: n.twoUp,
      layout: n.layout,
    );
  }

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

  /// Two-up in a setlist: this score's last page, which would show alone,
  /// shares its spread with the next piece's first page, as if the two
  /// were one score. With Alternate sides, past the last spread, the last
  /// page stays on its side while the incoming page takes the other,
  /// before the turn goes on into it. Null when that doesn't apply.
  Widget? _bridgeSpread(int first) {
    final next = widget.nextPiece;
    if (!widget.twoUp || next == null || !next.twoUp) return null;
    if (first != _pageCount - 1) return null;
    final alternate = widget.layout.alternate;

    final last = _scorePage(first, shadow: true);
    final incoming = _piecePage(next, 0, shadow: true);
    return _bridgeRow(
      alternate && incomingOnLeft(first + (widget.alternateOffset ? 1 : 0))
          ? [incoming, last]
          : [last, incoming],
    );
  }

  /// Two pages of neighbouring pieces side by side, as one spread.
  Widget _bridgeRow(List<ScorePage> pages) => Padding(
    padding: const EdgeInsets.all(_spreadPadding),
    child: SpreadRow(
      pages: pages,
      gap: _spreadGap,
      alignment: GeneralSettings.shared.pageAlign.alignment,
    ),
  );
}
