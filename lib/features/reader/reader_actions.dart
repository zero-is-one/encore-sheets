part of 'reader_screen.dart';

/// What the reader does for Tools menu items, key and pedal actions,
/// corner shortcuts, Escape and the setlist editor's result.
extension _Actions on _ReaderScreenState {
  /// Opens [t]. One that's locked asks for the passcode, or only says so
  /// when a [stray] touch may have asked for it.
  void _onTool(ReaderTool t, {bool stray = false}) {
    if (!t.available) return;
    if (_needPdf.contains(t) && _saidNoPdf()) return;
    if (t.locked) {
      return stray
          ? _sayLocked(t)
          : unawaited(_openTool(t.lock!, () => _onTool(t)));
    }
    _lastTool = t;
    _update(() => _pop = null);
    if (const {
          ReaderTool.rearrange,
          ReaderTool.share,
          ReaderTool.print,
        }.contains(t) &&
        _sharedOnly(_score)) {
      return;
    }
    switch (t) {
      case ReaderTool.annotate:
        _startAnnotating();
      case ReaderTool.find:
        _update(() => _finding = true);
      case ReaderTool.display:
        _update(() => _display = true);
      case ReaderTool.actionButtons:
        _openActionButtons();
      case ReaderTool.crop:
        // Its Undo would change the pages being cropped.
        hideToastAbout(pagesToast(pdfOwner(_current).id));
        _update(() {
          _crop = _cropDraft();
          _half = false;
          _controls = false;
        });
      case ReaderTool.rearrange:
        _rearrange(_current);
      case ReaderTool.share:
        _update(() => _toolCard = ToolCard.shareScore);
      case ReaderTool.print:
        unawaited(_print());
      case ReaderTool.piano:
        PianoController.shared.show();
      case ReaderTool.faceGestures:
        _update(() => _toolCard = ToolCard.faceGestures);
      case ReaderTool.logbook:
        unawaited(LogbookScreen.open(context));
      case ReaderTool.ensemble:
        _update(() => _toolCard = ToolCard.ensemble);
      case ReaderTool.backup:
        _update(() => _toolCard = ToolCard.backup);
      case ReaderTool.sync:
        _update(() => _toolCard = ToolCard.sync);
      case ReaderTool.trash:
        _update(() => _toolCard = ToolCard.trash);
      case ReaderTool.ai:
        _update(() => _toolCard = ToolCard.ai);
      case ReaderTool.present:
        _update(() => _toolCard = ToolCard.present);
    }
  }

  /// [t] is locked, and a person may not have asked for it: a stray touch,
  /// a pedal.
  void _sayLocked(ReaderTool t) {
    final l10n = context.l10n;
    _showToast(l10n.readerToolLocked(t.label(l10n)));
  }

