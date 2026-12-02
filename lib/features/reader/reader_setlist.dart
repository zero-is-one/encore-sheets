part of 'reader_screen.dart';

/// Reading a setlist as one long strip of pages. Every piece stays open
/// ([SetlistPieces]), and turning past a piece's last page moves this
/// reader on to the next piece in place ([_current]): the page view, the
/// controls and the session carry on, so it costs what any turn does.
/// Swiping pulls the next piece in beside this one, and the seek bar runs
/// through the whole setlist.
mixin _SetlistPages on State<ReaderScreen> {
  late final SetlistPieces? _pieces = switch (widget.setlist) {
    final l? => SetlistPieces(l)..addListener(_piecesOpened),
    null => null,
  };

  /// The piece showing: [ReaderScreen.score] until the reader moves on
  /// through the setlist.
  late Score _current = widget.score;

  /// The page view arrived already in place (a swipe brought it in), so
  /// it shows still.
  late bool _still = widget.swiped;

  /// Moves this reader on to setlist piece [index] (see [_openPiece]).
  void _switchPiece(
    int index, {
    required int page,
    required int direction,
    required bool swiped,
    required bool controls,
  });

  bool get _twoUp;
  DisplayOptions get _opts;

  void _piecesOpened() {
    if (mounted) setState(() {});
  }

  void _disposePieces() => _pieces?.dispose();

  /// This score's place in the setlist (-1 outside one).
  int get _pieceIndex => _pieces?.indexOf(_current) ?? -1;

  /// The open piece [dir] steps from this one (+1 next, -1 previous), as
  /// the score view shows it beside this score's ends.
  ScoreNeighbour? _neighbour(int dir) {
    final pieces = _pieces;
    final i = _pieceIndex;
    if (pieces == null || i < 0) return null;
    // Settings › Flip between scores › Off: the ends stay ends.
    if (GeneralSettings.shared.flip == FlipScores.off) return null;
    final document = pieces.documentAt(i + dir);
    if (document == null) return null;
    final id = pieces.scores[i + dir].id;
    final marks = ScoreMarks.of(id);
    final ink = ScoreInk.of(id);
    return ScoreNeighbour(
      document: document,
      pageOverlay: (p) => Stack(
        fit: StackFit.expand,
        children: [
          PastedMusicLayer(
            marks: marks,
            document: document,
            page: p,
            paper: _opts.paper.color,
          ),
          if (!Presenter.shared.hidesMarkings) InkLayer(ink: ink, page: p),
        ],
      ),
      pageCrop: (p) => (rect: marks.crops[p], angle: marks.angles[p] ?? 0),
    );
  }

  /// Opens piece [index] of the setlist in place of this one, on [page]
  /// (-1: its last page). [direction] is the way the turn went, for the
  /// page animation; [swiped] means the swipe has already brought the page
  /// in, so it shows still. [controls] keeps the controls showing.
  void _openPiece(
    int index, {
    int page = 0,
    int direction = 0,
    bool swiped = false,
    bool controls = false,
  }) {
    final pieces = _pieces;
    if (pieces == null || index < 0 || index >= pieces.scores.length) return;
    _switchPiece(
      index,
      // Two-up spreads start on even pages.
      page: _twoUp && page > 0 ? page - page % 2 : page,
      direction: direction,
      swiped: swiped,
      controls: controls,
    );
  }

  /// The seek bar's pages: the whole setlist once every piece is open,
  /// otherwise just this score.
  SeekPages? _setlistSeek(int page) {
    final pieces = _pieces;
    final here = _pieceIndex;
    if (pieces == null || here < 0 || !pieces.ready) return null;
    final start = pieces.startOf(here);
    return SeekPages(
      count: pieces.pageCount,
      page: start + page,
      sections: [
        for (final (i, s) in pieces.scores.indexed)
          (start: pieces.startOf(i), title: s.title),
      ],
      pageAt: (i) {
        final at = pieces.locate(i);
        return (document: pieces.documentAt(at.piece)!, page: at.page);
      },
      labelAt: (i) {
        final at = pieces.locate(i);
        final title = pieces.scores[at.piece].title;
        final mark = ScoreMarks.of(pieces.scores[at.piece].id).bookmarkAt(
          at.page,
        );
        return mark == null ? title : '$title · $mark';
      },
      onSeek: (i) {
        final at = pieces.locate(i);
        if (at.piece == here) return _goTo(at.page);
        _openPiece(
          at.piece,
          page: at.page,
          direction: at.piece > here ? 1 : -1,
          // Seeking: the seek bar stays up in the new piece.
          controls: true,
        );
      },
    );
  }

  void _goTo(int page);
}
