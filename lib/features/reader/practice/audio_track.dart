import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:material_ui/material_ui.dart';

import '../../../core/audio/audio_engine.dart';
import '../../../core/audio/file_player.dart';
import '../../../core/audio/system_pause.dart';
import 'audio_voice.dart';

export '../../../core/audio/system_pause.dart' show SystemPause;
export 'audio_voice.dart' show AudioStep, AudioVoice, PageCue;

part 'audio_track_cues.dart';
part 'audio_track_going_on.dart';
part 'audio_track_voices.dart';

/// The Audio tool's player: the score's ticked audio ([setVoices]), all at
/// once or one after another, on one time line with one play head. It has
/// transport, speed, pitch (semitones and cents), an A–B loop that can be
/// switched off without losing its points, rest and get faster between its
/// rounds, and page cues (where each page starts: learnt from the page
/// turns made while it plays, then followed, so playing past a cue turns to
/// its page). Each audio has a player of its own, kept in step here; the
/// play head is where they are. Audio without a file (the sample, and in
/// tests) moves it on a timer.
class AudioTrack extends ChangeNotifier {
  AudioTrack({
    this.tick = const Duration(milliseconds: 100),
    @visibleForTesting this.testPlayer,
    @visibleForTesting Stream<SystemPause>? testPauses,
    @visibleForTesting this.testMayPlay,
  }) : _pauses = testPauses ?? systemPauses() {
    AudioEngine.shared.onLost.add(outputLost);
  }

  /// Answers for the system in tests ([askToPlay]).
  final Future<bool> Function()? testMayPlay;

  /// Plays the files in tests, which have no audio plugin.
  final FilePlayer Function(String path)? testPlayer;

  final Stream<SystemPause> _pauses;

  /// Follows [_pauses], from the first rest on.
  StreamSubscription<SystemPause>? _system;

  /// Paused by a call while resting: it goes on after it.
  bool _goesOn = false;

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

  /// The shortest loop, and the one the Loop button makes.
  static const minLoop = Duration(seconds: 1);
  static const newLoop = Duration(seconds: 10);
  static const maxRest = Duration(seconds: 10);
  static const maxRamp = 0.2;

  static const sampleName = 'Gould 1981';
  static const sampleLength = Duration(minutes: 3, seconds: 5);
  static const sampleCues = <PageCue>[
    (page: 1, at: Duration.zero),
    (page: 2, at: Duration(seconds: 48)),
    (page: 3, at: Duration(minutes: 1, seconds: 31)),
  ];

  List<AudioVoice> _voices = const [];

  /// What plays, in turn: everything at once, or one audio each.
  List<AudioStep> get steps => _steps;
  List<AudioStep> _steps = const [];

  /// One after another, rather than together.
  bool get inOrder => _inOrder;
  bool _inOrder = false;

  Duration get length => _steps.lastOrNull?.end ?? Duration.zero;

  /// What's playing at the play head, or null when nothing is ticked.
  String? get name =>
      _steps.isEmpty ? null : [for (final v in now.voices) v.name].join(' + ');

  /// The step at the play head. There must be one.
  AudioStep get now => _stepAt(position);

  /// The audio whose file can't be played. [play] tries it again.
  List<AudioVoice> get failed => [
    for (final v in _voices)
      if (v.failed) v,
  ];

  bool playing = false;

  /// The system paused it (a call, headphones pulled out), not the user.
  /// After a call the player goes on by itself.
  bool get heldBySystem => _heldBySystem;
  bool _heldBySystem = false;

  Duration position = Duration.zero;

  /// Playback rate, [minSpeed]–[maxSpeed]. It never changes the pitch.
  double speed = 1;

  /// Transposition in semitones, [minPitch]–[maxPitch].
  int pitch = 0;

  /// Fine tuning in cents, [minCents]–[maxCents].
  int cents = 0;

  /// A–B loop: while [loopOn] and both are set, playing past [loopB] jumps
  /// back to [loopA]. Switching it off keeps the points.
  Duration? loopA;
  Duration? loopB;
  bool loopOn = true;

  /// The silence between two rounds of the loop.
  Duration rest = Duration.zero;

  /// How much faster each round of the loop is, up to full speed.
  double ramp = 0;

  /// Which round of the loop this is, from 1.
  int get times => _times;
  int _times = 1;

  /// What's left of the [rest], while resting.
  Duration get restLeft => _restLeft;
  Duration _restLeft = Duration.zero;

  /// Keep playing when another score opens.
  bool keepPlayingAcrossScores = false;

  /// While playing, page turns past the score's ends are held back so the
  /// score (or setlist piece) stays put.
  bool stayOnScore = false;

  /// Learn page turns made while playing as [cues], and follow them.
  bool turnPages = true;

  /// The learnt page turns of the audio followed at the play head.
  List<PageCue> get cues => _steps.isEmpty ? const [] : now.lead.cues;

  /// Turns to a cue's page (1-based) as playing reaches it (set by the
  /// reader).
  ValueChanged<int>? onCue;

  /// Called after the settings or cues change, to save them.
  VoidCallback? onSaved;

