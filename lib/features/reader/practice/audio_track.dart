import 'dart:async';

import 'package:material_ui/material_ui.dart';

/// Where a page starts in the linked track.
typedef PageCue = ({int page, Duration at});

/// The score's linked recording: transport, speed, pitch, an A–B loop and
/// page cues (where each page starts, recorded by turning pages while it
/// plays). No audio yet: playing only advances [position] on a timer,
/// scaled by [speed].
class AudioTrack extends ChangeNotifier {
  AudioTrack({this.tick = const Duration(milliseconds: 100)});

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

  /// The linked recording, or null when none is linked.
  String? name = sampleName;
  Duration length = sampleLength;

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
  final List<PageCue> cues = [...sampleCues];

  Timer? _timer;

  bool get linked => name != null;
  bool get looping => loopA != null && loopB != null;

  /// Links the sample recording.
  void link() {
    name = sampleName;
    length = sampleLength;
    position = Duration.zero;
    cues
      ..clear()
      ..addAll(sampleCues);
    notifyListeners();
  }

  void unlink() {
    pause();
    name = null;
    position = Duration.zero;
    loopA = loopB = null;
    recordingCues = false;
    cues.clear();
    notifyListeners();
  }

  void toggle() => playing ? pause() : play();

  void play() {
    if (!linked || playing) return;
    if (position >= length) position = looping ? loopA! : Duration.zero;
    playing = true;
    _timer = Timer.periodic(tick, (_) => advance(tick));
    notifyListeners();
  }

  void pause() {
    if (!playing) return;
    playing = false;
    _timer?.cancel();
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
    position = next;
    if (position >= length) {
      position = length;
      pause();
    }
    notifyListeners();
  }

  void seek(Duration to) {
    position = _clamp(to);
    notifyListeners();
  }

  void skip(Duration delta) => seek(position + delta);

  void setSpeed(double value) {
    // Round to the step so repeated taps don't drift.
    final steps = (value / speedStep).round();
    speed = (steps * speedStep).clamp(minSpeed, maxSpeed);
    notifyListeners();
  }

  void setPitch(int value) {
    pitch = value.clamp(minPitch, maxPitch);
    notifyListeners();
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
    notifyListeners();
  }

  /// Starts recording cues afresh (from [page], the one showing, at the
  /// play head), or stops.
  void toggleRecordingCues({int? page}) {
    recordingCues = !recordingCues;
    if (recordingCues) {
      cues.clear();
      if (page != null) _putCue(page);
    }
    notifyListeners();
  }

  /// Records that [page] (1-based) starts at the play head. The reader
  /// calls this on each page turn; it does nothing unless [recordingCues].
  void addCue(int page) {
    if (!recordingCues) return;
    _putCue(page);
    notifyListeners();
  }

  void removeCue(int page) {
    cues.removeWhere((c) => c.page == page);
    notifyListeners();
  }

  void _putCue(int page) {
    cues
      ..removeWhere((c) => c.page == page)
      ..add((page: page, at: position))
      ..sort((a, b) => a.at.compareTo(b.at));
  }

  Duration _clamp(Duration d) => d < Duration.zero
      ? Duration.zero
      : d > length
      ? length
      : d;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}
