part of 'reader_screen.dart';

/// What the reader does with the system and the stylus: keeping the screen
/// awake, the status bar, starting and ending markup.
extension _System on _ReaderScreenState {
  /// Auto-lock off keeps the screen awake while reading; Show status bar
  /// keeps the system status bar over the reader.
  void _applySystemSettings() {
    final g = GeneralSettings.shared;
    unawaited(
      (g.autoLock ? WakelockPlus.disable() : WakelockPlus.enable()).catchError(
        (Object _) {},
      ),
    );
    unawaited(
      g.statusBar
          ? SystemChrome.setEnabledSystemUIMode(
              SystemUiMode.manual,
              overlays: [SystemUiOverlay.top],
            )
          : SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky),
    );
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
    if (Restrictions.shared.locks(Restriction.annotations)) {
      return _showToast('Annotations are locked by Restrictions');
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
      scoreId: widget.score.id,
      title: _score.title,
      // A reader left open for hours isn't all practice: cap each stretch.
      seconds: seconds.clamp(0, 600),
      view: view,
      setlistId: l?.id,
      setlistTitle: l?.name,
    );
  }
}
