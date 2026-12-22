part of 'audio_track.dart';

/// The A–B loop, the playing settings and page cues.
extension AudioTrackLoopAndCues on AudioTrack {
  /// Sets A at the play head (dropping B if it's no longer after A).
  void setLoopA() => setLoopStart(position);

  /// Sets B at the play head, if it's after A.
  void setLoopB() => setLoopEnd(position);

  /// The Loop button: with no start, sets it at the play head; with a
  /// start only, sets the end there (or moves the start, if the play head
  /// isn't after it); with both, switches the loop on or off.
  void tapLoop() {
    if (hasLoopPoints) return setLoopOn(!loopOn);
    if (loopA case final a? when position > a) return setLoopB();
    setLoopA();
  }

  /// Puts the loop's start at [at] (dropping the end if it's no longer
  /// after it).
  void setLoopStart(Duration at) {
    final a = _clamp(at);
    loopA = a;
    if (loopB case final b? when b <= a) loopB = null;
    _changed();
  }

  /// Puts the loop's end at [at], if that's after the start (the track's
  /// own, when there's none yet). A new loop
  /// (both points set where they weren't) is switched on, so an earlier
  /// "off" can't silently keep it from playing.
  void setLoopEnd(Duration at) {
    final b = _clamp(at);
    if (b <= (loopA ?? Duration.zero)) return;
    final isNew = !hasLoopPoints;
    loopA ??= Duration.zero;
    loopB = b;
    if (isNew && !loopOn) return setLoopOn(true);
    _changed();
  }

  void clearLoop() {
    loopA = loopB = null;
    _changed();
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
  /// [turnPages] on, for a page with no cue yet, and not a turn made by
  /// following cues (Two pages may show an earlier page than the cue's).
  void addCue(int page) {
    if (!turnPages || !playing || _following) return;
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
