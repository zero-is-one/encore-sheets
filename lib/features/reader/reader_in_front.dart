part of 'reader_screen.dart';

/// Whether the reader is the screen in front, for what comes from outside
/// it: an Ensemble leader, MIDI, a file that has finished opening. With
/// another screen over it (the setlist editor, the Logbook, the other page
/// of a spread), [replaceReader] would put the new reader in that screen's
/// place, losing what was being done there, and leave this one alive
/// under it.
mixin _InFront on State<ReaderScreen> {
  bool get _inFront => ModalRoute.isCurrentOf(context) ?? true;

  /// What waits for the reader to be back in front, the last of each kind.
  final _onceBack = <Object, VoidCallback>{};

  /// Runs [run] once the reader is back in front, in place of an earlier
  /// [kind] still waiting. Only after [_inFront] said it isn't: having
  /// asked is what makes [didChangeDependencies] hear of it.
  void _whenBackInFront(Object kind, VoidCallback run) => _onceBack[kind] = run;

  /// Opens [score], just made (imported, or from an earlier version), once
  /// the reader is in front: another file's import may have opened over it
  /// meanwhile.
  void _openMade(Score score, {bool details = false}) {
    if (!mounted) return;
    if (!_inFront) {
      return _whenBackInFront(#made, () => _openMade(score, details: details));
    }
    replaceReader(context, score, details: details);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_onceBack.isEmpty || !_inFront) return;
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