  /// Called with the length a file turned out to have.
  void Function(AudioVoice voice)? onLength;

  Timer? _timer;

  /// Fires between two ticks, when the next thing is due sooner.
  Timer? _aim;

  /// Counts the starts and stops, so a start overtaken by the next stops
  /// there.
  int _turn = 0;

  /// Asked to play, but the players are still seeking to where it starts.
  bool _starting = false;

  /// The system said it may play, since [play].
  bool _mayPlay = false;
  int _ticks = 0;
  bool _disposed = false;

  /// A cue is turning the page: that turn isn't learnt.
  bool _following = false;

  bool get linked => _steps.isNotEmpty;
  bool get hasLoopPoints => loopA != null && loopB != null;
  bool get looping => loopOn && hasLoopPoints;

  /// Speed, pitch or cents are away from normal.
  bool get adjusted => speed != 1 || pitch != 0 || cents != 0;

  /// The speed heard: each round of the loop a bit nearer full speed, with
  /// [ramp].
  double get heardSpeed => looping && ramp > 0 && speed < 1
      ? math.min(1, speed + ramp * (_times - 1))
      : speed;

  /// Which of the [steps] is at the play head, from 0.
  int get index => _steps.isEmpty ? 0 : _steps.indexOf(now);

  void toggle() => playing ? pause() : play();

  void play() {
    if (!linked || playing) return;
    for (final v in failed) {
      v.forgetFailure();
    }
    if (position >= length) position = looping ? loopA! : Duration.zero;
    playing = true;
    _heldBySystem = _goesOn = _mayPlay = false;
    _timer?.cancel();
    _timer = Timer.periodic(tick, (_) => _beat());
    _startFromHere();
    notifyListeners();
  }

  void pause() {
    // Held by the system, it mustn't go on by itself later.
    _heldBySystem = _goesOn = false;
    if (!playing) return;
    _halt();
    for (final v in _voices) {
      v.hush();
    }
    notifyListeners();
  }

  /// Moves the play head on by [elapsed] of real time (scaled by the
  /// speed), as when nothing with a file sounds.
  @visibleForTesting
  void advance(Duration elapsed) => _move(position + elapsed * heardSpeed);

  void seek(Duration to) {
    position = _clamp(to);
    _restLeft = Duration.zero;
    _startFromHere();
    notifyListeners();
  }

  /// Back to the loop's start while looping. Else to where this audio
  /// begins, or just after that the one before.
  void skipBack() {
    if (!linked) return;
    _setTimes(1);
    if (looping) return seek(loopA!);
    final i = index;
    final fresh = position - now.at < const Duration(seconds: 2);
    seek(_steps[fresh && i > 0 ? i - 1 : i].at);
  }

  /// On to the next audio, out of the loop. Nothing after the last.
  void skipNext() {
    if (index + 1 >= _steps.length) return;
    final to = _steps[index + 1].at;
    if (loopOn && hasLoopPoints) setLoopOn(false);
    seek(to);
  }

  void setSpeed(double value) {
    // Round to the step so repeated taps don't drift.
    final steps = (value / speedStep).round();
    speed = (steps * speedStep).clamp(minSpeed, maxSpeed);
    _times = 1;
    _changed();
  }

  void setPitch(int value) {
    pitch = value.clamp(minPitch, maxPitch);
    _changed();
  }

  void setCents(int value) {
    cents = value.clamp(minCents, maxCents);
    _changed();
  }

  /// Speed, pitch and cents back to normal.
  void resetAdjustments() {
    speed = 1;
    pitch = 0;
    cents = 0;
    _times = 1;
    _changed();
  }

  /// Hands the players the speed and pitch set on the fields, without
  /// saving them. What plays goes on.
  void applySettings() {
    _retune();
    notifyListeners();
  }

  void _retune() {
    final ratio = pitchFactor(pitch, cents);
    for (final v in _voices) {
      v.tune(heardSpeed, ratio);
    }
  }

  /// The frequency ratio for [semitones] plus [cents].
  static double pitchFactor(int semitones, int cents) =>
      math.pow(2, (semitones + cents / 100) / 12).toDouble();

  void _changed() {
    _retune();
    onSaved?.call();
    notifyListeners();
  }

  void _notify() => notifyListeners();

  /// Another window sounds now. It stays paused here, also when only the
  /// loop's rest or a start was going on: nothing takes the sound back
  /// unasked.
  @visibleForTesting
  void outputLost() {
    if (!playing || !_voices.any((v) => v.sounds)) return;
    _halt();
    for (final v in _voices) {
      v.hush();
    }
    _heldBySystem = true;
    _goesOn = false;
    notifyListeners();
  }

  Duration _clamp(Duration d) => d < Duration.zero
      ? Duration.zero
      : d > length
      ? length
      : d;

  @override
  void dispose() {
    _disposed = true;
    AudioEngine.shared.onLost.remove(outputLost);
    unawaited(_system?.cancel());
    _halt();
    for (final v in _voices) {
      v.dispose();
    }
    super.dispose();
  }
}
