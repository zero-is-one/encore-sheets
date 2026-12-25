part of 'audio_track.dart';

/// The A–B loop, the playing settings and page cues.
extension AudioTrackLoopAndCues on AudioTrack {
  /// The Loop button: with no loop, makes one of the next ten seconds; else
  /// switches it on or off.
  void tapLoop() => hasLoopPoints ? setLoopOn(!loopOn) : loopFromHere();

  /// Loops the next ten seconds (near the end, the last ten).
  void loopFromHere() {
    if (!linked || length == Duration.zero) return;
    final latest = _clamp(length - AudioTrack.newLoop);
    final a = position > latest ? latest : position;
    makeLoop(a, a + AudioTrack.newLoop);
  }

  /// Loops from [a] to [b], at least a second, and switches the loop on.
  void makeLoop(Duration a, Duration b) {
    loopA = _clamp(
      a > length - AudioTrack.minLoop ? length - AudioTrack.minLoop : a,
    );
    loopB = _clamp(
      b < loopA! + AudioTrack.minLoop ? loopA! + AudioTrack.minLoop : b,
    );
    setLoopOn(true);
  }

  /// Moves the loop's start or end to [at], staying a second from the
  /// other. Nothing without a loop.
  void setLoopStart(Duration at) {
    if (!hasLoopPoints) return;
    final last = _clamp(loopB! - AudioTrack.minLoop);
    loopA = at > last ? last : _clamp(at);
    _times = 1;
    _changed();
  }

  void setLoopEnd(Duration at) {
    if (!hasLoopPoints) return;
    final first = _clamp(loopA! + AudioTrack.minLoop);
    final inside = looping && position >= loopA! && position < loopB!;
    loopB = at < first ? first : _clamp(at);
    _times = 1;
    // The play head never gets to an end that's behind it.
    if (inside && position >= loopB!) seek(loopA!);
    _changed();
  }

  void clearLoop() {
    loopA = loopB = null;
    _endRest();
    _times = 1;
    _changed();
  }

  /// Switches the loop on or off, keeping its points. On, the play head
  /// goes to it.
  void setLoopOn(bool on) {
    loopOn = on;
    _times = 1;
    _endRest();
    if (looping && (position < loopA! || position >= loopB!)) seek(loopA!);
    _changed();
  }

  /// The silence is over early: it plays on.
  void _endRest() {
    if (_restLeft == Duration.zero) return;
    _restLeft = Duration.zero;
    _startFromHere();
  }

  void _setTimes(int to) {
    _times = to;
    _retune();
  }

  void setRest(Duration value) {
    rest = value < Duration.zero
        ? Duration.zero
        : value > AudioTrack.maxRest
        ? AudioTrack.maxRest
        : value;
    _changed();
  }

  void setRamp(double value) {
    // Round to the step so repeated taps don't drift.
    final steps = (value / AudioTrack.speedStep).round();
    ramp = (steps * AudioTrack.speedStep).clamp(0, AudioTrack.maxRamp);
    _times = 1;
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
  /// Nor one made in the loop's rest, when the audio is nowhere.
  void addCue(int page) {
    if (!turnPages || !playing || _following || !linked) return;
    if (_restLeft > Duration.zero) return;
    if (cues.any((c) => c.page == page)) return;
    final lead = now.lead;
    final at = now.within(lead, position);
    if (at < Duration.zero) return;
    lead.cues
      ..add((page: page, at: at))
      ..sort((a, b) => a.at.compareTo(b.at));
    _changed();
  }

  /// Forgets every page turn learnt by the audio playing here.
  void clearCues() {
    if (linked) now.lead.cues.clear();
    _changed();
  }

  /// Turns to the page of a cue passed in [step] between [from] and [to].
  void _followCues(AudioStep step, Duration from, Duration to) {
    if (!turnPages || to <= from) return;
    final lead = step.lead;
    for (final c in [...lead.cues]) {
      final at = step.timeOf(lead, c.at);
      if (at > from && at <= to) _turnTo(c.page);
    }
  }

  void _turnTo(int page) {
    _following = true;
    try {
      onCue?.call(page);
    } finally {
      _following = false;
    }
  }

  /// The loop goes round: the play head is at A again, on A's page.
  void _backToA() {
    final page = _pageAt(loopA!);
    final turns = turnPages && page != null && page != _pageAt(position);
    position = loopA!;
    if (turns) _turnTo(page);
  }

  /// The page [t] is on: the last cue's at or before it. Before the first
  /// turn it learnt, the page that one turned from: the one before.
  int? _pageAt(Duration t) {
    final step = _stepAt(t);
    final cues = step.lead.cues;
    if (cues.isEmpty) return null;
    final at = step.within(step.lead, t);
    final cue = cues.where((c) => c.at <= at).lastOrNull;
    if (cue != null) return cue.page;
    return cues.first.page > 1 ? cues.first.page - 1 : null;
  }
}
