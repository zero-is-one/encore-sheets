part of 'audio_track.dart';

/// The A–B loop, the playing settings and page cues.
extension AudioTrackLoopAndCues on AudioTrack {
  /// Sets A at the play head (dropping B if it's no longer after A).
  void setLoopA() => setLoopStart(position);

  /// Sets B at the play head, if it's after A.
  void setLoopB() => setLoopEnd(position);

  /// Puts the loop's start at [at] (dropping the end if it's no longer
  /// after it).
  void setLoopStart(Duration at) {
    final a = _clamp(at);
    loopA = a;
    if (loopB case final b? when b <= a) loopB = null;
    _notify();
  }

  /// Puts the loop's end at [at], if that's after the start.
  void setLoopEnd(Duration at) {
    final b = _clamp(at);
    if (loopA case final a? when b <= a) return;
    loopA ??= Duration.zero;
    loopB = b;
    _notify();
  }

  void clearLoop() {
    loopA = loopB = null;
    _notify();
  }

  void setLoopOn(bool on) {
    loopOn = on;
    _changed();
  }

  void setKeepPlaying(bool on) {
    keepPlayingAcrossScores = on;
    _changed();
  }

  void setStayOnScore(bool on) {
    stayOnScore = on;
    _changed();
  }

  void setTurnPages(bool on) {
    turnPages = on;
    _changed();
  }

  /// Learns that [page] (1-based) starts at the play head. The reader
  /// calls this on each page turn; it only counts while playing with
  /// [turnPages] on, for a page with no cue yet (so turns made by
  /// following cues change nothing).
  void addCue(int page) {
    if (!turnPages || !playing) return;
    if (cues.any((c) => c.page == page)) return;
    cues
      ..add((page: page, at: position))
      ..sort((a, b) => a.at.compareTo(b.at));
    _changed();
  }

  /// Forgets every learnt page turn.
  void clearCues() {
    cues.clear();
    _changed();
  }
}
