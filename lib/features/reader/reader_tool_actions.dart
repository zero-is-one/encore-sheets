part of 'reader_screen.dart';

/// The Open a tool and Tabs actions ([ReaderActionGroup]) of keys, pedals,
/// MIDI, touches and face gestures.
extension _ToolActions on _ReaderScreenState {
  /// Something else has the page: performing, markup, a card or an editor.
  /// The toolbar, with the tools and tabs, is out of reach then too.
  bool get _pageBusy =>
      _session.performing ||
      _annotating ||
      _cardOpen ||
      _editor != null ||
      _crop != null;

  /// The action whose card is open: its keys still work, to close it.
  ReaderAction? get _cardAction => switch (_toolCard) {
    ToolCard.shareScore => ReaderAction.openShare,
    ToolCard.present => ReaderAction.openPresent,
    ToolCard.ensemble => ReaderAction.openEnsemble,
    _ => null,
  };

  /// Opens [a]'s tool, or closes it if it's open.
  void _toolAction(ReaderAction a) {
    final tool = a.tool;
    final step = toolStep(
      open: _toolOpen(a),
      busy: _pageBusy,
      available: tool?.available ?? true,
      locked: tool?.locked ?? false,
    );
    switch (step) {
      case ToolStep.nothing:
        return;
      case ToolStep.close:
        return _closeTool(a);
      case ToolStep.locked:
        return _sayLocked(tool!);
      case ToolStep.open:
        if (_display) _update(() => _display = false);
        if (tool != null) return _onTool(tool);
        if (a.practiceTool case final p?) {
          _practice.select(p);
          return _openToolPop(ReaderPop.practice);
        }
        _openToolPop(ReaderPop.search);
    }
  }

  bool _toolOpen(ReaderAction a) => switch (a) {
    ReaderAction.openSearch => _pop == ReaderPop.search,
    ReaderAction.openFind => _finding,
    ReaderAction.openCrop => _crop != null,
    ReaderAction.openButtons => _editor != null,
    ReaderAction.openPiano => PianoController.shared.open,
    _ when a.practiceTool != null =>
      _pop == ReaderPop.practice && _practice.selected == a.practiceTool,
    _ => a == _cardAction,
  };

  void _closeTool(ReaderAction a) => switch (a) {
    ReaderAction.openFind => _update(_closeFind),
    // Like Escape: saves what was changed, with Undo.
    ReaderAction.openCrop => _leaveCrop(),
    ReaderAction.openButtons => _update(_closeEditor),
    ReaderAction.openPiano => PianoController.shared.close(),
    _ when _pop != null => _closePop(),
    _ => _update(() => _toolCard = null),
  };

  /// Opens [pop] under the toolbar, which shows for it and goes again with
  /// it ([_closePop]).
  void _openToolPop(ReaderPop pop) {
    if (_askFirst(() => _openToolPop(pop))) return;
    _setChrome(() {
      if (_pop == null) _popShowedControls = !_controls;
      _controls = true;
      _pop = pop;
    });
  }

  /// Shuts the open popover, and hides the controls if they only came for
  /// it. Asks first with edits in it not saved.
  void _closePop() {
    if (_askFirst(_closePop)) return;
    _setChrome(() {
      _pop = null;
      if (_popShowedControls) _controls = false;
      _popShowedControls = false;
    });
  }

  /// Starts recording a take, or stops and keeps it. It says so: the
  /// Practice button may be out of sight.
  Future<void> _recordTake() async {
    // It would go with the score when the session ends.
    if (_sharedOnly(_score) || !audioEditable) return;
    final l10n = context.l10n;
    final audio = _practice.audio;
    if (audio.startingRecording) return;
    final starting = audio.recording == null;
    final ok = await audio.toggleRecording();
    if (!mounted) return;
    _showToast(
      !starting
          ? l10n.readerTakeSaved(audio.takes.last.name)
          : ok
          ? l10n.readerRecording
          : l10n.practiceRecorderMicDenied,
    );
  }

  /// Next, previous, new and close tab, as the tab bar does them.
  void _tabAction(ReaderAction a) {
    if (_pageBusy || !_inFront) return;
    final tabs = ReaderTabs.shared;
    switch (a) {
      case ReaderAction.nextTab:
        _selectTab((tabs..dropDead()).beside(1));
      case ReaderAction.previousTab:
        _selectTab((tabs..dropDead()).beside(-1));
      case ReaderAction.newTab:
        _addTab();
      case ReaderAction.closeTab:
        _closeTab(tabs.active);
      default:
    }
  }

  /// Opens the Scores list, asked for from elsewhere
  /// ([ScoreBrowse.openAsked]).
  void _openScores() {
    if (!_inFront) return _whenBackInFront(#scores, _openScores);
    if (_annotating) _annotation.finishText();
    if (_session.performing) _leavePerformance();
    _update(() {
      if (_cardOpen) _closeCards();
      if (_editor != null) _closeEditor();
      _annotating = _display = false;
    });
    if (_crop != null) _leaveCrop();
    if (_pop != ReaderPop.scores) _openToolPop(ReaderPop.scores);
  }

  /// The practice tools pinned to the page, between the controls while they
  /// show. While performing, touches go through them: only turns count then.
  Widget _pinnedTools(
    PdfDocument document,
    EdgeInsets safe, {
    required bool aboveSeek,
  }) {
    final performing = _session.performing;
    return IgnorePointer(
      ignoring: performing,
      child: PinnedToolLayer(
        tools: _practice,
        notes: PinnedNotes(
          marks: _marks,
          page: _page,
          lastPage: _lastPageShown(document),
          setlist: _setlist,
          slot: _pieceSlot,
          next: _pieceComingUp(document, _lastPageShown(document)),
        ),
        insets: EdgeInsets.fromLTRB(
          12 + safe.left,
          safe.top + (_controls && !performing ? 62 + _tabsHeight : 12),
          12 + safe.right,
          safe.bottom + (aboveSeek && !performing ? 76 : 12),
        ),
        hidden: _pop == ReaderPop.practice ? _practice.selected : null,
        onOpen: (tool) {
          _practice.select(tool);
          _openToolPop(ReaderPop.practice);
        },
      ),
    );
  }
}
