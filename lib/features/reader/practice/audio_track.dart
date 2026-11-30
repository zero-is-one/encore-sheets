import 'dart:async';

import 'package:just_audio/just_audio.dart';
import 'package:material_ui/material_ui.dart';

import 'audio/sound.dart';

/// Where a page starts in the linked track.
typedef PageCue = ({int page, Duration at});

/// The score's linked recording: transport, speed, pitch, an A–B loop and
/// page cues (where each page starts, recorded by turning pages while it
/// plays, then followed: playing past a cue turns to its page). With a
/// file linked ([path]) it plays through the audio player; otherwise (the
/// sample, and in tests) the play head moves on a timer.
class AudioTrack extends ChangeNotifier {
  AudioTrack({
    this.tick = const Duration(milliseconds: 100),
    bool sample = true,
  }) : name = sample ? sampleName : null,
       length = sample ? sampleLength : Duration.zero {
    if (sample) cues.addAll(sampleCues);
  }

  /// How often [position] advances while playing.
  final Duration tick;

  static const minSpeed = 0.5;
  static const maxSpeed = 1.5;
  static const speedStep = 0.05;
  static const minPitch = -6;
  static const maxPitch = 6;
  static const skipBy = Duration(seconds: 10);

  static const sampleName = 'Gould 1981';
  static const sampleLength = Duration(minutes: 3, seconds: 5);
  static const sampleCues = <PageCue>[
    (page: 1, at: Duration.zero),
    (page: 2, at: Duration(seconds: 48)),
    (page: 3, at: Duration(minutes: 1, seconds: 31)),
  ];

  /// The linked recording's name, or null when none is linked.
  String? name;

  /// The linked file, when it's a real recording.
  String? path;
  Duration length;

  bool playing = false;
  Duration position = Duration.zero;

  /// Playback rate, [minSpeed]–[maxSpeed].
  double speed = 1;

  /// Transposition in semitones, [minPitch]–[maxPitch].
  int pitch = 0;

  /// A–B loop: once both are set, playing past [loopB] jumps back to
  /// [loopA].
  Duration? loopA;
  Duration? loopB;

  /// Keep playing when another score opens.
  bool keepPlayingAcrossScores = false;

  /// Page turns are being recorded as cues ([addCue]).
  bool recordingCues = false;
  final List<PageCue> cues = [];

  /// Turns to a cue's page (1-based) as playing reaches it (set by the
  /// reader).
  ValueChanged<int>? onCue;

  /// Called after the link, cues or settings change, to save them.
  VoidCallback? onSaved;

  Timer? _timer;
  final _sound = Sound();
  StreamSubscription<Duration>? _positions;
  StreamSubscription<PlayerState>? _states;

  bool get linked => name != null;
  bool get looping => loopA != null && loopB != null;
  AudioPlayer? get _player => path == null ? null : _sound.player;

  /// Links the sample recording.
  void link() {
    name = sampleName;
    path = null;
    length = sampleLength;
    position = Duration.zero;
    cues
      ..clear()
      ..addAll(sampleCues);
    _changed();
  }

  /// Links the audio file at [file], named [title]. False if it can't be
  /// played.
  Future<bool> linkFile(String file, String title) async {
    pause();
    path = file;
    final p = _player;
    Duration? d;
    if (p != null) {
      try {
        d = await p.setFilePath(file);
      } on Object {
        path = null;
        return false;
      }
      _listen(p);
    }
    name = title;
    length = d ?? Duration.zero;
    position = Duration.zero;
    loopA = loopB = null;
    cues.clear();
    _changed();
    return true;
  }

  /// Restores a saved link without resetting its cues.
  Future<void> restore(String file, String title, Duration len) async {
    path = file;
    name = title;
    length = len;
    final p = _player;
    if (p == null) return;
    try {
      final d = await p.setFilePath(file);
      if (d != null) length = d;
      await p.setSpeed(speed);
      _listen(p);
    } on Object {
      // The file is gone: keep the link so it can be replaced.
    }
    notifyListeners();
  }

