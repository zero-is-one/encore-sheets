part of 'reader_screen.dart';

/// Running on-page buttons in [ReaderScreen], at once or after their wait.
/// The countdown goes on through this piece's page turns; moving to another
/// piece, opening the Buttons editor or closing the reader calls it off.
extension _WaitingButtons on _ReaderScreenState {
  /// A button tapped, or run by a pedal or key.
  void _runButton(PageButton b) {
    final reading = _note?.button;
    _closeNote();
    final before = _waiting.button;
    final length = waitLength(b, _practice.metronome);
    final tap = _waiting.tap(
      b,
      atOnce: _stops(b) || buttonHasNothing(b, _practice),
      length: length,
      onDone: () => _waited(b),
    );
    switch (tap) {
      case WaitTap.act:
        if (before != null && _waiting.button == null) _dropWaitToast();
        _actButton(b, reading: reading);
      case WaitTap.cancel:
        _showToast(context.l10n.marksWaitCancelled);
      case WaitTap.wait:
        // Ready, so its first click isn't late.
        if (b.action.worksWith(ButtonAction.metronome)) {
          unawaited(_practice.metronome.prepare());
        }
        final whole = length.step * length.count;
        const most = Duration(seconds: 3);
        _waitToast = _waitMessage(b);
        _showToast(_waitToast!, shown: whole < most ? whole : most);
    }
  }

  bool _stops(PageButton b) =>
      buttonStops(b, _practice, scrolling: _session.scrolling);

  /// [b]'s wait is up. It doesn't act if it went meanwhile, if something
  /// covers the reader, or if what it starts was started another way (it
  /// would stop it).
  void _waited(PageButton b) {
    if (!mounted ||
        !_marks.buttons.contains(b) ||
        _stops(b) ||
        !(ModalRoute.of(context)?.isCurrent ?? true)) {
      return;
    }
    _actButton(b);
  }

  void _cancelWait() {
    if (_waiting.button == null) return;
    _waiting.cancel();
    _dropWaitToast();
  }

  /// Takes back the message about a wait that was called off.
  void _dropWaitToast() {
    if (_toast == null || _toast != _waitToast) return;
    _toastTimer?.cancel();
    _update(() => _toast = null);
  }

  /// "♩ = 40 in 2 seconds · tap to cancel".
  String _waitMessage(PageButton b) {
    final l10n = context.l10n;
    final time = switch (b.waitUnit) {
      WaitUnit.seconds => l10n.marksWaitSeconds(b.wait),
      WaitUnit.bars => l10n.marksWaitBars(b.wait),
    };
    return switch (b.action) {
      ButtonAction.tempo => l10n.marksWaitTempo(_tempoOf(b), time),
      ButtonAction.pitch => l10n.marksWaitPitch(_pitchOf(b), time),
      ButtonAction.autoscroll => l10n.marksWaitAutoscroll(time),
      ButtonAction.midi => l10n.marksWaitMidi(time),
      ButtonAction.audio ||
      ButtonAction.audioResume ||
      ButtonAction.audioFrom => l10n.marksWaitTrack(time),
      _ => l10n.marksWaitMetronome(time),
    };
  }

  /// The tempo a tempo button sets: the metronome's own when it's blank.
  int _tempoOf(PageButton b) =>
      (int.tryParse(b.value.trim()) ?? _practice.metronome.bpm).clamp(
        Metronome.minBpm,
        Metronome.maxBpm,
      );

  /// The note a pitch button names: "A4", "F♯3" (A4 when it's blank).
  String _pitchOf(PageButton b) {
    final note = b.value.trim().replaceAll('#', '♯');
    return note.isEmpty ? 'A4' : note;
  }
}
