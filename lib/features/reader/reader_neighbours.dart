part of 'reader_screen.dart';

/// The setlist pieces either side of this one, as the page view shows
/// them beside this score's ends ([ScoreNeighbour]).
extension _Neighbours on _ReaderScreenState {
  Widget _pendingPage() {
    final index = _pendingTurn?.piece ?? _pieceIndex;
    final page = _pendingTurn?.page ?? _page;
    final score = index < 0 ? _current : _pieces!.scores[index];
    final bytes = page == 0 ? ScoreThumbnails.ready(score) : null;
    final shapes = _pieces?.shapesAt(index);
    final aspect = shapes != null && page >= 0 && page < shapes.length
        ? shapes[page]
        : letterAspect;
    return Center(
      child: AspectRatio(
        aspectRatio: aspect,
        child: ColoredBox(
          color: _opts.paper.blank,
          child: bytes == null
              ? const Center(
                  child: CircularProgressIndicator(color: EncoreColors.amber),
                )
              : Image.memory(bytes, fit: BoxFit.contain),
        ),
      ),
    );
  }

  /// The open piece [dir] steps from this one (+1 next, -1 previous), as
  /// the score view shows it beside this score's ends.
  ScoreNeighbour? _neighbour(int dir, int currentCount) {
    final pieces = _pieces;
    final i = _pieceIndex;
    if (pieces == null || i < 0) return null;
    if (dir < 0) {
      _focusPieces();
      _piecesSeen = _piecesShown();
    }
    // The scroll run resolves its own pages. In single-page mode only
    // an edge can show another piece. Further pages warm after layout.
    if (_scrollMode ||
        (!_twoUp &&
            !Ensemble.shared.leadsSpread &&
            (dir < 0 ? _page > 0 : _page < currentCount - 1))) {
      return null;
    }
    // Settings › Flip between scores › Off: the ends stay ends.
    if (GeneralSettings.shared.flip == FlipScores.off) return null;
    if (_audioHoldsScore || _opts.reflow) return null;
    final index = _adjacent(i, dir);
    final document = pieces.documentAt(index);
    if (document == null || document.pages.isEmpty) return null;
    final opts = _opts;
    final count = document.pages.length;
    final first = dir > 0 ? 0 : count - 1;
    return _pieceShown(
      index,
      document,
      first,
      // Its last page shares a spread with this score's first.
      bridge:
          dir < 0 &&
          opts.advance != PageAdvance.alternate &&
          first == count - 1 &&
          _bridgesOn(index),
      // Its spread starts on its last page, which shares a spread with the
      // first page of the piece after it, as it will once turned to: slid
      // in alone, the page would show twice the size, then shrink.
      onward: dir > 0 && first == count - 1 && _bridgesOn(index)
          ? _pieceShown(
              _adjacent(index, 1),
              pieces.documentAt(_adjacent(index, 1))!,
              0,
            )
          : null,
    );
  }

  List<ScoreNeighbour> _renderNeighbours(int dir, int pages) {
    final pieces = _pieces;
    if (pieces == null ||
        _pieceIndex < 0 ||
        _audioHoldsScore ||
        GeneralSettings.shared.flip == FlipScores.off ||
        _opts.reflow) {
      return const [];
    }
    final result = <ScoreNeighbour>[];
    var i = _pieceIndex;
    for (var total = 0; total < pages;) {
      i = _adjacent(i, dir);
      final doc = pieces.documentAt(i);
      if (doc == null || doc.pages.isEmpty) break;
      result.add(_pieceShown(i, doc, dir > 0 ? 0 : doc.pages.length - 1));
      total += doc.pages.length;
    }
    return result;
  }

