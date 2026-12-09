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
  ScoreLayout _layoutFor(
    DisplayOptions opts,
    ScoreMarks marks,
    bool half, {
    required double aspect,
  });
  double _aspectOf(PdfDocument? document, ScoreMarks marks, int page);
  int _lastSpread(int count, {bool? twoUp});

  void _piecesOpened() {
    if (mounted) setState(() {});
  }

  void _disposePieces() => _pieces?.dispose();

  /// Index among playable entries, distinct from a score's library ID.
  late int _pieceIndex = _initialPieceIndex();
  int _pieceRevision = 0;

  int _initialPieceIndex() {
    final pieces = _pieces;
    if (pieces == null) return -1;
    final slot = widget.setlistSlot;
    final entry = pieces.entries.indexWhere(
      (entry) => entry.slot == slot && entry.score.id == _current.id,
    );
    return entry >= 0 ? entry : pieces.indexOf(_current);
  }

  int get _pieceSlot =>
      _pieceIndex < 0 ? -1 : _pieces!.entries[_pieceIndex].slot;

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
    final opts = ScoreDisplays.of(id);
    if (opts.reflow || document.pages.isEmpty) return null;
    final marks = ScoreMarks.of(id);
    final first = dir > 0
        ? 0
        : _lastSpread(document.pages.length, twoUp: opts.twoUp);
    final layout = _layoutFor(
      opts,
      marks,
      false,
      aspect: _aspectOf(document, marks, first),
    );
    final size = MediaQuery.sizeOf(context);
    final zooms = marks.zoomsFor(landscape: size.width > size.height);
    final ink = ScoreInk.of(id);
    if (marks.sheetSpace || ink.sheetSpace) {
      unawaited(toPageSpace(document, ink, marks).then((_) => _piecesOpened()));
    }
    return ScoreNeighbour(
      document: document,
      first: first,
      twoUp: opts.twoUp && !opts.continuous,
      continuous: opts.continuous,
      layout: layout,
      paper: opts.paper,
      zoom: zooms[first],
      pageOverlay: (p) => marks.sheetSpace || ink.sheetSpace
          ? const SizedBox.expand()
          : Stack(
              fit: StackFit.expand,
              children: [
                PastedMusicLayer(
                  marks: marks,
                  document: document,
                  page: p,
                  paper: opts.paper.color,
                ),
                if (!Presenter.shared.hidesMarkings)
                  InkLayer(ink: ink, page: p),
              ],
            ),
      pageCrop: (p) => marks.sheetSpace
          ? (rect: null, angle: 0)
          : (rect: marks.crops[p], angle: marks.angles[p] ?? 0),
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
      page: page,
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
        return (
          document: pieces.documentAt(at.piece)!,
          page: at.page,
          score: pieces.scores[at.piece].id,
        );
      },
      labelAt: (i) {
        final at = pieces.locate(i);
        final title = pieces.scores[at.piece].title;
        final mark = ScoreMarks.of(pieces.scores[at.piece].id)
            .bookmarkAt(at.page);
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
