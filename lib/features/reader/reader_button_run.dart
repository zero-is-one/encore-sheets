part of 'reader_screen.dart';

/// What an on-page button does when tapped (or run by a pedal) in
/// [ReaderScreen].
extension _RunButtons on _ReaderScreenState {
  void _runButton(PageButton b) {
    final l10n = context.l10n;
    final m = _practice.metronome;
    final track = _practice.track;
    final count = _pageCount;
    final reading = _note?.button;
    _closeNote();
    switch (b.action) {
      case ButtonAction.metronome:
        m.toggle();
      case ButtonAction.tempo:
        m.setBpm(int.tryParse(b.value.trim()) ?? m.bpm);
        if (!m.running) m.toggle();
        _showToast(l10n.readerMetronomeBpm(m.bpm));
      case ButtonAction.pitch:
        // The value names the note: "A4", "F♯3" (A4 when it's blank).
        final note = b.value.trim().replaceAll('#', '♯');
        _practice.playNote(note.isEmpty ? 'A4' : note);
      case ButtonAction.audio:
        _practice.toggleTrack();
      case ButtonAction.audioPause:
        _practice.pauseTrack();
      case ButtonAction.audioResume:
        if (!track.linked) return _showToast(l10n.marksNoTrack);
        track.play();
      case ButtonAction.audioFrom:
        if (!track.linked) return _showToast(l10n.marksNoTrack);
        track.seek(parseClock(b.value) ?? Duration.zero);
        if (!track.playing) track.play();
      case ButtonAction.audioPlayer:
        _practice.select(PracticeTool.audio);
        _update(
          () => _pop = _pop == ReaderPop.practice ? null : ReaderPop.practice,
        );
      case ButtonAction.autoscroll:
        _reflowScrolls ? _reflowPlayPause() : _toggleScroll();
      case ButtonAction.page:
        final n = int.tryParse(b.value.trim());
        if (n == null) return _showToast(l10n.marksNoPageSet);
        _jumpTo((n - 1).clamp(0, count - 1));
      case ButtonAction.scoreStart:
        _sequenceEdge(false);
      case ButtonAction.scoreEnd:
        _sequenceEdge(true);
      case ButtonAction.pieceStart:
        _goTo(0);
      case ButtonAction.pieceEnd:
        _goTo(_endSpread(count));
      case ButtonAction.halfForward:
        _halfStep(1);
      case ButtonAction.halfBack:
        _halfStep(-1);
      case ButtonAction.nextPiece:
        _pieceStart(1);
      case ButtonAction.previousPiece:
        _pieceStart(-1);
      case ButtonAction.openScore:
        _openScoreAt(b.value);
      case ButtonAction.details:
        _update(() => _details = _score);
      case ButtonAction.midi:
        if (b.midi.isEmpty) return _showToast(l10n.marksMidiNothingToSend);
        if (MidiHub.shared.sendAll(b.midi) == 0) {
          _showToast(l10n.marksMidiNoDevice);
        }
      case ButtonAction.website:
        final v = b.value.trim();
        if (v.startsWith('file://')) return unawaited(_openFile(v));
        final uri = Uri.tryParse(v.contains('://') ? v : 'https://$v');
        if (v.isEmpty || uri == null) {
          return _showToast(l10n.readerNoWebAddress);
        }
        _openUrl(uri);
      case ButtonAction.file:
        unawaited(_openFile(b.value));
      case ButtonAction.note:
        // Run again while it's open (a pedal), it only closes.
        if (!identical(reading, b)) _openNote(b);
    }
  }

  void _openUrl(Uri uri) =>
      unawaited(launchUrl(uri, mode: LaunchMode.externalApplication));

  /// Half a page on or back: a half turn in Half page view, half a screen
  /// when the pages scroll, else a whole turn.
  void _halfStep(int dir) {
    final view = _view.currentState;
    if (_halfView) return _turn(dir, _pageCount);
    if (_scrollMode && view != null && view.scrollBy(dir * 0.5)) return;
    view?.step(dir);
  }

  /// A button's "open score": this setlist's piece moves on in place;
  /// another score opens in its place; this score just turns.
  void _openScoreAt(String value) {
    final at = parseScoreAt(value);
    final score = at == null ? null : Library.shared.tryById(at.id);
    if (at == null || score == null) {
      return _showToast(context.l10n.marksNoScoreSet);
    }
    if (score.id == _current.id) return _jumpTo(at.page);
    final i = widget.setlist == null ? -1 : _pieces?.indexOf(score) ?? -1;
    if (i >= 0) {
      // Another piece of this setlist: with a Back pill, as a jump within
      // a score has.
      final from = (piece: _pieceIndex, page: _page);
      _openPiece(i, page: at.page, direction: i > _pieceIndex ? 1 : -1);
      if (_pieceIndex == i && from.piece != i) {
        _showBack(from.page, piece: from.piece);
      }
      return;
    }
    replaceReader(context, score, page: at.page);
  }

  /// Opens a file in the app that handles it: the system's on a desktop,
  /// a choice of apps on a phone or tablet.
  Future<void> _openFile(String path) async {
    final l10n = context.l10n;
    final p = path.trim();
    if (p.isEmpty) return _showToast(l10n.marksNoFileSet);
    final uri = p.startsWith('file://') ? Uri.parse(p) : Uri.file(p);
    try {
      if (Platform.isAndroid || Platform.isIOS) {
        await SharePlus.instance.share(
          ShareParams(files: [XFile(uri.toFilePath())]),
        );
      } else if (!await launchUrl(uri)) {
        if (mounted) _showToast(l10n.marksFileCouldNotOpen);
      }
    } on Object {
      if (mounted) _showToast(l10n.marksFileCouldNotOpen);
    }
  }
}
