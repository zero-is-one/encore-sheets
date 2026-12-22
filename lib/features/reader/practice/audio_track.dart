import 'dart:async';
import 'dart:math' as math;

import 'package:just_audio/just_audio.dart';
import 'package:material_ui/material_ui.dart';

import 'audio/sound.dart';

part 'audio_track_cues.dart';

/// Where a page starts in the audio.
typedef PageCue = ({int page, Duration at});

/// The Audio tool's player: whichever track or take is loaded ([load]),
/// with transport, speed, pitch (semitones and cents), volume, an A–B
/// loop that can be switched off without losing its points, and page cues
/// (where each page starts: learnt from the page turns made while it
/// plays, then followed, so playing past a cue turns to its page). With a
/// file ([path]) it plays through the audio player; otherwise (the sample,
/// sample takes, and in tests) the play head moves on a timer.
class AudioTrack extends ChangeNotifier {
  AudioTrack({
    this.tick = const Duration(milliseconds: 100),
    bool sample = true,
    @visibleForTesting this.testPlayer,
  }) : name = sample ? sampleName : null,
       length = sample ? sampleLength : Duration.zero {
    if (sample) cues.addAll(sampleCues);
  }

  /// Plays the files in tests, which have no audio plugin.
  final AudioPlayer? testPlayer;

  /// How often [position] advances while playing.
  final Duration tick;

  static const minSpeed = 0.25;
  static const maxSpeed = 2.0;
  static const speedStep = 0.05;
  static const minPitch = -12;
  static const maxPitch = 12;
  static const minCents = -50;
  static const maxCents = 50;
  static const centsStep = 5;
  static const skipBy = Duration(seconds: 10);

  static const sampleName = 'Gould 1981';
  static const sampleLength = Duration(minutes: 3, seconds: 5);
  static const sampleCues = <PageCue>[
    (page: 1, at: Duration.zero),
    (page: 2, at: Duration(seconds: 48)),
    (page: 3, at: Duration(minutes: 1, seconds: 31)),
  ];

  /// What's loaded, or null when nothing is.
  String? name;

  /// The loaded file, when it's a real recording.
  String? path;

  /// The loaded file, when it can't be played: gone, damaged, or still on
  /// its way from a backup. [play] tries it again.
  String? get failedPath => _failedPath;
  String? _failedPath;
  Duration length;

  bool playing = false;

  /// The system paused it (a call, headphones pulled out), not the user.
  /// After a call the player goes on by itself.
  bool get heldBySystem => _heldBySystem;
  bool _heldBySystem = false;

  /// Asked to play, but the player is still seeking to where it starts.
  bool _starting = false;
  Duration position = Duration.zero;

  /// Playback rate, [minSpeed]–[maxSpeed]. It never changes the pitch.
  double speed = 1;

  /// Transposition in semitones, [minPitch]–[maxPitch].
  int pitch = 0;

  /// Fine tuning in cents, [minCents]–[maxCents].
  int cents = 0;

  /// Volume of the audio alone, 0–1.
  double volume = 1;

  /// A–B loop: while [loopOn] and both are set, playing past [loopB] jumps
  /// back to [loopA]. Switching it off keeps the points.
  Duration? loopA;
  Duration? loopB;
  bool loopOn = true;

  /// Keep playing when another score opens.
  bool keepPlayingAcrossScores = false;

  /// While playing, page turns past the score's ends are held back so the
  /// score (or setlist piece) stays put.
  bool stayOnScore = false;

  /// Learn page turns made while playing as [cues], and follow them.
  bool turnPages = true;
  final List<PageCue> cues = [];

  /// Turns to a cue's page (1-based) as playing reaches it (set by the
  /// reader).
  ValueChanged<int>? onCue;

  /// Called after the settings or cues change, to save them.
  VoidCallback? onSaved;

  Timer? _timer;
  final _sound = Sound();
  StreamSubscription<Duration>? _positions;
  StreamSubscription<PlayerState>? _states;

  bool get linked => name != null;
  bool get hasLoopPoints => loopA != null && loopB != null;
  bool get looping => loopOn && hasLoopPoints;
  AudioPlayer? get _player => path == null ? null : testPlayer ?? _sound.player;

  /// Speed, pitch or cents are away from normal.
  bool get adjusted => speed != 1 || pitch != 0 || cents != 0;

  /// Loads the sample recording.
  void link() => unawaited(
    load(title: sampleName, length: sampleLength, cues: sampleCues),
  );

  /// Loads [title] (the audio file at [file], or a timed stand-in without
  /// one) with its [cues], keeping the speed, pitch, volume and other
  /// settings. False if the file can't be played.
  /// Loading another track before this one is ready leaves it: false too.
  Future<bool> load({
    String? file,
    required String title,
    required Duration length,
    List<PageCue> cues = const [],
  }) async {
    pause();
    final turn = ++_loads;
    unawaited(_sound.stop());
    path = file;
    _failedPath = null;
    name = title;
    this.length = length;
    position = Duration.zero;
    loopA = loopB = null;
    this.cues
      ..clear()
      ..addAll(cues);
    notifyListeners();
    final p = _player;
    if (p == null) return true;
    try {
      final d = await p.setFilePath(file!);
      if (turn != _loads) return false;
      if (d != null) this.length = d;
      await p.setSpeed(speed);
      await p.setVolume(volume);
      if (turn != _loads) return false;
      _applyPitch();
      _listen(p);
    } on Object {
      // Interrupted by the next track's: that one's is the path now.
      if (turn != _loads) return false;
      // Play was tapped before it was known.
      pause();
      // The file is gone or unplayable: keep it listed so it can go.
      path = null;
      _failedPath = file;
      notifyListeners();
      return false;
    }
    notifyListeners();
    return true;
  }

