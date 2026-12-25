part of 'reader_screen.dart';

/// All readers as one: the next is open before the last has closed.
const _awakeOwner = 'reader';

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
      MidiHub.shared.actions.listen(_onOutsideAction),
      MidiHub.shared.scoreRequests.listen(_openFromMidi),
      // Face gestures (Tools › Face gestures) run their reader actions.
      FaceTurner.shared.actions.listen(_onOutsideAction),
      PencilGestures.shared.made.listen(_onPencil),
    ];
    // A score window reads along but leaves the camera to the main window.
    if (!WindowMode.scoreWindow) FaceTurner.shared.attachReader();
  }

  /// Page turns are the other page's while this tablet shows that
  /// ([MirrorScreen]), and the players' while it's the remote control.
  void _onOutsideAction(ReaderAction a) {
    if ((MirrorScreen.showing || RemoteScreen.showing) &&
        _turnActions.contains(a)) {
      return;
    }
    _onAction(a);
  }

  /// The practice tools' turns (wired again for each setlist piece's).
  void _wirePractice() {
    _locked = _audioHoldsScore;
    _practice.addListener(_lockChanged);
    // Metronome autoturn: a step forward, like a pedal press.
    _practice.metronome.onAutoTurn = () => _view.currentState?.step(1);
    // A linked track with page cues turns the pages as it plays, under a
    // popover left open.
    _practice.track.onCue = (page) =>
        _goTo(page - 1, glide: true, keepPop: true);
    // The piano plays in this score's tuning.
    PianoController.shared.tuning = _practice;
  }

  /// Auto-lock off keeps the screen awake while reading; Show status bar
  /// keeps the system status bar over the reader.
  void _applySystemSettings() {
    final g = GeneralSettings.shared;
    KeepAwake.set(_awakeOwner, on: !g.autoLock);
    g.applySystemBars(reading: true);
  }

  void _stylusLifted() {
    final s = StylusPrefs.shared;
    if (!_byStylus || !s.returnOnLift) return;
    _stylusReturn?.cancel();
    _stylusReturn = Timer(Duration(seconds: s.returnDelay), () {
      // Not while a note is being typed.
      if (!mounted || !_annotating || _annotation.textEdit != null) return;
      if (!_makingTools) return _stopAnnotating();
      // The wait starts over once the stamp or pen is done.
      _stylusReturn = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!_makingTools) _stylusLifted();
      });
    });
  }

  /// A stamp is being made or the pens are open: ending markup would close
  /// them, and the unfinished stamp would be lost.
  bool get _makingTools =>
      stampMaker.value != null || _annotation.penManagerOpen;

  /// Markup ends, by hand or a moment after the stylus lifted.
  void _stopAnnotating() {
    _forgetStylus();
    _update(() => _annotating = false);
  }

  /// The stylus no longer decides when markup ends.
  void _forgetStylus() {
    _byStylus = false;
    _stylusReturn?.cancel();
  }

  /// A double-tap or squeeze of the Apple Pencil: what Settings › Stylus
  /// says, while marking up. Not with a card, a dialog or the stamp maker
  /// in front, nor halfway through a stroke.
  void _onPencil(PencilGesture g) {
    if (!mounted ||
        !_annotating ||
        _annotation.stylusDown ||
        _display ||
        _cardOpen ||
        stampMaker.value != null ||
        !(ModalRoute.of(context)?.isCurrent ?? true)) {
      return;
    }
    final a = g.resolve(
      StylusPrefs.shared.pencil[g],
      PencilGestures.shared.preferred[g],
    );
    if (a == null) return;
    _annotation.run(a);
    // The pencil is still in use: the wait before reading resumes starts
    // again, and not at all while the pens show.
    _stylusReturn?.cancel();
    if (!_annotation.penManagerOpen) _stylusLifted();
  }

  void _startAnnotating([AnnotationTool tool = AnnotationTool.pencil]) {
    // A score window shows the markings but doesn't edit them.
    if (WindowMode.scoreWindow) return;
    // The page is locked, for a pedal or a key too.
    if (_session.performing) return;
    // Crop, Buttons, Display or a card has the page.
    if (_crop != null || _editor != null || _display || _cardOpen) return;
    if (_saidNoPdf()) return;
    // Here by the stylus, a touch, a pedal or a key: those may be stray, so
    // it only says so. The top bar's pen asks for the passcode.
    if (Restrictions.shared.locksTool(LockedTool.annotate)) {
      return _showToast(context.l10n.readerAnnotationsLocked);
    }
    if (_cleanPage()) return;
    if (_askFirst(() => _startAnnotating(tool))) return;
    // Its Undo would change the pages being marked up.
    hideToastAbout(pagesToast(pdfOwner(_current).id));
    // The stylus touching the page says so after this ([_byStylus]).
    _forgetStylus();
    AnnotationSession.takeFirstPen();
    _annotation
      ..stylusDown = false
      ..choose(tool)
      ..startedAt = _ink.checkpoint();
    _update(() {
      _annotating = true;
      _controls = false;
      _pop = null;
    });
  }

  /// Whether a clean page is mirrored to an audience: markings, links and
  /// buttons are hidden here too, so there's no editing them. Says so.
  bool _cleanPage() {
    if (!Presenter.shared.hidesMarkings) return false;
    _showToast(context.l10n.presentCleanPageNoEditing);
    return true;
  }

  /// Presenting started, stopped or changed what it shows. A clean page ends
  /// marking up and editing: neither would show what it changes.
  void _presenterChanged() {
    if (!mounted) return;
    if ((_annotating || _editor != null) && _cleanPage()) {
      _forgetStylus();
      _annotating = false;
      _closeEditor();
    }
    _update(() {});
  }

  /// Another whole screen came over the pages, or went. The other page of a
  /// spread ([MirrorScreen]) is still playing from this score.
  void _coverChanged() {
    final covered = !_ticks.value.enabled && !MirrorScreen.showing;
    if (covered == _covered) return;
    if (covered) _logPractice(defer: true);
    _covered = covered;
    _practiceFrom = clock.now();
  }

  /// Adds the time since the last call to today's Logbook (only while the
  /// app is in front), with an open when [view].
  ///
  /// The app going to the back (or losing the focus) ends a stretch
  /// ([leaving]), and coming back starts the next: time away isn't practice.
  void _logPractice({
    bool view = false,
    bool defer = false,
    bool leaving = false,
  }) {
    final now = clock.now();
    // Another screen covers the pages (the Logbook, say).
    if (_covered && !view) {
      _practiceFrom = now;
      return;
    }
    final front =
        leaving ||
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
    final seconds = front ? now.difference(_practiceFrom).inSeconds : 0;
    _practiceFrom = now;
    // The Logbook is about the library's scores.
    if (SharedScores.has(_score)) return;
    final l = _setlist;
    final score = _score;
    void record() => PracticeLog.shared.record(
      scoreId: score.id,
      title: score.title,
      // The timer ends a stretch every half minute: a longer one means the
      // device slept.
      seconds: seconds.clamp(0, 60),
      view: view,
      setlistId: l?.id,
      setlistTitle: l?.name,
    );
    if (defer) {
      WidgetsBinding.instance.addPostFrameCallback((_) => record());
    } else {
      record();
    }
  }
}
