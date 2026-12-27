part of 'reader_screen.dart';

/// Moving on through a setlist without leaving the reader: what opening a
/// new reader for the next piece used to do, done in place. This piece is
/// left as closing the reader leaves it (its page remembered, its reading
/// time logged, its practice tools closed); the next piece's marks, ink
/// and practice tools take over (a running metronome goes on in them, and
/// a playing track set to Keep playing across scores), and
/// it's announced as an opened score is. The session (Perform,
/// auto-advance), the controls, marking up, Buttons, crop and the
/// Display card carry on, as through a score's own pages; the page view
/// takes the next piece's document as one more
/// stretch of the same strip, still when a swipe has already brought its
/// page in, so a swipe can run on from one piece into the next.
extension _PieceSwitch on _ReaderScreenState {
  void _moveToPiece(
    int index, {
    required int page,
    required int direction,
    required bool swiped,
    required bool controls,
    bool turn = false,
    bool half = false,
    bool scrolled = false,
  }) {
    final pieces = _pieces;
    if (pieces == null || index < 0 || index >= pieces.scores.length) return;
    final next = pieces.scores[index];
    final count = pieces.documentAt(index)?.pages.length;
    if (index == _pieceIndex) {
      if (!turn && page == 0) _alternateOffset = false;
      return _goTo(page < 0 ? 0 : page);
    }
    // Names and values being typed are this piece's. Crop goes on in the
    // next, saved below. Under a dialog too, which stays as it is.
    UnsavedWork.finishTyping(but: _cropSaver, covered: !_onTop);
    // A turn still waiting for a piece to open is overtaken by this move
    // (its own arrival has stopped waiting by now).
    if (!turn || _pendingTurn != null) {
      _pendingTurn = null;
      _waitingTurns.clear();
    }
    _view.currentState?.preparePieceChange(keepSlide: swiped);
    _cancelWait();

    // Leave this piece. A note being typed is done, and what's picked up
    // with Select was on its pages.
    _lastPages[_current.id] = _page;
    _logPractice(defer: true);
    _annotation.finishText(select: false);
    // Printed music cut and not pasted yet can't be pasted in another
    // piece (a paste is of this PDF's pages): the cut is put back rather
    // than the music lost.
    _annotation.takeBackCut();
    if (_annotation.selection != null ||
        _annotation.copied != null ||
        _annotation.inkPage != null ||
        _annotation.inkSelection.isNotEmpty) {
      _annotation.update(() {
        _annotation
          ..selection = null
          ..copied = null
          ..inkPage = null
          ..inkSelection = {};
      });
    }
    _marks.removeListener(_libraryChanged);
    // A metronome counting (and turning pages) keeps going in the next
    // piece, at that piece's own tempo.
    final ticking = _practice.metronome.running;
    // A track set to keep playing across scores plays on too, but its
    // page turns were this piece's: it no longer turns pages.
    _practice.removeListener(_lockChanged);
    if (_audioHoldsScore && !turn) _practice.track.pause();
    final playing = _practice.handOnPlaying();
    _practice.dispose();
    final from = _pieceIndex;
    final editing = _editor != null;
    final cropping = _crop;
    if (cropping != null) _saveCropEdits(cropping);
    final offsetChanges =
        turn &&
        _alternate &&
        (pieces.startOf(index) - pieces.startOf(from)).isOdd;

    _update(() {
      _alternateOffset =
          turn && _alternate && (_alternateOffset != offsetChanges);
      _current = next;
      _pieceIndex = index;
      _pieceRevision++;
      _marks = ScoreMarks.of(next.id);
      _ink.removeListener(_inkListener);
      _ink = ScoreInk.of(next.id)..addListener(_inkListener);
      _annotation.ink = _ink;
      // Marking up goes on in this piece: Discard changes goes back to
      // where it arrived.
      _annotation.startedAt = _ink.checkpoint();
      _practice = PracticeTools(
        scoreId: next.id,
        key: next.keySignature,
        carried: playing,
      );
      _still = swiped;
      _fromEnd = page < 0;
      _page = page < 0 && count != null
          // Back from the next piece: its last page, beside the next
          // piece's first when Alternate sides shares a spread.
          ? (direction < 0 && _alternate && _bridgesOn(index)
                ? count - 1
                : _lastSpread(count))
          // A turn keeps its page: spreads run on across pieces
          // ([_PageTurns._destination]).
          : _twoUp && page > 0 && !turn
          ? page - page % 2
          : page;
      // Back from the next piece's top: half-way through the last page,
      // where its split stops the turn, if it does.
      _half =
          half &&
          page < 0 &&
          _halvesWith(
            _opts,
            _aspectOf(pieces.documentAt(index), _marks, _page),
          ) &&
          (!_atSplits || _marks.stopsAt(_page));
      _direction = direction;
      _controls = controls;
      // Marking up, Buttons, crop and the Display card stay open,
      // as they do through a score's own pages; a popover too when the
      // move was a page turn (a pick or a seek shuts it, as a jump does).
      if (!turn && !_halfDone) _pop = null;
      if (editing) {
        _closeEditor();
        _editor = ActionButtonsEditor(_marks, metronome: _practice.metronome);
      }
      if (cropping != null) _crop = _cropDraft();
      // A card (page turns are off under one) or Find was about the last
      // piece.
      _toolCard = null;
      _grid = null;
      _linkRun.reset();
      _buttonCursor = -1;
      _note = null;
      if (!_entire) _hit = null;
      if (_backTo != null) _backPiece ??= from;
      _undoLanded = null;
      _undone = null;
      _zonesFor = null;
    });
    // The crop bar and handles still listen to it until this frame is built.
    if (cropping != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => cropping.dispose());
    }
    _marks.addListener(_libraryChanged);
    // Already counting: no count-in.
    if (ticking) _practice.metronome.toggle(withCountIn: false);
    _tab = ReaderTabs.shared.showing(
      next,
      setlist: _setlist,
      slot: _pieceSlot,
      page: _page,
    );
    _wirePractice();
    // Auto-advance goes on in this piece (it stopped ticking at the last
    // one's end). Scrolled on into it, it never stopped: started again it
    // would skip a beat.
    if (_session.scrolling && !scrolled) {
      _restartPageTimer();
      _startTicking();
    }
    // The switch already rebuilds the chrome. Show the title in that
    // frame and announce only the piece that actually landed.
    _pieceTimer?.cancel();
    _piecePill = true;