  void _listen(AudioPlayer p) {
    _positions?.cancel();
    _states?.cancel();
    _positions = p.positionStream.listen(_heard);
    _states = p.playerStateStream.listen((s) {
      if (s.processingState == ProcessingState.completed && playing) {
        playing = false;
        unawaited(p.pause());
        notifyListeners();
      }
    });
  }

  void unlink() {
    pause();
    name = null;
    path = null;
    position = Duration.zero;
    loopA = loopB = null;
    recordingCues = false;
    cues.clear();
    unawaited(_sound.stop());
    _changed();
  }

  void toggle() => playing ? pause() : play();

  void play() {
    if (!linked || playing) return;
    if (position >= length) position = looping ? loopA! : Duration.zero;
    playing = true;
    if (_player case final p?) {
      unawaited(p.seek(position).then((_) => p.play()));
    } else {
      _timer = Timer.periodic(tick, (_) => advance(tick));
    }
    notifyListeners();
  }

  void pause() {
    if (!playing) return;
    playing = false;
    _timer?.cancel();
    unawaited(_player?.pause());
    notifyListeners();
  }

  /// The player reached [at].
  void _heard(Duration at) {
    if (!playing) return;
    if (looping && at >= loopB!) {
      unawaited(_player?.seek(loopA));
      return;
    }
    _followCues(position, at);
    position = at;
    notifyListeners();
  }

  /// Moves the play head on by [elapsed] of real time (scaled by [speed]),
  /// wrapping from B to A while looping and stopping at the end.
  @visibleForTesting
  void advance(Duration elapsed) {
    var next = position + elapsed * speed;
    if (looping && position < loopB! && next >= loopB!) {
      next = loopA! + (next - loopB!);
    }
    _followCues(position, next);
    position = next;
    if (position >= length) {
      position = length;
      pause();
    }
    notifyListeners();
  }

  /// Turns to the page of a cue passed between [from] and [to].
  void _followCues(Duration from, Duration to) {
    if (recordingCues || to <= from) return;
    for (final c in cues) {
      if (c.at > from && c.at <= to) onCue?.call(c.page);
    }
  }

  void seek(Duration to) {
    position = _clamp(to);
    unawaited(_player?.seek(position));
    notifyListeners();
  }

  void skip(Duration delta) => seek(position + delta);

  void setSpeed(double value) {
    // Round to the step so repeated taps don't drift.
    final steps = (value / speedStep).round();
    speed = (steps * speedStep).clamp(minSpeed, maxSpeed);
    unawaited(_player?.setSpeed(speed));
    _changed();
  }

  void setPitch(int value) {
    pitch = value.clamp(minPitch, maxPitch);
    // Pitch shifting is up to the platform's player (Android and Apple).
    final p = _player;
    if (p != null) {
      p.setPitch(_semitones(pitch)).catchError((Object _) {});
    }
    _changed();
  }

  static double _semitones(int st) {
    var f = 1.0;
    for (var i = 0; i < st.abs(); i++) {
      f *= st > 0 ? 1.0594630943592953 : 1 / 1.0594630943592953;
    }
    return f;
  }

  /// Sets A at the play head (dropping B if it's no longer after A).
  void setLoopA() {
    loopA = position;
    if (loopB case final b? when b <= position) loopB = null;
    notifyListeners();
  }

  /// Sets B at the play head, if it's after A.
  void setLoopB() {
    if (loopA case final a? when position <= a) return;
    loopB = position;
    notifyListeners();
  }

  void clearLoop() {
    loopA = loopB = null;
    notifyListeners();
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

  void _changed() {
    onSaved?.call();
    notifyListeners();
  }

  Duration _clamp(Duration d) => d < Duration.zero
      ? Duration.zero
      : d > length
      ? length
      : d;

  @override
  void dispose() {
    _timer?.cancel();
    unawaited(_positions?.cancel());
    unawaited(_states?.cancel());
    unawaited(_sound.dispose());
    super.dispose();
  }
}
