part of 'reader_screen.dart';

/// What the reader does for Tools menu items, key and pedal actions,
/// corner shortcuts, Escape and the setlist editor's result.
extension _Actions on _ReaderScreenState {
  /// Two-finger taps this close together are a double tap.
  static const _twoTapWindow = Duration(milliseconds: 350);

  void _onTool(ReaderTool t) {
    final l10n = context.l10n;
    if (t.locked) return _showToast(l10n.readerToolLocked(t.label(l10n)));
    _lastTool = t;
    _update(() => _pop = null);
    switch (t) {
      case ReaderTool.annotate:
        _startAnnotating();
      case ReaderTool.find:
        _update(() => _finding = true);
      case ReaderTool.links:
        _startAnnotating(AnnotationTool.link);
      case ReaderTool.display:
        _update(() => _display = true);
      case ReaderTool.buttons:
        _update(() {
          _editButtons = true;
          _controls = false;
        });
      case ReaderTool.crop:
        _update(() {
          _crop = CropDraft()
            ..rect = _marks.crops[_page] ?? CropDraft.initial
            ..angle = _marks.angles[_page] ?? 0;
          _controls = false;
        });
      case ReaderTool.rearrange:
        // An item has no PDF of its own: rearrange the book it's in.
        final score = _current.isItem
            ? Library.shared.parentOf(_current) ?? _current
            : _current;
        if (score.isItem) return;
        unawaited(PageEditorScreen.open(context, score: score));
      case ReaderTool.share:
        _update(() => _toolCard = ToolCard.shareScore);
      case ReaderTool.print:
        unawaited(_print());
      case ReaderTool.piano:
        PianoController.shared.show();
      case ReaderTool.cue:
        _practice.select(PracticeTool.track);
        _update(() => _pop = ReaderPop.practice);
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
      case ReaderTool.present:
        _update(() => _toolCard = ToolCard.present);
    }
  }

  /// Opens the system print dialog for this score, with its markings.
  Future<void> _print() async {
    final failed = context.l10n.shareCouldNotPrint;
    try {
      await printScore(_current);
    } on Object {
      if (mounted) _showToast(failed);
    }
  }

  Future<void> _editSetlist(Setlist? l) async {
    final result = await SetlistEditorScreen.open(context, setlist: l);
    if (result == null || !mounted) return;
    switch (result.action) {
      case SetlistEditorAction.share:
        _update(() {
          _sharing = result.setlist;
          _toolCard = ToolCard.shareSetlist;
        });
      case SetlistEditorAction.play:
        final scores = result.setlist.scores;
        if (scores.isEmpty) {
          return _showToast(context.l10n.readerAddScoreToPlay);
        }
        replaceReader(
          context,
          scores.first,
          setlist: result.setlist,
          perform: result.perform,
        );
    }
  }

  /// A tap with [fingers] fingers at once on the page: undo (two) or redo
  /// (three) while annotating, else what Settings › Gestures says. Two
  /// quick two-finger taps while annotating stop it, the first tap's undo
  /// put back.
  void _onFingerTap(int fingers) {
    if (_annotating) {
      final ink = _annotation.ink;
      if (fingers != 2) return ink?.redo();
      final now = DateTime.now();
      final last = _twoTapAt;
      if (last != null && now.difference(last) <= _twoTapWindow) {
        _twoTapAt = null;
        if (_twoTapUndid) ink?.redo();
        return _update(() => _annotating = false);
      }
      _twoTapAt = now;
      _twoTapUndid = ink?.canUndo ?? false;
      return ink?.undo();
    }
    switch (fingers == 2 ? _prefs.twoFingerTap : _prefs.threeFingerTap) {
      case FingerTapAction.markup:
        _startAnnotating();
      case FingerTapAction.controls:
        _onAction(ReaderAction.controls);
      case FingerTapAction.metronome:
        _practice.metronome.toggle();
      case FingerTapAction.autoscroll:
        _onAction(ReaderAction.autoscroll);
      case FingerTapAction.nothing:
    }
  }

  void _onAction(ReaderAction a) => switch (a) {
    ReaderAction.next => _view.currentState?.step(1),
    ReaderAction.previous => _view.currentState?.step(-1),
    ReaderAction.controls => _setChrome(() => _controls = !_controls),
    ReaderAction.markup =>
      _annotating ? _update(() => _annotating = false) : _startAnnotating(),
    ReaderAction.audio => _practice.toggleTrack(),
    // Reflow's Scroll mode: the same pause and resume as a centre tap.
    ReaderAction.autoscroll =>
      _reflowScrolls ? _reflowPlayPause() : _toggleScroll(),
  };

  /// A MIDI message set to open score [id] arrived (Score details › MIDI).
  void _openFromMidi(int id) {
    if (id == _current.id || !mounted) return;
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
    CornerAction.lastTool => _onTool(_lastTool ?? ReaderTool.display),
    CornerAction.nothing => null,
  };

  void _escape() => _update(() {
    _finding = false;
    _hit = null;
    _annotating = false;
    _display = false;
    _editButtons = false;
    _crop = null;
    _session.performing = false;
    _closeCards();
    _pop = null;
  });

  /// Crop Done: saves the box and angle for this page or all pages, or
  /// (Auto all) fits each page to its printed area.
  Future<void> _applyCrop(CropDraft c, PdfDocument document) async {
    final m = _marks;
    final full = c.rect == const Rect.fromLTRB(0, 0, 1, 1);
    switch (c.scope) {
      case 0:
        full ? m.crops.remove(_page) : m.crops[_page] = c.rect;
        c.angle == 0 ? m.angles.remove(_page) : m.angles[_page] = c.angle;
        _showToast(context.l10n.readerCropSavedPage(_page + 1));
      case 1:
        for (var p = 0; p < document.pages.length; p++) {
          full ? m.crops.remove(p) : m.crops[p] = c.rect;
          c.angle == 0 ? m.angles.remove(p) : m.angles[p] = c.angle;
        }
        _showToast(context.l10n.readerCropSavedAll);
      default:
        _showToast(context.l10n.readerCropFinding);
        for (final (p, page) in document.pages.indexed) {
          m.crops[p] = await contentBounds(page);
        }
        if (mounted) _showToast(context.l10n.readerCropAutoFitted);
    }
    m.changed();
    if (mounted) _update(() => _crop = null);
    c.dispose();
  }
}
