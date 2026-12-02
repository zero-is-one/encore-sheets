part of 'reader_screen.dart';

/// Moving on through a setlist without leaving the reader: what opening a
/// new reader for the next piece used to do, done in place. This piece is
/// left as closing the reader leaves it (its page remembered, its reading
/// time logged, its practice tools closed); the next piece's marks, ink
/// and practice tools take over, and it's announced as an opened score
/// is. The session (Perform, auto-advance) and the controls carry on, and
/// the page view is a new one that starts still when a swipe has already
/// brought the page in.
extension _PieceSwitch on _ReaderScreenState {
  void _moveToPiece(
    int index, {
    required int page,
    required int direction,
    required bool swiped,
    required bool controls,
  }) {
    final pieces = _pieces;
    if (pieces == null || index < 0 || index >= pieces.scores.length) return;
    final next = pieces.scores[index];
    if (next.id == _current.id) return _goTo(page < 0 ? 0 : page);

    // Leave this piece.
    ReaderMemory.lastPage[_current.id] = _page;
    _logPractice();
    _marks.removeListener(_libraryChanged);
    _practice.dispose();
    _backTimer?.cancel();
    _crop?.dispose();

    _update(() {
      _current = next;
      _marks = ScoreMarks.of(next.id);
      _ink = ScoreInk.of(next.id);
      _annotation.ink = _ink;
      _practice = PracticeTools(scoreId: next.id, key: next.keySignature);
      // A new page view: the last one's zoom, swipe and reflow belong to
      // the last piece's pages.
      _view = GlobalKey<ScoreViewState>();
      _still = swiped;
      _page = page;
      _half = false;
      _direction = direction;
      _controls = controls;
      // What was open was about the last piece.
      _annotating = false;
      _pop = null;
      _display = false;
      _toolCard = null;
      _grid = null;
      _crop = null;
      _editButtons = false;
      _placing = false;
      _selectedButton = null;
      _finding = false;
      _hit = null;
      _text = null;
      _textRead = false;
      _backTo = null;
      _zonesFor = null;
    });
    _marks.addListener(_libraryChanged);
    _wirePractice();
    if (_session.scrolling) _restartPageTimer();

    // Arrive, as opening it would.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _current.id != next.id) return;
      MidiHub.shared.scoreOpened(next.id);
      final library = Library.shared..opened(next.id);
      if (widget.setlist case final l?) {
        library.play(l.id, setlistIndex(l, next) + 1);
      }
      _announceArrival();
      _logPractice(view: true);
    });
  }
}