  /// Shows Tools › Trash, asked for from elsewhere ([Trash.openAsked]).
  void _openTrash() {
    if (!_inFront) return _whenBackInFront(#trash, _openTrash);
    if (_cardOpen) _update(_closeCards);
    _onTool(ReaderTool.trash);
  }

  /// Asks how to print (which pages, with markings or clean; opened from
  /// a setlist, also this score or the whole setlist), then opens the system print
  /// dialog.
  Future<void> _print() async {
    final l10n = context.l10n;
    final score = _current;
    final setlist = widget.setlist;
    final choice = await askPrintChoice(
      context,
      score: score,
      openPages: _openPages,
      setlist: setlist,
    );
    if (choice == null || !mounted) return;
    try {
      await printScores(
        l10n: l10n,
        score: score,
        pages: choice.pages,
        setlist: choice.wholeSetlist ? setlist : null,
        markings: choice.markings,
        layers: choice.layers,
      );
    } on Object {
      if (mounted) _showToast(l10n.shareCouldNotPrint);
    }
  }

  /// Opens the setlist editor on [l] (null: a new one), with its Scores
  /// list down when [adding].
  Future<void> _editSetlist(Setlist? l, {bool adding = false}) async {
    // A score window doesn't edit the library.
    if (WindowMode.scoreWindow) return;
    final result = await SetlistEditorScreen.open(
      context,
      setlist: l,
      adding: adding,
    );
    if (!mounted) return;
    if (result == null) return _readEditedSetlist();
    switch (result.action) {
      case SetlistEditorAction.share:
        // The order as edited is read once the Share card shuts.
        _setlistEditedSlot ??= _pieceSlot;
        _shareSetlist(result.setlist);
      case SetlistEditorAction.play:
        final first = result.setlist.firstEntry;
        if (first == null) {
          return _showToast(context.l10n.readerAddScoreToPlay);
        }
        replaceReader(
          context,
          first.score,
          setlist: result.setlist,
          setlistSlot: first.slot,
          perform: result.perform,
        );
    }
  }

  /// Undo put pieces back in a setlist after the title dropdown shut. (While
  /// it's open it says so itself, once it shuts.)
  void _setlistPutBack() {
    if (!mounted ||
        _pop == ReaderPop.info ||
        SetlistDropdown.putBack.value?.id != widget.setlist?.id) {
      return;
    }
    _setlistEditedSlot ??= _pieceSlot;
    // A card is left to finish first.
    if (!_cardOpen) _readEditedSetlist();
  }

  /// The setlist being read was changed (its running order, from the title
  /// dropdown or the editor): a new reader reads it as saved now, on the
  /// same piece and page. Nothing to do if the order is unchanged, or the
  /// open piece is no longer in it. With another screen in front (the
  /// setlist editor), it waits: [replaceReader] would put the new reader in
  /// that screen's place and leave this one alive under it.
  void _readEditedSetlist() {
    if (!mounted || !_inFront) return;
    final slot = _setlistEditedSlot;
    _setlistEditedSlot = null;
    final was = widget.setlist;
    if (was == null) return;
    final now = Library.shared.setlistById(was.id);
    if (now == null || now.sameOrderAs(was)) return;
    final at =
        slot != null &&
            slot >= 0 &&
            slot < now.scoreIds.length &&
            now.scoreIds[slot] == _score.id
        ? slot
        : now.slotNear(_score.id, _pieceSlot);
    if (at < 0) return;
    replaceReader(
      context,
      _score,
      setlist: now,
      setlistSlot: at,
      page: _page,
      instant: true,
      controls: true,
    );
  }

  /// A touch on the page with an action of its own ([ReaderPrefs.gestures]).
  /// Marking up has its own ([ReaderPrefs.markupGestures]).
  void _onGesture(ReaderGesture g) {
    if (_annotating) {
      return switch (_prefs.markupGestures[g]) {
        MarkupAction.finish => _stopAnnotating(),
        MarkupAction.undo => _annotation.undo(),
        MarkupAction.redo => _annotation.redo(),
        MarkupAction.penOrEraser => _annotation.switchEraser(),
        null => null,
      };
    }
    if (_prefs.gestures[g] case final a?) _onAction(a);
  }

  /// Runs [a] (a key, a pedal, MIDI, a touch, a face gesture). A turn shuts
  /// the open popover: the music is what's wanted now.
  void _onAction(ReaderAction a) {
    if (_pendingTurn != null &&
        (a == ReaderAction.next || a == ReaderAction.previous)) {
      _waitingTurns.add(a == ReaderAction.next ? 1 : -1);
      return;
    }
    if (_pop != null && _turnActions.contains(a)) _closePop();
    if (_turnActions.contains(a)) _closeNote();
    _runAction(a);
  }

  void _runAction(ReaderAction a) => switch (a) {
    ReaderAction.next => _view.currentState?.step(1),
    ReaderAction.previous => _view.currentState?.step(-1),
    ReaderAction.controls => _setChrome(() => _controls = !_controls),
    ReaderAction.markup => _annotating ? _stopAnnotating() : _startAnnotating(),
    ReaderAction.audio => _practice.toggleTrack(),
    // Reflow's Scroll mode: the same pause and resume as a centre tap.
    ReaderAction.autoscroll =>
      _reflowScrolls ? _reflowPlayPause() : _toggleScroll(),
    ReaderAction.metronome => _practice.metronome.toggle(),
    ReaderAction.jumpOrTurn ||
    ReaderAction.nextLink ||
    ReaderAction.previousLink => _linkAction(a),
    ReaderAction.nextButton => _buttonStep(1),
    ReaderAction.previousButton => _buttonStep(-1),
    ReaderAction.pageTop => _view.currentState?.pageEdge(-1),
    ReaderAction.pageBottom => _view.currentState?.pageEdge(1),
    ReaderAction.scoreStart => _sequenceEdge(false),
    ReaderAction.scoreEnd => _sequenceEdge(true),
    ReaderAction.pieceStart => _goTo(0),
    ReaderAction.pieceEnd => _goTo(_endSpread(_pageCount)),
    ReaderAction.nextPiece => _pieceStart(1),
    ReaderAction.previousPiece => _pieceStart(-1),
    ReaderAction.nextScore => _stepScore(1),
    ReaderAction.previousScore => _stepScore(-1),
    ReaderAction.display => _showDisplay(),
    ReaderAction.faceGestures => _toggleFaceGestures(),
    ReaderAction.recordTake => unawaited(_recordTake()),
    _ when a.group == ReaderActionGroup.tabs => _tabAction(a),
    _ => _toolAction(a),
  };

  /// The Next and Previous score actions: the setlist's piece that way, or
  /// the library's score outside one, on its first page. Asked for
  /// outright, so "Flip between scores" doesn't matter.
  void _stepScore(int dir) {
    if (widget.setlist != null && _pieceSlot >= 0) {
      final i = _pieceToward(dir);
      if (i != null) _openPiece(i, direction: dir, controls: _controls);
      return;
    }
    if (_openInLibrary(dir, page: 0, perform: _session.performing)) return;
    final l10n = context.l10n;
    _showToast(
      dir > 0 ? l10n.readerLibraryEnd : l10n.readerLibraryStart,
      edge: true,
    );
  }

  /// The display options, unless something else has the page (performing,
  /// markup, a card, an editor).
  void _showDisplay() {
    if (_session.performing || _annotating || _cardOpen) return;
    if (_editor != null || _crop != null) return;
    _update(() {
      _pop = null;
      _display = true;
    });
  }

  /// Face gestures on or off, saying which (the reader action).
  Future<void> _toggleFaceGestures() async {
    final turner = FaceTurner.shared;
    final l10n = context.l10n;
    if (FaceSettings.shared.on) {
      turner.disable();
      return _showToast(l10n.faceToastOff);
    }
    if (!turner.supported) return _showToast(l10n.faceNeedsTablet);
    _showToast(l10n.faceToastOn);
    await turner.enable();
    if (!mounted) return;
    switch (turner.error) {
      case FaceSourceError.denied:
        _showToast(l10n.faceCameraDeniedTitle);
      case FaceSourceError.noCamera:
        _showToast(l10n.faceNoCamera);
      case FaceSourceError.failed || null:
    }
  }

  /// A MIDI message set to open score [id] arrived (Score details › MIDI).
  /// Not with another screen in front, nor once back from it: opening a
  /// score minutes later would only surprise.
  void _openFromMidi(int id) {
    if (!mounted || !_inFront || id == _current.id) return;
    final score = Library.shared.tryById(id);
    if (score == null) return;
    final l = widget.setlist;
    final inSetlist = l != null && l.scoreIds.contains(id);
    // A piece of this setlist: move on to it in place.
    final index = _pieces?.indexOf(score) ?? -1;
    if (inSetlist && index >= 0) {
      return _openPiece(index, direction: index > _pieceIndex ? 1 : -1);
    }
    replaceReader(
      context,
      score,
      setlist: inSetlist ? l : null,
      continuing: inSetlist,
      perform: _session.performing,
    );
  }

  void _onCorner(CornerAction a) => switch (a) {
    CornerAction.scores => _update(() {
      _controls = true;
      _pop = ReaderPop.scores;
    }),
    CornerAction.lastTool => _onTool(
      _lastTool ?? ReaderTool.display,
      stray: true,
    ),
    CornerAction.nothing => null,
  };

  /// Escape closes the top-most layer only, one per press: a popover, a
  /// note, then a card, Find in score, a jump being placed, the Buttons
  /// editor's menu, card or drawer, the Buttons or crop editor, markup, and
  /// last performance mode (saying so, like the touch unlock).
  void _escape() {
    if (_pop != null) return _closePop();
    if (_note != null) return _closeNote();
    if (_cardOpen || _display) {
      return _update(() {
        _display = false;
        _closeCards();
      });
    }
    if (_finding) {
      return _update(_closeFind);
    }
    if (_editor case final e?) {
      if (e.placing != Placing.nothing) return e.cancelByUser();
      if (e.spot != null || e.hasSelection || e.drawer != EditorDrawer.none) {
        return e.close();
      }
    }
    if (_crop != null) return _leaveCrop();
    if (_editor != null) return _update(_closeEditor);
    if (_annotating && _annotation.penManagerOpen) {
      return _annotation.closePenManager();
    }
    if (_annotating) return _stopAnnotating();
    if (_session.performing) _leavePerformance();
  }

  /// Leaves performance mode with the controls showing, and says so.
  void _leavePerformance() {
    _update(() {
      _session.performing = false;
      _controls = true;
    });
    _showToast(context.l10n.readerPerformanceOff);
  }

  /// Crop on this piece, starting on the page showing.
  CropDraft _cropDraft() {
    final m = _marks;
    return CropDraft(
      page: _page,
      saved: (p) =>
          (rect: m.crops[p] ?? CropDraft.initial, angle: m.angles[p] ?? 0),
      version: documentVersion(_score),
    );
  }

  /// The pages changed (an assistant, sync) since [c] was started: its
  /// boxes may be on other pages now, so they're not saved.
  bool _cropOutdated(CropDraft c) => c.version != documentVersion(_score);

  /// Moving on to another piece with Crop open, or Crop locking: the pages
  /// whose box or angle was changed here are saved, as their own score's.
  /// With All pages chosen, every page gets the box being edited.
  void _saveCropEdits(CropDraft c) {
    if (_cropOutdated(c)) return;
    if (c.scope == 1) {
      _saveCropToAll(c, _shownDocument?.pages.length ?? _score.pages);
      return _marks.changed();
    }
    final edited = c.edited;
    if (edited.isEmpty) return;
    for (final p in edited) {
      _saveCrop(_marks, p, c.boxes[p]!);
    }
    _marks.changed();
  }

  void _saveCropToAll(CropDraft c, int count) {
    final box = c.boxes[c.page]!;
    for (var p = 0; p < count; p++) {
      _saveCrop(_marks, p, box);
    }
  }

  void _saveCrop(ScoreMarks m, int p, CropBox b) {
    b.rect == const Rect.fromLTRB(0, 0, 1, 1)
        ? m.crops.remove(p)
        : m.crops[p] = b.rect;
    b.angle == 0 ? m.angles.remove(p) : m.angles[p] = b.angle;
  }

  /// Leaves Crop by Escape, or the action that opens it: what was
  /// changed is saved, as Done does, with Undo in the toast. Only Cancel
  /// leaves without saving.
  void _leaveCrop() {
    final c = _crop;
    if (c == null) return;
    final document = _shownDocument;
    if (document != null && (c.edited.isNotEmpty || c.scope != 0)) {
      unawaited(_applyCrop(c, document));
    } else {
      _cancelCrop();
    }
  }

  /// Crop's Cancel: shuts it, saving nothing.
  void _cancelCrop() {
    final c = _crop;
    if (c == null) return;
    _update(() => _crop = null);
    // Its bar and handles listen to it until the next build.
    WidgetsBinding.instance.addPostFrameCallback((_) => c.dispose());
  }

  /// Each page's printed area. Read from a copy of its own, as the reader may
  /// move on and close the one it shows; nothing if the pages were edited
  /// meanwhile.
  Future<Map<int, Rect>> _fitCrops() async {
    final score = _score;
    final version = documentVersion(score);
    final copy = await openScoreDocument(score);
    try {
      final fitted = {
        for (final (p, page) in copy.pages.indexed) p: ?await printedArea(page),
      };
      final now = Library.shared.tryById(score.id) ?? score;
      return documentVersion(now) == version ? fitted : const {};
    } finally {
      await copy.dispose();
    }
  }

  /// Crop Done: saves the box and angle of each page worked on, or the
  /// one being edited for all pages, or (Auto all) fits each page to its
  /// printed area. The toast's Undo puts back the crops from before.
  Future<void> _applyCrop(CropDraft c, PdfDocument document) async {
    if (_cropOutdated(c)) return _cancelCrop();
    final m = _marks;
    final crops = Map.of(m.crops), angles = Map.of(m.angles);
    void save(int p, CropBox b) => _saveCrop(m, p, b);
    final String done;

    switch (c.scope) {
      case 0:
        final pages = c.changed.toList()..sort();
        for (final p in pages) {
          save(p, c.boxes[p]!);
        }
        done = pages.length == 2
            ? context.l10n.readerCropSavedPages(pages[0] + 1, pages[1] + 1)
            : context.l10n.readerCropSavedPage(pages.first + 1);
      case 1:
        _saveCropToAll(c, document.pages.length);
        done = context.l10n.readerCropSavedAll;
      default:
        _showToast(context.l10n.readerCropFinding);
        final fitted = await _fitCrops();
        // Cancelled, or moved on to another piece, meanwhile.
        if (!mounted || !identical(_crop, c)) return;
        if (_cropOutdated(c)) return _cancelCrop();
        m.crops.addAll(fitted);
        done = context.l10n.readerCropAutoFitted;
    }
    m.changed();
    final score = _score;
    showUndoToast(context, done, () {
      // The pages changed since: those crops may be other pages'.
      final now = Library.shared.tryById(score.id) ?? score;
      if (c.version != documentVersion(now)) return;
      m.crops
        ..clear()
        ..addAll(crops);
      m.angles
        ..clear()
        ..addAll(angles);
      m.changed();
    });
    _update(() => _crop = null);
    c.dispose();
  }
}

/// Actions that move to another page (or place on it).
const _turnActions = {
  ReaderAction.next,
  ReaderAction.previous,
  ReaderAction.jumpOrTurn,
  ReaderAction.nextLink,
  ReaderAction.previousLink,
  ReaderAction.pageTop,
  ReaderAction.pageBottom,
  ReaderAction.scoreStart,
  ReaderAction.scoreEnd,
  ReaderAction.pieceStart,
  ReaderAction.pieceEnd,
  ReaderAction.nextPiece,
  ReaderAction.previousPiece,
  ReaderAction.nextScore,
  ReaderAction.previousScore,
};
