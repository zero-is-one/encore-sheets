part of 'reader_screen.dart';

/// Pieces of the open setlist whose PDFs were still downloading (a restore,
/// [PendingFiles]) as it opened, so [SetlistPieces] left them out: once
/// here, they take their places in the running order. In place, so the
/// page, marking up, audio and Perform go on as they were.
extension _Arrivals on _ReaderScreenState {
  void _filesArrived() {
    // Files come one after another: a few are taken in at a time.
    if (_pieces != null) _arrivals ??= _arrivalsSoon();
  }

  Timer _arrivalsSoon() =>
      Timer(const Duration(milliseconds: 500), _takeInArrived);

  void _takeInArrived() {
    _arrivals = null;
    if (!mounted) return;
    // The new order's pieces have those that arrived too.
    if (_editedOrder() != null && _mayReadOrder) return _readEditedSetlist();
    final (was, setlist) = (_pieces, _setlist);
    if (was == null || setlist == null) return;
    if (!was.lacksArrived(setlist)) return;
    if (_holdsPieces) {
      _arrivals = _arrivalsSoon();
      return;
    }
    final slot = _pieceSlot;
    _update(() {
      final now = _pieces = _openSetlist(setlist, slot: slot);
      _pieceIndex = _indexIn(now, slot: slot);
    });
    was.removeListener(_piecesOpened);
    // Not before this frame lets go of its documents.
    WidgetsBinding.instance.addPostFrameCallback((_) => was.dispose());
  }

  /// Something under way counts in the pieces as they are: a turn or a
  /// slide into one, the list scrolling, Find's matches, the page grid,
  /// the seek bar under a finger, or the Back pill to another piece.
  bool get _holdsPieces => _holdsOrder || _backPiece != null;

  /// [_holdsPieces], but for the Back pill, which a new running order
  /// takes away.
  bool get _holdsOrder =>
      _pendingTurn != null ||
      pageSliding.value ||
      (_view.currentState?.scrolling ?? false) ||
      _finding ||
      _grid != null ||
      _scrubbing;
}