  // The destination can be two entries away when a one-page piece
  // already occupies the right side of the current spread.
  ScoreNeighbour? _slidePiece(int dir) {
    final pieces = _pieces!;
    final dest = _destination(dir);
    if (dest == null || dest.piece == _pieceIndex) return null;
    final doc = pieces.documentAt(dest.piece);
    if (doc == null || dest.page < 0 || dest.page >= doc.pages.length) {
      return null;
    }
    final next = _adjacent(dest.piece, 1);
    return _pieceShown(
      dest.piece,
      doc,
      dest.page,
      onward: dest.page == doc.pages.length - 1 && _bridgesOn(dest.piece)
          ? _pieceShown(next, pieces.documentAt(next)!, 0)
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
    Size? size,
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
    size ??= MediaQuery.sizeOf(context);
    final zooms = marks.zoomsFor(landscape: size.width > size.height);
    final ink = ScoreInk.of(id);
    return ScoreNeighbour(
      document: document,
      first: first,
      twoUp: opts.twoUp && !opts.continuous,
      continuous: opts.continuous,
      layout: layout,
      paper: opts.paper,
      // Until it's measured its page shapes are guesses: not to be kept.
      geometryRevision: pagesMeasured(document)
          ? (marks, marks.revision)
          : null,
      zoom: zooms[first],
      // As this score's own pages show: its ink on the paper's tones, its
      // links and buttons.
      pageOverlay: (p) => Stack(
        fit: StackFit.expand,
        children: [
          PastedMusicLayer(
            marks: marks,
            document: document,
            page: p,
            paper: opts.paper.color,
          ),
          if (!Presenter.shared.hidesMarkings)
            InkLayer(ink: ink, page: p, tone: opts.paper.inkTone),
          _marksOfPiece(index, document, marks, p),
        ],
      ),
      pageCrop: (p) => (rect: marks.crops[p], angle: marks.angles[p] ?? 0),
      bridge: bridge,
      onward: onward,
      linesOf: (p) => _lines.of(document, p),
    );
  }
}

/// Scroll view through a setlist: the pieces around this one, as the
/// score view scrolls through them as one long score ([ScoreRun]).
extension _Run on _ReaderScreenState {
  /// The setlist for the score view to scroll through, or null where the
  /// pages don't scroll on into other pieces (paged, Reflow, outside a
  /// setlist, or Flip between scores set to Off). Pieces are made only
  /// as the list reaches them.
  ScoreRun? _scrollRun(int revision) {
    final pieces = _pieces;
    final i = _pieceIndex;
    if (pieces == null || i < 0) return null;
    final opts = _opts;
    if (_audioHoldsScore || !opts.continuous || opts.reflow) return null;
    if (GeneralSettings.shared.flip == FlipScores.off) return null;
    final size = MediaQuery.sizeOf(context);
    return ScoreRun(
      index: i,
      count: pieces.scores.length,
      pieceAt: (j) {
        final document = pieces.documentAt(j);
        if (document == null || document.pages.isEmpty) return null;
        // Still being measured: its pages show blank at their known size
        // till then, so nothing moves when it's done ([shapesAt]).
        if (pieces.shapesAt(j) != null) return null;
        return _pieceShown(j, document, 0, size: size);
      },
      shapesAt: (j) {
        final shapes = pieces.shapesAt(j);
        if (shapes == null) return null;
        final crops = ScoreMarks.of(pieces.scores[j].id).crops;
        return [for (final (p, a) in shapes.indexed) shownAspect(a, crops[p])];
      },
      passedOver: pieces.failed,
      onPending: pieces.prioritize,
      preview: (index, page) {
        final bytes = page == 0
            ? ScoreThumbnails.ready(pieces.scores[index])
            : null;
        return bytes == null
            ? const Center(
                child: SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              )
            : Image.memory(bytes, fit: BoxFit.contain);
      },
      onScrolledInto: (j, page) {
        if (revision == _pieceRevision) _scrolledInto(j, page);
      },
    );
  }

  /// The music scrolled on into setlist piece [index], at [page]: the
  /// reader moves on into it, as through a page, without the list moving.
  void _scrolledInto(int index, int page) {
    // Audio playing with "Stay on this score": no moving on.
    if (_audioHoldsScore) {
      return _showToast(context.l10n.audioStayingOnScore, edge: true);
    }
    _openPiece(
      index,
      page: page,
      direction: index > _pieceIndex ? 1 : -1,
      swiped: true,
      // The controls stay as they were, as through a score's own pages.
      controls: _controls,
      turn: true,
      scrolled: true,
    );
  }
}
