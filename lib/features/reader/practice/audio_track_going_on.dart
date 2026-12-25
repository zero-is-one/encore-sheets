part of 'audio_track.dart';

/// What comes when nothing more plays at the play head.
extension _AudioTrackGoingOn on AudioTrack {
  /// Nothing in [step] plays from the play head on: all of it is over or
  /// can't be played, and none is still loading.
  bool _isOver(AudioStep step) => step.voices.every(
    (v) => v.failed || (!v.loading && step.timeOf(v, v.length) <= position),
  );

  /// One still loading may turn out to go on past the end known so far.
  bool _mayBeLonger(AudioStep step) =>
      step.voices.any((v) => v.loading && v.length == Duration.zero);

  /// The loop has something to play: at least a second of it, or it would
  /// only stutter.
  bool get _loopPlays {
    if (!_voices.any((v) => v.failed)) return true;
    var plays = Duration.zero;
    for (final s in _steps) {
      var most = Duration.zero;
      for (final v in s.voices) {
        if (v.failed) continue;
        final (from, to) = (s.timeOf(v, Duration.zero), s.timeOf(v, v.length));
        if (v.loading && from < loopB! && s.end >= loopA!) return true;
        final heard =
            (to < loopB! ? to : loopB!) - (from > loopA! ? from : loopA!);
        if (heard > most) most = heard;
      }
      plays += most;
    }
    return plays >= AudioTrack.minLoop;
  }

  /// On from [step], with nothing more to play in it: into the next audio,
  /// round the loop, or stopping at the end. When the file [brokeOff] it
  /// stops where it is, and Play tries it again there.
  void _goOn(AudioStep step, {bool brokeOff = false}) {
    final next = _after(step);
    final leavesLoop =
        looping && position < loopB! && (next == null || next.at >= loopB!);
    if (next != null && !leavesLoop) {
      position = next.at;
      if (_pageAt(position) case final page? when turnPages) _turnTo(page);
      _reconcile();
    } else if (looping && _loopPlays) {
      return _round(Duration.zero);
    } else {
      final stays = looping || brokeOff || step.failed;
      pause();
      // The last position heard can be just short of the end.
      if (!stays) position = length;
    }
    _notify();
  }
}
