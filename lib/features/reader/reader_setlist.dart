part of 'reader_screen.dart';

/// Reading a setlist as one long strip of pages. Every piece stays open
/// ([SetlistPieces]), and turning past a piece's last page moves this
/// reader on to the next piece in place ([_current]): the page view, the
/// controls and the session carry on, so it costs what any turn does.
/// Swiping pulls the next piece in beside this one, and the seek bar runs
/// through the whole setlist.
mixin _SetlistPages on State<ReaderScreen> {
  late final SetlistPieces? _pieces = switch (widget.setlist) {
    final l? => _openSetlist(l),
    null => null,
  };

  /// The setlist's pieces, this one and those nearest it opening first.
  SetlistPieces _openSetlist(Setlist setlist) {
    final pieces = SetlistPieces(setlist)..addListener(_piecesOpened);
    pieces.focus(math.max(0, _indexIn(pieces)));
    return pieces;
  }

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
    bool turn = false,
    bool half = false,
    bool scrolled = false,
  });

  /// Turned back into this piece from the next: a scrolling view starts
  /// at the end of its last page, not the top.
  bool _fromEnd = false;

  bool get _twoUp;
  DisplayOptions get _opts;

  /// Ticks to build only the controls (the seek bar's setlist-wide pages).
  ValueNotifier<int> get _chromeTick;

  /// What the page view last showed of the pieces: this one and its
  /// neighbours, and their lengths.
  Object? _piecesSeen;

  Object _piecesShown() {
    final pieces = _pieces!;
    final i = _pieceIndex;
    // Scroll view lists pieces further out ([_Run]); pages show the next
    // two at most (the second shares a spread with the next one's last
    // page, [_neighbour]).
    final (before, after) = _opts.continuous ? (4, 4) : (1, 2);
    return Object.hashAll([
      for (var j = i - before; j <= i + after; j++) ...[
        pieces.documentAt(j),
        pieces.pagesIn(j),
        pieces.shapesAt(j) == null,
      ],
    ]);
  }

  /// Pieces opened or were measured (at most once a frame). Only when this
  /// piece or its neighbours changed does the whole reader build again;
  /// otherwise only the seek bar's count of pages changed.
  void _piecesOpened() {
    if (!mounted) return;
    final seen = _piecesShown();
    if (seen != _piecesSeen) {
      _piecesSeen = seen;
      setState(() {});
    } else {
      _chromeTick.value++;
    }
  }

  /// The pieces nearest the one showing open first ([SetlistPieces.focus]).
  void _focusPieces() {
    final i = _pieceIndex;
    if (i >= 0) _pieces?.focus(i);
  }

  void _disposePieces() => _pieces?.dispose();

  /// Index among playable entries, distinct from a score's library ID.
  late int _pieceIndex = _initialPieceIndex();
  int _pieceRevision = 0;

  int _initialPieceIndex() {
    final pieces = _pieces;
    return pieces == null ? -1 : _indexIn(pieces);
  }

  int _indexIn(SetlistPieces pieces) {
    final slot = widget.setlistSlot;
    final entry = pieces.entries.indexWhere(
      (entry) => entry.slot == slot && entry.score.id == _current.id,
    );
    return entry >= 0 ? entry : pieces.indexOf(_current);
  }

  int get _pieceSlot =>
      _pieceIndex < 0 ? -1 : _pieces!.entries[_pieceIndex].slot;

  /// Two pages: piece [index]'s last page, when it would show alone, shows
  /// beside the first page of the piece after it instead (the score view's
  /// bridge spread), in pages, not scrolling. With Alternate sides, only a
  /// piece of two pages or more (its last page keeps its side). The same
  /// with an Ensemble spread, the facing page on another device.
  bool _bridgesOn(int index) {
    final pieces = _pieces;
    if (pieces == null || index < 0 || index + 1 >= pieces.scores.length) {
      return false;
    }
    if (GeneralSettings.shared.flip == FlipScores.off) return false;
    final here = pieces.documentAt(index);
    final next = pieces.documentAt(index + 1);
    if (here == null || here.pages.isEmpty) return false;
    if (next == null || next.pages.isEmpty) return false;
    // Every piece is read with the same display mode.
    final o = _opts;
    if (o.continuous || o.reflow) return false;
    // Ensemble spread: the facing page shows on another device.
    if (!o.twoUp) return Ensemble.shared.leadsSpread;
    return o.advance != PageAdvance.alternate || here.pages.length >= 2;
  }

  /// The score view has the piece [dir] steps to ([_neighbour]): it is
  /// open and can show beside this one.
  bool _hasNeighbour(int dir) {
    final pieces = _pieces;
    final i = _pieceIndex;
    if (pieces == null || i < 0) return false;
    if (GeneralSettings.shared.flip == FlipScores.off) return false;
    final document = pieces.documentAt(i + dir);
    if (document == null || document.pages.isEmpty) return false;
    return !_opts.reflow;
  }

  /// Opens piece [index] of the setlist in place of this one, on [page]
  /// (-1: its last page). [direction] is the way the turn went, for the
  /// page animation; [swiped] means the swipe has already brought the page
  /// in, so it shows still. [controls] keeps the controls showing. [turn]:
  /// a page turn ran on into it, so an open popover stays open. [half]
  /// lands half-way through its last page, where its split stops a turn,
  /// with the top of the piece after it showing. [scrolled]: the scroll
  /// view ran on into it, and its list stays where it is.
  void _openPiece(
    int index, {
    int page = 0,
    int direction = 0,
    bool swiped = false,
    bool controls = false,
    bool turn = false,
    bool half = false,
    bool scrolled = false,
  }) {
    final pieces = _pieces;
    if (pieces == null || index < 0 || index >= pieces.scores.length) return;
    _switchPiece(
      index,
      page: page,
      direction: direction,
      swiped: swiped,
      controls: controls,
      turn: turn,
      half: half,
      scrolled: scrolled,
    );
  }

  /// The seek bar's pages: the whole setlist once every piece is open,
  /// otherwise just this score.
  SeekPages? _setlistSeek(int page) {
    final pieces = _pieces;
    final here = _pieceIndex;
    if (pieces != null && here >= 0) _focusPieces();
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
