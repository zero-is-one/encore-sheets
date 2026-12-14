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
  });

  /// Turned back into this piece from the next: a scrolling view starts
  /// at the end of its last page, not the top.
  bool _fromEnd = false;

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

  /// Ticks to build only the controls (the seek bar's setlist-wide pages).
  ValueNotifier<int> get _chromeTick;

  /// What the page view last showed of the pieces: this one and its
  /// neighbours, and their lengths.
  Object? _piecesSeen;

  Object _piecesShown() {
    final pieces = _pieces!;
    final i = _pieceIndex;
    return (
      pieces.documentAt(i - 1),
      pieces.documentAt(i),
      pieces.documentAt(i + 1),
      // Shares a spread with the next piece's last page ([_neighbour]).
      pieces.documentAt(i + 2),
      pieces.pagesIn(i - 1),
      pieces.pagesIn(i + 1),
    );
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
  /// piece of two pages or more (its last page keeps its side).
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
    if (!o.twoUp || o.continuous || o.reflow) return false;
    return o.advance != PageAdvance.alternate || here.pages.length >= 2;
  }

  /// The page the piece [dir] steps to opens on, turning past this one's
  /// end: -1 for its last spread ([_PageTurns._pageAcross]).
  int _pageAcross(int dir);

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

  /// The open piece [dir] steps from this one (+1 next, -1 previous), as
  /// the score view shows it beside this score's ends.
  ScoreNeighbour? _neighbour(int dir) {
    final pieces = _pieces;
    final i = _pieceIndex;
    if (pieces == null || i < 0) return null;
    _focusPieces();
    // Built with these pieces: a piece opening elsewhere in the setlist
    // needn't build the page view again ([_piecesOpened]).
    _piecesSeen = _piecesShown();
    // Settings › Flip between scores › Off: the ends stay ends.
    if (GeneralSettings.shared.flip == FlipScores.off) return null;
    final document = pieces.documentAt(i + dir);
    if (document == null) return null;
    final opts = _opts;
    if (opts.reflow || document.pages.isEmpty) return null;
    final count = document.pages.length;
    final across = _pageAcross(dir);
    final first = across >= 0 ? across : _lastSpread(count, twoUp: opts.twoUp);
    final index = i + dir;
    return _pieceShown(
      index,
      document,
      first,
      // Its last page shares a spread with this score's first.
      bridge:
          dir < 0 &&
          opts.advance != PageAdvance.alternate &&
          first == count - 1 &&
          _bridgesOn(i - 1),
      // Its spread starts on its last page, which shares a spread with the
      // first page of the piece after it, as it will once turned to: slid
      // in alone, the page would show twice the size, then shrink.
      onward: dir > 0 && first == count - 1 && _bridgesOn(index)
          ? _pieceShown(index + 1, pieces.documentAt(index + 1)!, 0)
          : null,
    );
  }

  /// Setlist piece [index] ([document]) as the score view shows it beside
  /// this one, from page [first].
  ScoreNeighbour _pieceShown(
    int index,
    PdfDocument document,
    int first, {
    bool bridge = false,
    ScoreNeighbour? onward,
  }) {
    final id = _pieces!.scores[index].id;
    final opts = _opts;
    final marks = ScoreMarks.of(id);
    final layout = _layoutFor(
      opts,
      marks,
      false,
      aspect: _aspectOf(document, marks, first),
    );
    final size = MediaQuery.sizeOf(context);
    final zooms = marks.zoomsFor(landscape: size.width > size.height);
    final ink = ScoreInk.of(id);
    return ScoreNeighbour(
      document: document,
      first: first,
      twoUp: opts.twoUp && !opts.continuous,
      continuous: opts.continuous,
      layout: layout,
      paper: opts.paper,
      zoom: zooms[first],
      pageOverlay: (p) => Stack(
        fit: StackFit.expand,
        children: [
          PastedMusicLayer(
            marks: marks,
            document: document,
            page: p,
            paper: opts.paper.color,
          ),
          if (!Presenter.shared.hidesMarkings) InkLayer(ink: ink, page: p),
        ],
      ),
      pageCrop: (p) => (rect: marks.crops[p], angle: marks.angles[p] ?? 0),
      bridge: bridge,
      onward: onward,
    );
  }

  /// Opens piece [index] of the setlist in place of this one, on [page]
  /// (-1: its last page). [direction] is the way the turn went, for the
  /// page animation; [swiped] means the swipe has already brought the page
  /// in, so it shows still. [controls] keeps the controls showing. [turn]:
  /// a page turn ran on into it, so an open popover stays open. [half]
  /// lands half-way through its last page, where its split stops a turn,
  /// with the top of the piece after it showing.
  void _openPiece(
    int index, {
    int page = 0,
    int direction = 0,
    bool swiped = false,
    bool controls = false,
    bool turn = false,
    bool half = false,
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
