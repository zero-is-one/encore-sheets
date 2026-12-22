part of 'reader_screen.dart';

/// Links and buttons on a neighbouring setlist piece's pages, where the
/// page view shows them beside this score: the two-page bridge, the next
/// piece's top in half-page turns, its first page under this one's last
/// when scrolling, the previous piece's last page above this one's
/// first. They show as on the piece's own pages, and tapping one moves on
/// into that piece, as a turn would, then follows the link or runs the
/// button there.
extension _PieceMarks on _ReaderScreenState {
  Widget _marksOfPiece(
    int index,
    PdfDocument document,
    ScoreMarks marks,
    int page,
  ) {
    void then(VoidCallback run) => _intoPiece(index, page, run);
    return Stack(
      fit: StackFit.expand,
      children: [
        if (!_annotating && _editor == null && _crop == null)
          PdfLinksLayer(
            document: document,
            page: page,
            onPage: (p) {
              if (p >= 0 && p < document.pages.length) then(() => _jumpTo(p));
            },
            onUrl: _openUrl,
          ),
        if (!Presenter.shared.hidesMarkings)
          PageMarksLayer(
            marks: marks,
            page: page,
            halfPage: false,
            night: _opts.paper == Paper.night,
            pageCount: document.pages.length,
            onJump: (l) => then(() => _jump(l)),
            onButton: (b) => then(() => _runButton(b)),
          ),
      ],
    );
  }

  /// Moves on into the neighbouring piece [index], to its [page] (0-based)
  /// that was tapped, then runs [run] there once its page view is built.
  void _intoPiece(int index, int page, VoidCallback run) {
    final dir = index > _pieceIndex ? 1 : -1;
    if (_adjacent(_pieceIndex, dir) != index || _audioHoldsScore) return;
    final from = _pieceIndex;
    _openPiece(
      index,
      page: page,
      direction: dir,
      turn: true,
      controls: _controls,
    );
    if (_pieceIndex == from) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _pieceIndex == index) run();
    });
  }
}
