import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/audio/audio_engine.dart';
import '../../../core/audio/file_player.dart';

/// Where a page starts in the audio.
typedef PageCue = ({int page, Duration at});

/// One audio in the player: its file, with a player of its own so several
/// can sound at once. Without a file (the sample, and in tests) it's silent
/// and only takes up its time.
class AudioVoice {
  AudioVoice({
    required this.key,
    required this.name,
    this.path,
    this.length = Duration.zero,
    this.start = Duration.zero,
    this.volume = 1,
    List<PageCue>? cues,
  }) : cues = cues ?? [];

  /// Tells it from the others, as the score lists it.
  String key;
  String name;
  final String? path;

  /// Zero until it's known.
  Duration length;

  /// Where it begins beside what it was recorded along with. Below zero
  /// when the recording was running first.
  Duration start;

  /// 0–1.
  double volume;

  /// Its learnt page turns, in its own time.
  List<PageCue> cues;

  FilePlayer? _player;
  StreamSubscription<void>? _states;
  Future<bool>? _loading;
  Future<void>? _soon;
  Timer? _nudge;
  bool _disposed = false;

  /// Its file is being loaded.
  bool loading = false;

  /// The file can't be played: gone, damaged, or still on its way from a
  /// backup.
  bool failed = false;

  /// Asked to sound. The system can still have paused it.
  bool wanted = false;

  /// On its way to sounding: loading or seeking.
  bool joining = false;

  /// Playback rate and pitch ratio, as the track sets them ([tune]).
  double _speed = 1;
  double _pitch = 1;

  /// Has a player to sound with.
  bool get sounds => _player != null && !failed;

  /// Can sound right away.
  bool get ready => sounds && !loading;

  /// It's the player's own word: true from the moment it's asked to play.
  bool get playing => _player?.playing ?? false;
  bool get completed => _player?.completed ?? false;

  /// Sounding, so its [position] says where the music is.
  bool get leads => wanted && !joining && playing && !completed;
  Duration get position => _player?.position ?? Duration.zero;

  /// Gives it its player: [make] in tests, which have no audio plugin.
  /// [onState] is told of every change the player reports.
  void open({
    required void Function() onState,
    FilePlayer Function(String path)? make,
  }) {
    if (path case final file?) {
      _player =
          make?.call(file) ??
          (AudioEngine.available ? EngineFilePlayer() : null);
      _onState = onState;
    }
  }

  late void Function() _onState;
  void Function(Duration length)? _onLength;

  /// Loads the file, once. False if it can't be played. [onLength] is told
  /// how long it turned out to be.
  Future<bool> load(void Function(Duration length) onLength) =>
      _loading ??= _load(onLength);

  /// Its loading, waited for only a moment: one that takes longer joins the
  /// others later.
  Future<void> get soon => _soon ??=
      _loading?.timeout(const Duration(seconds: 1), onTimeout: () => false) ??
      Future.value();

  Future<bool> _load(void Function(Duration length) onLength) async {
    final p = _player;
    if (p == null) return !failed;
    loading = true;
    _onLength = onLength;
    try {
      final d = await p
          .load(path!, known: length > Duration.zero ? length : null)
          .timeout(const Duration(minutes: 1));
      if (_disposed) return false;
      // Without a length it can't be laid out.
      if (d <= Duration.zero) throw Exception('$path has no length');
      p
        ..setSpeed(_speed)
        ..setVolume(volume)
        ..setPitch(_pitch);
      unawaited(_states?.cancel());
      _states = p.changes.listen((_) => _told());
      onLength(d);
      return true;
    } on Object catch (e) {
      if (_disposed) return false;
      debugPrint('Audio: $e');
      failed = true;
      wanted = false;
      return false;
    } finally {
      loading = false;
    }
  }

  /// The player reports a change.
  void _told() {
    if (failed || loading) return;
    if (wanted && (_player?.broken ?? false)) {
      debugPrint('Audio: $path broke off');
      hush();
      failed = true;
    }
    // Opened only now, it can be longer or shorter than it said.
    if (_player?.length case final d? when d > Duration.zero) {
      _onLength?.call(d);
    }
    _onState();
  }

  /// Tries a file that couldn't be played again at the next [load].
  void forgetFailure() {
    failed = false;
    _loading = _soon = null;
  }

  /// Stands ready at [at], paused.
  void cue(Duration at) => _player
    ?..pause()
    ..seek(at);

  /// Jumps to [at], playing on.
  void jump(Duration at) => _player?.seek(at);

  void play() {
    wanted = true;
    _player?.play();
  }

  void hush() {
    wanted = joining = false;
    _endNudge();
    _player?.pause();
  }

  void tune(double speed, double pitch) {
    if (speed != _speed) {
      _speed = speed;
      _nudge?.cancel();
      _player?.setSpeed(speed);
    }
    if (pitch != _pitch) {
      _pitch = pitch;
      _player?.setPitch(pitch);
    }
  }

  void setVolume(double to) {
    if (to == volume) return;
    volume = to;
    _player?.setVolume(to);
  }

  /// Plays a touch faster or slower until it has caught up [behind] (or, if
  /// that's negative, been caught up with).
  void catchUp(Duration behind) {
    const by = 0.05;
    _nudge?.cancel();
    final rate = _speed * (behind.isNegative ? 1 - by : 1 + by);
    _player?.setSpeed(rate);
    _nudge = Timer(behind.abs() * (1 / (_speed * by)), _endNudge);
  }

  void _endNudge() {
    if (_nudge == null) return;
    _nudge!.cancel();
    _nudge = null;
    _player?.setSpeed(_speed);
  }

  void dispose() {
    _disposed = true;
    wanted = false;
    _nudge?.cancel();
    unawaited(_states?.cancel());
    unawaited(_player?.dispose());
  }
}

/// What plays at one time: every audio at once, or one of several that
/// follow each other. It begins [at] on the player's time line.
class AudioStep {
  AudioStep(this.at, this.voices) {
    final starts = [for (final v in voices) v.start]..sort();
    // Lined up with what they were recorded along with. That not playing,
    // the first begins at once.
    _base = starts.first > Duration.zero || starts.last < Duration.zero
        ? starts.first
        : Duration.zero;
    for (final v in voices) {
      final to = startOf(v) + v.length;
      if (to > length) length = to;
    }
  }

  final Duration at;
  final List<AudioVoice> voices;
  late final Duration _base;
  Duration length = Duration.zero;

  Duration get end => at + length;

  /// Where [v] begins within the step (below zero: its beginning is cut).
  Duration startOf(AudioVoice v) => v.start - _base;

  /// [t] on the time line in [v]'s own time, and back ([timeOf]).
  Duration within(AudioVoice v, Duration t) => t - at - startOf(v);
  Duration timeOf(AudioVoice v, Duration local) => at + startOf(v) + local;

  bool covers(AudioVoice v, Duration t) {
    final local = within(v, t);
    return local >= Duration.zero && local < v.length;
  }

  /// How long it is isn't known yet.
  bool get unmeasured =>
      length == Duration.zero && voices.any((v) => v.loading);

  /// Nothing in it can be played.
  bool get failed => voices.every((v) => v.failed);

  /// The one whose page turns are followed and learnt.
  AudioVoice get lead =>
      voices.firstWhere((v) => v.cues.isNotEmpty, orElse: () => voices.first);
}