    // Arrive, as opening it would.
    final revision = _pieceRevision;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _pieceRevision != revision) return;
      _announceArrival(alreadyShown: true);
      MidiHub.shared.scoreOpened(next.id);
      _logPractice(view: true);
      // Saving the library rebuilds the whole reader: once, and not while
      // the page is still sliding in (or the next turn's slide stalls).
      // Turned on again before then, only the piece landed on counts.
      _whenPageStill(() {
        if (!mounted || _pieceRevision != revision) return;
        final library = Library.shared;
        library.batch(() {
          // A setlist's pieces don't become recent scores.
          library.opened(next.id, recent: _setlist == null);
          if (_setlist case final l?) {
            library.play(l.id, _pieceSlot + 1);
          } else {
            library.closeSetlist();
          }
        });
      });
    });
  }

  /// This piece's marks or ink were read again from storage (sync brought
  /// in another device's changes to them): on with those. Kept, the old ones would be saved
  /// over them by the next edit.
  void _takeInMarks() {
    if (!mounted) return;
    final marks = ScoreMarks.of(_current.id);
    final ink = ScoreInk.of(_current.id);
    if (identical(marks, _marks) && identical(ink, _ink)) return;
    _marks.removeListener(_libraryChanged);
    _ink.removeListener(_inkListener);
    ink.aspectOf ??= _ink.aspectOf;
    _update(() {
      _marks = marks;
      _ink = ink;
      _annotation.inkReplaced(ink);
      if (_editor != null) {
        _closeEditor();
        _editor = ActionButtonsEditor(marks, metronome: _practice.metronome);
      }
      _linkRun.reset();
      _buttonCursor = -1;
      _note = null;
      _zonesFor = null;
    });
    _marks.addListener(_libraryChanged);
    _ink.addListener(_inkListener);
  }

  /// Runs [run] once no page is sliding ([pageSliding]), or after a second
  /// at most, so it can't wait for ever.
  void _whenPageStill(VoidCallback run) {
    if (!pageSliding.value) return run();
    late final Timer fallback;
    void check() {
      if (pageSliding.value && fallback.isActive) return;
      pageSliding.removeListener(check);
      fallback.cancel();
      run();
    }

    fallback = Timer(const Duration(seconds: 1), check);
    pageSliding.addListener(check);
  }
}
