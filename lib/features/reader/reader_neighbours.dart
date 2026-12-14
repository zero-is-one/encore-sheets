part of 'reader_screen.dart';

/// The setlist pieces either side of this one, as the page view shows
/// them beside this score's ends ([ScoreNeighbour]).
extension _Neighbours on _ReaderScreenState {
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
    final first = across >= 0
        ? across
        : opts.continuous
        ? count - 1
        : _lastSpread(count, twoUp: opts.twoUp);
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
