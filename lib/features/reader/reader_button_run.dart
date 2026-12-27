part of 'reader_screen.dart';

/// What an on-page button does in [ReaderScreen], once it's tapped (or run
/// by a pedal) and has waited its wait ([_WaitingButtons._runButton]).
extension _ActButtons on _ReaderScreenState {
  /// [reading] is the button whose note was open when [b] was tapped.
  void _actButton(PageButton b, {PageButton? reading}) {
    final l10n = context.l10n;
    final m = _practice.metronome;
    final track = _practice.track;
    final count = _pageCount;
    switch (b.action) {
      case ButtonAction.metronome:
        m.toggle();
      case ButtonAction.tempo:
        final (:bpm, :dotted) = buttonTempo(b, m);
        m.setTempo(bpm, dotted: dotted);
        if (!m.running) m.toggle();
        _showToast(
          m.unit == BeatUnit.quarter
              ? l10n.readerMetronomeBpm(m.bpm)
              : l10n.readerMetronomeTempo(m.unit.mark(m.bpm)),
        );
      case ButtonAction.pitch:
        _practice.playNote(_pitchOf(b));
      case ButtonAction.audio:
        _practice.toggleTrack();
      case ButtonAction.audioPause:
        _practice.pauseTrack();
      case ButtonAction.audioResume:
        if (!track.linked) return _showToast(l10n.marksNoAudio);
        track.play();
      case ButtonAction.audioFrom:
        if (!track.linked) return _showToast(l10n.marksNoAudio);
        track.seek(parseClock(b.value) ?? Duration.zero);
        if (!track.playing) track.play();
      case ButtonAction.audioPlayer:
        if (_askFirst(() => _actButton(b))) return;
        _practice.select(PracticeTool.audio);
        _update(
          () => _pop = _pop == ReaderPop.practice ? null : ReaderPop.practice,
        );
      case ButtonAction.autoscroll:
        _toggleScroll();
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
        if (!_sharedOnly(_score)) _update(() => _details = _score);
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
        unawaited(_openUrl(uri));
      case ButtonAction.file:
        unawaited(_openFile(b.value));
      case ButtonAction.note:
        // Run again while it's open (a pedal), it only closes.
        if (!identical(reading, b)) _openNote(b);
    }
  }

  Future<void> _openUrl(Uri uri) async {
    final failed = context.l10n.supportLinkFailed('$uri');
    try {
      if (await launchUrl(uri, mode: LaunchMode.externalApplication)) return;
    } on Object {
      // Said below.
    }
    if (mounted) _showToast(failed);
  }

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
    final score = scoreNamed(at);
    if (at == null || score == null) {
      return _showToast(context.l10n.marksNoScoreSet);
    }
    if (score.id == _current.id) return _jumpTo(at.page);
    final i = _setlist == null ? -1 : _pieces?.indexOf(score) ?? -1;
    if (i >= 0) {
      // Another piece of this setlist: with a Back pill, as a jump within
      // a score has.
      final from = (piece: _pieceIndex, page: _page);
      _openPiece(
        i,
        page: at.page,
        direction: i > _pieceIndex ? 1 : -1,
        then: () {
          if (_pieceIndex == i && from.piece != i) {
            _showBack(from.page, piece: from.piece);
          }
        },
      );
      return;
    }
    // Run by a pedal with another screen in front: that one stays.
    if (!_mayLeave) return;
    replaceReader(context, score, page: at.page, perform: _session.performing);
  }

  /// Opens a file in the app that handles it: the system's on a desktop,
  /// a choice of apps on a phone or tablet.
  Future<void> _openFile(String path) async {
    final l10n = context.l10n;
    final p = path.trim();
    if (p.isEmpty) return _showToast(l10n.marksNoFileSet);
    try {
      if (Platform.isAndroid || Platform.isIOS) {
        final file = p.startsWith('file://') ? Uri.parse(p).toFilePath() : p;
        await systemShare(
          ShareParams(files: [XFile(ButtonFiles.pathOf(file))]),
        );
      } else if (!await launchUrl(fileToLaunch(ButtonFiles.pathOf(p)))) {
        if (mounted) _showToast(l10n.marksFileCouldNotOpen);
      }
    } on Object {
      if (mounted) _showToast(l10n.marksFileCouldNotOpen);
    }
  }
}
