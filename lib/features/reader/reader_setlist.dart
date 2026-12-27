part of 'reader_screen.dart';

/// Reading a setlist as one long strip of pages. Nearby pieces stay open
/// ([SetlistPieces]), and turning past a piece's last page moves this
/// reader on to the next piece in place ([_current]): the page view, the
/// controls and the session carry on, so it costs what any turn does.
/// Swiping pulls the next piece in beside this one, and the seek bar runs
/// through the whole setlist.
mixin _SetlistPages on State<ReaderScreen>, _InFront {
  /// The setlist being read, in the running order read by. Another takes
  /// its place when it's changed ([_SetlistEdits]); the open piece stays in
  /// it until it's left, also once taken out of the saved one.
  late Setlist? _setlist = widget.setlist;

  /// The setlist as saved, for sharing and printing: [_setlist] can still
  /// hold an open piece that was taken out of it.
  Setlist? get _savedSetlist => switch (_setlist) {
    final l? => Library.shared.setlistById(l.id) ?? l,
    null => null,
  };

  /// The open piece's place in [_setlist], for when [_pieces] left it out.
  late int? _slot = widget.setlistSlot;

  /// Another takes its place when a piece this one left out arrives
  /// ([_Arrivals]) or the running order is changed ([_SetlistEdits]).
  late SetlistPieces? _pieces = switch (_setlist) {
    final l? => _openSetlist(l),
    null => null,
  };

  /// The setlist's pieces, this one (at [slot] if given) and those nearest
  /// it opening first.
  SetlistPieces _openSetlist(Setlist setlist, {int? slot}) {
    final pieces = SetlistPieces(setlist, open: slot ?? _slot)
      ..addListener(_piecesOpened);
    pieces.focus(math.max(0, _indexIn(pieces, slot: slot)));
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

  bool get _audioHoldsScore;
  bool _alternateOffset = false;

  int _adjacent(int from, int dir) {
    var i = from + dir;
    while (_pieces?.failed(i) ?? false) {
      i += dir;
    }
    return i;
  }

  bool get _twoUp;
  DisplayOptions get _opts;

  /// Ticks to build only the controls (the seek bar's setlist-wide pages).
  ValueNotifier<int> get _chromeTick;

  /// What the page view last showed of the pieces: this one and its
  /// neighbours, and their lengths.
  Object? _piecesSeen;
  int? _seekLength;
  bool get _needsSeekUpdates;

  Object _piecesShown() {
    final pieces = _pieces!;
    final i = _pieceIndex;
    // Scroll view lists pieces further out ([_Run]); pages show the next
    // two at most (the second shares a spread with the next one's last
    // page, [_neighbour]).
    final (before, after) = _opts.continuous ? (4, 4) : (2, 3);
    return Object.hashAll([
      for (final j in [
        if (!_opts.continuous && !_twoUp && !Ensemble.shared.leadsSpread) ...[
          _adjacent(i, -1),
          i,
          _adjacent(i, 1),
        ] else
          for (var j = i - before; j <= i + after; j++) j,
      ]) ...[
        j,
        pieces.documentAt(j),
        pieces.pagesIn(j),
        pieces.shapesAt(j) == null,
        // Never seen before, its shapes are guesses until it's measured.
        switch (pieces.documentAt(j)) {
          final d? => pagesMeasured(d),
          null => false,
        },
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
    } else if (_needsSeekUpdates && _seekLength != _readyLength) {
      _chromeTick.value++;
    }
  }

  int? get _readyLength {
    final pieces = _pieces;
    return pieces != null && pieces.ready ? pieces.pageCount : null;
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

  int _indexIn(SetlistPieces pieces, {int? slot}) {
    slot ??= _slot;
    final entry = pieces.entries.indexWhere(
      (entry) => entry.slot == slot && entry.score.id == _current.id,
    );
    return entry >= 0 ? entry : pieces.indexOf(_current);
  }

  /// This piece's place in the setlist, also when [_pieces] left it out
  /// (its PDF is missing); -1 outside a setlist.
  int get _pieceSlot {
    if (_pieceIndex >= 0) return _pieces!.entries[_pieceIndex].slot;
    final ids = _setlist?.scoreIds;
    if (ids == null) return -1;
    final slot = _slot ?? -1;
    return slot >= 0 && slot < ids.length && ids[slot] == _current.id
        ? slot
        : ids.indexOf(_current.id);
  }

  /// Two pages: piece [index]'s last page, when it would show alone, shows
  /// beside the first page of the piece after it instead (the score view's
  /// bridge spread), in pages, not scrolling. The same
  /// with an Ensemble spread, the facing page on another device.
  bool _bridgesOn(int index) {
    final pieces = _pieces;
    if (pieces == null ||
        index < 0 ||
        _audioHoldsScore ||
        _adjacent(index, 1) >= pieces.scores.length) {
      return false;
    }
    if (GeneralSettings.shared.flip == FlipScores.off) return false;
    final here = pieces.documentAt(index);
    final next = pieces.documentAt(_adjacent(index, 1));
    if (here == null || here.pages.isEmpty) return false;
    if (next == null || next.pages.isEmpty) return false;
    // Every piece is read with the same display mode.
    final o = _opts;
    if (o.continuous || o.reflow) return false;
    // Ensemble spread: the facing page shows on another device.
    if (!o.twoUp) return Ensemble.shared.leadsSpread;
    return true;
  }

  /// The score view has the piece [dir] steps to ([_neighbour]): it is
  /// open and can show beside this one.
  bool _hasNeighbour(int dir) {
    final pieces = _pieces;
    final i = _pieceIndex;
    if (pieces == null || i < 0 || _audioHoldsScore) return false;
    if (GeneralSettings.shared.flip == FlipScores.off) return false;
    final document = pieces.documentAt(_adjacent(i, dir));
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
  /// view ran on into it, and its list stays where it is. [then] runs once
  /// it's open, which may take a while ([_openOnceReady]).
  void _openPiece(
    int index, {
    int page = 0,
    int direction = 0,
    bool swiped = false,
    bool controls = false,
    bool turn = false,
    bool half = false,
    bool scrolled = false,
    VoidCallback? then,
  }) {
    final pieces = _pieces;
    if (pieces == null || index < 0 || index >= pieces.scores.length) return;
    _awaited = null;
    _endPopTyping();
    if (_halfDone && pieces.documentAt(index) == null) {
      unawaited(
        _openOnceReady(
          index,
          () => _openPiece(
            index,
            page: page,
            direction: direction,
            controls: controls,
            turn: turn,
            half: half,
            then: then,
          ),
        ),
      );
      return;
    }
    pieces.focus(index);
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
    then?.call();
  }

  int get _page;

  /// The last [_openOnceReady]; null once the reader was told to go
  /// elsewhere, also to where it is.
  Object? _awaited;

  /// Runs [open], which goes to piece [index], once its PDF is open: until
  /// then there's no page for what's half done to stay over. Not when it
  /// won't open, or the reader went elsewhere meanwhile.
  Future<void> _openOnceReady(int index, VoidCallback open) async {
    final pieces = _pieces!;
    final (piece, page) = (_pieceIndex, _page);
    final now = _awaited = Object();
    await pieces.ensureAvailable(index);
    if (!mounted || _awaited != now) return;
    if (_pieces != pieces || (piece, page) != (_pieceIndex, _page)) return;
    if (pieces.documentAt(index) != null) open();
  }

  /// Opens the setlist's piece at [slot], from its start.
  void _pickPiece(int slot, {bool controls = false}) {
    final i = _pieces?.entries.indexWhere((entry) => entry.slot == slot) ?? -1;
    if (i < 0) return _openLeftOut(slot);
    _openPiece(i, direction: i > _pieceIndex ? 1 : -1, controls: controls);
  }

  /// The piece that comes next while the last page of this one shows
  /// ([last]: the last page showing, of [document]); null otherwise.
  ({String title, int slot})? _pieceComingUp(PdfDocument document, int last) {
    final pieces = _pieces;
    final here = _pieceIndex;
    if (pieces == null || here < 0 || last < document.pages.length - 1) {
      return null;
    }
    final next = _adjacent(here, 1);
    if (next >= pieces.entries.length) return null;
    final (:slot, :score) = pieces.entries[next];
    return (title: score.title, slot: slot);
  }

  /// Opens the setlist's piece at [slot] that [SetlistPieces] left out (its
  /// PDF is missing): a reader of its own, which says so.
  void _openLeftOut(int slot) {
    final setlist = _setlist;
    if (setlist == null || slot >= setlist.scoreIds.length) return;
    final score = Library.shared.tryById(setlist.scoreIds[slot]);
    if (score == null) return;
    replaceReader(
      context,
      score,
      setlist: setlist,
      setlistSlot: slot,
      continuing: true,
    );
  }

  /// The seek bar spans the setlist once every length is known,
  /// otherwise just this score.
  SeekPages? _setlistSeek(int page) {
    final pieces = _pieces;
    final here = _pieceIndex;
    if (pieces != null && here >= 0) _focusPieces();
    _seekLength = _readyLength;
    if (pieces == null || here < 0 || !pieces.ready) return null;
    final start = pieces.startOf(here);
    return SeekPages(
      count: pieces.pageCount,
      page: start + page,
      gridSections: () => [
        for (final (i, s) in pieces.scores.indexed)
          if (!pieces.failed(i)) (start: pieces.startOf(i), title: s.title),
      ],
      scoreAt: (i) => pieces.scores[pieces.locate(i).piece],
      pageAt: (i) {
        final at = pieces.locate(i);
        return (
          document: pieces.documentAt(at.piece),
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
