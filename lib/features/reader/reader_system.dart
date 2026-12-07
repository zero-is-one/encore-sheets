part of 'reader_screen.dart';

/// What the reader does with the system and the stylus: keeping the screen
/// awake, the status bar, hiding the controls, page turns from outside
/// the screen, starting and ending markup.
extension _System on _ReaderScreenState {
  /// Hides the controls a moment after opening (Settings › Auto-hide).
  /// While a finger is on the seek bar, it waits for another moment.
  void _hideLater() {
    _autoHide = Timer(const Duration(seconds: 5), () {
      if (!mounted) return;
      if (_scrubbing) return _hideLater();
      if (_prefs.autoHide &&
          _pop == null &&
          !_annotating &&
          !_display &&
          !_cardOpen) {
        _setChrome(() => _controls = false);
      }
    });
  }

  /// Turns that come from outside the screen: the metronome, a linked
  /// track's cues, MIDI and face gestures.
  void _listenForTurns() {
    _wirePractice();
    // MIDI: bound messages run reader actions; a score's trigger opens it.
    _midiSubs = [
      MidiHub.shared.actions.listen(_onAction),
      MidiHub.shared.scoreRequests.listen(_openFromMidi),
      // Face gestures (Settings › Page turning): the camera runs while open.
      (FaceTurner.shared..attach()).steps.listen(
        (s) => _onAction(
          s == FaceStep.next ? ReaderAction.next : ReaderAction.previous,
        ),
      ),
    ];
  }

  /// The practice tools' turns (wired again for each setlist piece's).
  void _wirePractice() {
    // Metronome autoturn: a step forward, like a pedal press.
    _practice.metronome.onAutoTurn = () => _view.currentState?.step(1);
    // A linked track with page cues turns the pages as it plays.
    _practice.track.onCue = (page) => _goTo(page - 1);
  }

  /// Auto-lock off keeps the screen awake while reading; Show status bar
  /// keeps the system status bar over the reader.
  void _applySystemSettings() {
    final g = GeneralSettings.shared;
    unawaited(
      (g.autoLock ? WakelockPlus.disable() : WakelockPlus.enable()).catchError(
        (Object _) {},
      ),
    );
    g.applySystemBars(reading: true);
  }

  void _stylusLifted() {
    final s = StylusPrefs.shared;
    if (!_byStylus || !s.returnOnLift) return;
    _stylusReturn?.cancel();
    _stylusReturn = Timer(Duration(seconds: s.returnDelay), () {
      if (mounted && _annotating) {
        _update(() {
          _annotating = false;
          _byStylus = false;
        });
      }
    });
  }

  void _startAnnotating([AnnotationTool tool = AnnotationTool.pencil]) {
    // A score window shows the markings but doesn't edit them.
    if (WindowMode.scoreWindow) return;
    if (Restrictions.shared.locks(Restriction.annotations)) {
      return _showToast(context.l10n.readerAnnotationsLocked);
    }
    _annotation
      ..choose(tool)
      ..startedAt = _ink.checkpoint();
    _update(() {
      _annotating = true;
      _controls = false;
      _pop = null;
    });
  }

  /// Adds the time since the last call to today's Logbook (only while the
  /// app is in front), with an open when [view].
  void _logPractice({bool view = false}) {
    final now = DateTime.now();
    final front =
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
    final seconds = front ? now.difference(_practiceFrom).inSeconds : 0;
    _practiceFrom = now;
    final l = widget.setlist;
    PracticeLog.shared.record(
      scoreId: _current.id,
      title: _score.title,
      // A reader left open for hours isn't all practice: cap each stretch.
      seconds: seconds.clamp(0, 600),
      view: view,
      setlistId: l?.id,
      setlistTitle: l?.name,
    );
  }

  /// Following a session: the leader turned a page or changed score.
  void _leaderMoved(EnsembleState st) {
    final e = Ensemble.shared;
    if (!mounted) return;
    // The leader's score here: by uid (the same on synced devices, and
    // telling apart two scores of one title); else by title, this one
    // first (a library that isn't synced, or a leader that sends no uid).
    final scores = Library.shared.scores;
    final match =
        (st.uid.isEmpty
            ? null
            : scores.where((s) => s.uid == st.uid).firstOrNull) ??
        (st.title == _score.title
            ? _score
            : scores.where((s) => s.title == st.title).firstOrNull);
    if (match?.id != _score.id) {
      if (!e.followsScores) return;
      if (match == null) {
        return _showToast(context.l10n.readerLeaderOn(st.title));
      }
      return replaceReader(context, match, continuing: true);
    }
    if (!e.followsPages) return;
    final target = e.spread && e.rightPage ? st.page + 1 : st.page;
    if (target != _page) _goTo(target.clamp(0, _score.pages - 1));
  }

  /// Leading a session: tells the followers where this reader is. With a
  /// second screen connected, it follows too (Tools › Present).
  /// Runs on every build, so it sends only when something it sends (or
  /// who it sends to) changed, and only after the frame: a turn's frame
  /// just shows the page.
  void _publishPage() {
    if (_publishQueued || _publishKey == _published) return;
    _publishQueued = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _publishQueued = false;
      if (!mounted) return;
      _published = _publishKey;
      _sendPage();
    });
  }

  Object get _publishKey => (
    _score.id,
    // A rename retitles a score window.
    _score.title,
    _page,
    _twoUp,
    _opts.paper,
    Ensemble.shared.role,
    Presenter.shared.screens.length,
  );

  void _sendPage() {
    WindowMode.onPage?.call(_score, _page);
    Ensemble.shared.publish((
      title: _score.title,
      uid: _score.uid,
      scoreId: _score.id,
      page: _page,
    ));
    if (Presenter.shared.screens.isNotEmpty && !Library.isMissing(_score)) {
      final path = Library.pathOf(_score);
      Presenter.shared.show(
        PresentPage(
          // The second screen opens the whole PDF: an item's pages start
          // part-way through its parent's.
          page: _page + (_score.isItem ? _score.from : 0),
          path: path,
          asset: path == null ? Library.assetOf(_score) : null,
          twoUp: _twoUp,
          paper: _opts.paper,
        ),
      );
    }
  }
}