  /// Loads the file that couldn't be played ([failedPath]) again, keeping
  /// the loop and the play head. False if it still can't be.
  Future<bool> retry() {
    final (a, b, at) = (loopA, loopB, position);
    final loading = load(
      file: _failedPath,
      title: name!,
      length: length,
      cues: [...cues],
    );
    loopA = a;
    loopB = b;
    position = at;
    return loading;
  }

  /// Counts the tracks loaded, so one overtaken by the next stops there.
  int _loads = 0;

  void _listen(AudioPlayer p) {
    _positions?.cancel();
    _states?.cancel();
    _positions = p.positionStream.listen(_heard);
    _states = p.playerStateStream.listen((s) {
      if (!_starting && p.playing != playing) return _follow(p);
      if (s.processingState == ProcessingState.completed && playing) {
        // A loop up to the very end: round again.
        if (looping) {
          _backToA();
          unawaited(_startAt(p, loopA!));
          return;
        }
        playing = false;
        // The last position heard can be just short of the end.
        position = length;
        unawaited(p.pause());
        notifyListeners();
      }
    });
  }

  /// The player stopped or went on without being asked: the system pauses
  /// it for a call or when headphones are pulled out, and plays it on after
  /// the call.
  void _follow(AudioPlayer p) {
    if (playing) {
      playing = false;
      _heldBySystem = true;
    } else if (_heldBySystem) {
      playing = true;
      _heldBySystem = false;
    } else {
      // Paused by the user while the system held it: it stays paused.
      unawaited(p.pause());
      return;
    }
    notifyListeners();
  }

  /// Plays from [at], unless it's paused again before it gets there.
  Future<void> _startAt(AudioPlayer p, Duration at) async {
    _starting = true;
    try {
      await p.seek(at);
      if (playing) unawaited(p.play());
    } finally {
      _starting = false;
    }
  }

  /// Unloads whatever is loaded.
  void unlink() {
    pause();
    _loads++;
    name = null;
    path = null;
    _failedPath = null;
    position = Duration.zero;
    loopA = loopB = null;
    cues.clear();
    unawaited(_sound.stop());
    notifyListeners();
  }

  void toggle() => playing ? pause() : play();

  void play() {
    if (!linked || playing) return;
    if (_failedPath != null) {
      unawaited(
        retry().then((loaded) {
          if (loaded) play();
        }),
      );
      return;
    }
    if (position >= length) position = looping ? loopA! : Duration.zero;
    playing = true;
    _heldBySystem = false;
    if (_player case final p?) {
      unawaited(_startAt(p, position));
    } else {
      _timer = Timer.periodic(tick, (_) => advance(tick));
    }
    notifyListeners();
  }

  void pause() {
    // Held by the system, it mustn't go on by itself later.
    _heldBySystem = false;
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
      _backToA();
      notifyListeners();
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
      _backToA();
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
    if (!turnPages || to <= from) return;
    for (final c in [...cues]) {
      if (c.at > from && c.at <= to) _turnTo(c.page);
    }
  }

  /// A cue is turning the page: that turn isn't learnt.
  bool _following = false;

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

  /// The page [at] is on: the last cue's at or before it. Before the first
  /// turn it learnt, the page that one turned from: the one before.
  int? _pageAt(Duration at) {
    if (cues.isEmpty) return null;
    final cue = cues.where((c) => c.at <= at).lastOrNull;
    if (cue != null) return cue.page;
    return cues.first.page > 1 ? cues.first.page - 1 : null;
  }

  void seek(Duration to) {
    position = _clamp(to);
    unawaited(_player?.seek(position));
    notifyListeners();
  }

  void skip(Duration delta) => seek(position + delta);

  /// Back to the loop's start while looping, else to the beginning.
  void skipBack() => seek(looping ? loopA! : Duration.zero);

  void setSpeed(double value) {
    // Round to the step so repeated taps don't drift.
    final steps = (value / speedStep).round();
    speed = (steps * speedStep).clamp(minSpeed, maxSpeed);
    unawaited(_player?.setSpeed(speed));
    _changed();
  }

  void setPitch(int value) {
    pitch = value.clamp(minPitch, maxPitch);
    _applyPitch();
    _changed();
  }

  void setCents(int value) {
    cents = value.clamp(minCents, maxCents);
    _applyPitch();
    _changed();
  }

  /// Speed, pitch and cents back to normal.
  void resetAdjustments() {
    speed = 1;
    pitch = 0;
    cents = 0;
    unawaited(_player?.setSpeed(speed));
    _applyPitch();
    _changed();
  }

  void setVolume(double value) {
    volume = value.clamp(0, 1);
    unawaited(_player?.setVolume(volume));
    _changed();
  }

  /// Hands the player the speed, volume and pitch set on the fields, without
  /// saving them. What plays goes on.
  void applySettings() {
    unawaited(_player?.setSpeed(speed));
    unawaited(_player?.setVolume(volume));
    _applyPitch();
    notifyListeners();
  }

  /// Pitch shifting is up to the platform's player (Android and Apple).
  void _applyPitch() {
    final p = _player;
    if (p == null) return;
    p.setPitch(pitchFactor(pitch, cents)).catchError((Object _) {});
  }

  /// The frequency ratio for [semitones] plus [cents].
  static double pitchFactor(int semitones, int cents) =>
      math.pow(2, (semitones + cents / 100) / 12).toDouble();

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
    _loads++;
    _timer?.cancel();
    unawaited(_positions?.cancel());
    unawaited(_states?.cancel());
    unawaited(_sound.dispose());
    super.dispose();
  }
}
