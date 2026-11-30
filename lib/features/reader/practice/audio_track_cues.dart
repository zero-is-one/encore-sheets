part of 'audio_track.dart';

/// The A–B loop, carrying on across scores, and page cues.
extension AudioTrackLoopAndCues on AudioTrack {
  /// Sets A at the play head (dropping B if it's no longer after A).
  void setLoopA() {
    loopA = position;
    if (loopB case final b? when b <= position) loopB = null;
    _notify();
  }

  /// Sets B at the play head, if it's after A.
  void setLoopB() {
    if (loopA case final a? when position <= a) return;
    loopB = position;
    _notify();
  }

  void clearLoop() {
    loopA = loopB = null;
    _notify();
  }

  void setKeepPlaying(bool on) {
    keepPlayingAcrossScores = on;
    _changed();
  }

  /// Starts recording cues afresh (from [page], the one showing, at the
  /// play head), or stops.
  void toggleRecordingCues({int? page}) {
    recordingCues = !recordingCues;
    if (recordingCues) {
      cues.clear();
      if (page != null) _putCue(page);
    }
    _changed();
  }

  /// Records that [page] (1-based) starts at the play head. The reader
  /// calls this on each page turn; it does nothing unless [recordingCues].
  void addCue(int page) {
    if (!recordingCues) return;
    _putCue(page);
    _changed();
  }

  void removeCue(int page) {
    cues.removeWhere((c) => c.page == page);
    _changed();
  }

  void _putCue(int page) {
    cues
      ..removeWhere((c) => c.page == page)
      ..add((page: page, at: position))
      ..sort((a, b) => a.at.compareTo(b.at));
  }
}
