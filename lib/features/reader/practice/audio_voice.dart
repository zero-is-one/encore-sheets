import 'dart:async';
import 'dart:io';

import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';

import 'audio/sound.dart';

/// Where a page starts in the audio.
typedef PageCue = ({int page, Duration at});

/// What the system does to the sound: the headphones are pulled out, or a
/// call begins and is over again.
enum SystemPause { unplugged, begins, ends }

/// Tells of each [SystemPause]. The players of what sounds follow them by
/// themselves; this is for while none does.
Stream<SystemPause> systemPauses() => Stream.multi((out) async {
  if (!Sound.available) return;
  try {
    final session = await AudioSession.instance;
    if (!out.hasListener) return;
    final subs = [
      session.becomingNoisyEventStream.listen(
        (_) => out.add(SystemPause.unplugged),
      ),
      session.interruptionEventStream.listen((e) {
        // Asked only to play softer.
        if (e.type == AudioInterruptionType.duck) return;
        if (e.begin) return out.add(SystemPause.begins);
        // Any other end doesn't ask to go on.
        if (e.type == AudioInterruptionType.pause) out.add(SystemPause.ends);
      }),
    ];
    out.onCancel = () {
      for (final s in subs) {
        unawaited(s.cancel());
      }
    };
  } on Object catch (e) {
    debugPrint('Audio session: $e');
  }
});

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

  final _sound = Sound();
  AudioPlayer? _player;
  StreamSubscription<PlayerState>? _states;
  Future<bool>? _loading;
  Future<void>? _soon;
  Timer? _nudge;
  Timer? _settling;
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

  /// Whether the player here can change the pitch: just_audio can only on
  /// Android. Where it can't, the pitch set elsewhere is kept, not shown.
  static bool get canPitch => defaultTargetPlatform == TargetPlatform.android;

  /// Has a player to sound with.
  bool get sounds => _player != null && !failed;

  /// Can sound right away.
  bool get ready => sounds && !loading;

  /// It's the player's own word: true from the moment it's asked to play.
  bool get playing => _player?.playing ?? false;
  bool get completed => _player?.processingState == ProcessingState.completed;

  /// Sounding, so its [position] says where the music is.
  bool get leads => wanted && !joining && playing && !completed;
  Duration get position => _player?.position ?? Duration.zero;

  /// Gives it its player: [make] in tests, which have no audio plugin.
  /// [onState] is told of every change the player reports.
  void open({
    required void Function() onState,
    AudioPlayer Function(String path)? make,
  }) {
    if (path case final file?) {
      _player = make == null ? _sound.player : make(file);
      _made = make != null;
      _onState = onState;
    }
  }

  late void Function() _onState;

  /// Its player comes from a test, and has no file.
  bool _made = false;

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
    try {
      if (!_made && !File(path!).existsSync()) throw Exception('$path is gone');
      // The Windows player never answers for a file it can't read.
      var d = await p.setFilePath(path!).timeout(const Duration(seconds: 10));
      if (_disposed) return false;
      // On Windows loading never says how long it is: that comes after.
      if (d == null || d <= Duration.zero) {
        d = length > Duration.zero ? p.duration : await _lengthSaid(p);
        if (_disposed) return false;
      }
      await p.setSpeed(_speed);
      await p.setVolume(volume);
      if (_disposed) return false;
      _applyPitch();
      unawaited(_states?.cancel());
      _states = p.playerStateStream.listen((_) => _told());
      if (d != null && d > Duration.zero) onLength(d);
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

  /// The length, once [p] says it. Without one it can't be laid out.
  static Future<Duration?> _lengthSaid(AudioPlayer p) => p.durationStream
      .firstWhere((d) => d != null && d > Duration.zero)
      .timeout(const Duration(seconds: 5));

  /// The player reports a change. On Windows it also says it's not playing
  /// while it buffers, and a moment after: only one that stays stopped was
  /// paused by the system.
  void _told() {
    _settling?.cancel();
    if (failed || loading) return;
    // It gave up on the file, still saying that it plays.
    if (wanted && _player?.processingState == ProcessingState.idle) {
      debugPrint('Audio: $path broke off');
      hush();
      failed = true;
    }
    if (defaultTargetPlatform == TargetPlatform.windows &&
        wanted &&
        !playing &&
        !completed) {
      if (_player?.processingState == ProcessingState.buffering) return;
      _settling = Timer(const Duration(milliseconds: 200), _onState);
      return;
    }
    _onState();
  }

  /// Tries a file that couldn't be played again at the next [load].
  void forgetFailure() {
    failed = false;
    _loading = _soon = null;
  }

  /// Stands ready at [at], paused.
  Future<void> cue(Duration at) => _safely((p) async {
    if (p.playing) await p.pause();
    await p.seek(at);
  });

  /// Jumps to [at], playing on.
  Future<void> jump(Duration at) => _safely((p) => p.seek(at));

  void play() {
    wanted = true;
    unawaited(_safely((p) => p.play()));
  }

  void hush() {
    wanted = joining = false;
    _endNudge();
    unawaited(_safely((p) => p.pause()));
  }

  void tune(double speed, double pitch) {
    if (speed != _speed) {
      _speed = speed;
      _nudge?.cancel();
      unawaited(_safely((p) => p.setSpeed(speed)));
    }
    if (pitch != _pitch) {
      _pitch = pitch;
      _applyPitch();
    }
  }

  void _applyPitch() {
    if (canPitch) unawaited(_safely((p) => p.setPitch(_pitch)));
  }

  void setVolume(double to) {
    if (to == volume) return;
    volume = to;
    unawaited(_safely((p) => p.setVolume(to)));
  }

  /// Plays a touch faster or slower until it has caught up [behind] (or, if
  /// that's negative, been caught up with).
  void catchUp(Duration behind) {
    const by = 0.05;
    _nudge?.cancel();
    final rate = _speed * (behind.isNegative ? 1 - by : 1 + by);
    unawaited(_safely((p) => p.setSpeed(rate)));
    _nudge = Timer(behind.abs() * (1 / (_speed * by)), _endNudge);
  }

  void _endNudge() {
    if (_nudge == null) return;
    _nudge!.cancel();
    _nudge = null;
    unawaited(_safely((p) => p.setSpeed(_speed)));
  }

  Future<void> _safely(Future<void> Function(AudioPlayer p) f) async {
    final p = _player;
    if (p == null || _disposed) return;
    try {
      await f(p);
    } on Object catch (e) {
      debugPrint('Audio: $e');
    }
  }

  void dispose() {
    _disposed = true;
    wanted = false;
    _nudge?.cancel();
    _settling?.cancel();
    unawaited(_states?.cancel());
    unawaited(_sound.dispose());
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
