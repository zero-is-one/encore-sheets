part of 'reader_screen.dart';

/// Whether the reader is the screen in front, for what comes from outside
/// it: an Ensemble leader, MIDI, a file that has finished opening. With
/// another screen over it (the setlist editor, the Logbook, the other page
/// of a spread), [replaceReader] would put the new reader in that screen's
/// place, losing what was being done there, and leave this one alive
/// under it. Something half done over the page ([UnsavedWork.unfinished])
/// counts as a screen.
mixin _InFront on State<ReaderScreen> {
  bool get _inFront => _onTop && !_halfDone;

  /// [_inFront], for what would take the reader away: what's being typed
  /// ends first, as that may be an edit to ask about.
  bool get _mayLeave {
    if (_onTop) UnsavedWork.endTyping();
    return _inFront;
  }

  /// No other screen is over the reader.
  bool get _onTop => ModalRoute.isCurrentOf(context) ?? true;

  bool get _halfDone => UnsavedWork.unfinished.value.isNotEmpty;

  /// Ends what's typed in the open popover, about to shut: that may make it
  /// something half done, which stays.
  void _endPopTyping() {
    if (_onTop) UnsavedWork.endTyping();
  }

  /// Asks about what's half done, which [then] would take away, and runs
  /// that once it may go. False when there's nothing to ask.
  bool _askFirst(VoidCallback then) {
    final asking = UnsavedWork.mayGo();
    if (asking == null) return false;
    unawaited(
      asking.then((go) {
        if (go && mounted) then();
      }),
    );
    return true;
  }

  /// What waits for the reader to be back in front, the last of each kind.
  final _onceBack = <Object, VoidCallback>{};

  /// Runs [run] once the reader is back in front, in place of an earlier
  /// [kind] still waiting. Only after [_inFront] or [_mayLeave] said it
  /// isn't: having asked is what makes [didChangeDependencies] hear of it.
  void _whenBackInFront(Object kind, VoidCallback run) => _onceBack[kind] = run;

  /// Opens [score], just made (imported, or from an earlier version), once
  /// the reader is in front: another file's import may have opened over it
  /// meanwhile.
  void _openMade(Score score, {bool details = false}) {
    if (!mounted) return;
    if (!_mayLeave) {
      return _whenBackInFront(#made, () => _openMade(score, details: details));
    }
    replaceReader(context, score, details: details);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_onceBack.isEmpty || !_inFront) return;
    _runWaiting();
  }

  @override
  void initState() {
    super.initState();
    UnsavedWork.unfinished.addListener(_halfDoneChanged);
  }

  @override
  void dispose() {
    UnsavedWork.unfinished.removeListener(_halfDoneChanged);
    super.dispose();
  }

  void _halfDoneChanged() {
    if (_onceBack.isNotEmpty && !_halfDone) _runWaiting();
  }

  void _runWaiting() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_inFront) return;
      final waiting = [..._onceBack.values];
      _onceBack.clear();
      for (final run in waiting) {
        // One of them opened another reader in this one's place.
        if (mounted && _inFront) run();
      }
    });
  }
}
