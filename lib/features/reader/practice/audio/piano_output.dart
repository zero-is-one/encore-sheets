import 'dart:async';
import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import 'piano_sampler.dart';

/// Where piano notes sound: holds one sample per key and starts it afresh
/// on each press.
abstract class PianoOutput {
  /// A key's sample became ready.
  void Function(int midi)? onReady;

  void open();
  void close();

  /// Get the samples for [midis] ready, first to last.
  void prepare(Iterable<int> midis);

  /// [midi]'s sample is ready to play.
  bool has(int midi);

  /// Starts [midi] from the top, played [speed] times as fast (tuning).
  /// Returns the voice, or null if it couldn't start.
  Object? start(int midi, {double speed = 1});

  /// Fades [voice] out over [fade], then stops it (unless it was started
  /// again meanwhile).
  void release(Object voice, Duration fade);

  void dispose();
}

/// Notes rendered from the SoundFont by [PianoSampler], each loaded once
/// into an audioplayers player of its own in low-latency mode (Android's
/// SoundPool: the sample sits decoded in memory, and a press starts it
/// without preparing anything).
class AudioplayersPianoOutput extends PianoOutput {
  AudioplayersPianoOutput() {
    _sampler = PianoSampler(onNote: _rendered);
  }

  /// Steps in a release fade.
  static const fadeSteps = 6;

  late final PianoSampler _sampler;
  final _keys = <int, _Key>{};
  Directory? _dir;

  /// Mixes with the metronome and recordings instead of taking the audio
  /// focus from them, so a press doesn't wait for a focus request.
  static final _context = AudioContextConfig(
    focus: AudioContextConfigFocus.mixWithOthers,
  ).build();

  @override
  void open() => unawaited(_sampler.start());

  @override
  void close() {}

  @override
  void prepare(Iterable<int> midis) {
    final list = midis.toList();
    unawaited(_sampler.start().then((_) => _sampler.want(list)));
  }

  Future<void> _rendered(int midi, Uint8List wav) async {
    try {
      final dir = _dir ??= await Directory(
        '${(await getTemporaryDirectory()).path}/piano',
      ).create(recursive: true);
      final file = File('${dir.path}/$midi.wav');
      await file.writeAsBytes(wav, flush: true);
      final p = AudioPlayer(playerId: 'piano_$midi');
      await p.setAudioContext(_context);
      await p.setPlayerMode(PlayerMode.lowLatency);
      await p.setReleaseMode(ReleaseMode.stop);
      await p.setSource(DeviceFileSource(file.path));
      _keys[midi] = _Key(p);
      onReady?.call(midi);
    } on Object catch (e) {
      debugPrint('Piano note $midi failed to load: $e');
    }
  }

  @override
  bool has(int midi) => _keys.containsKey(midi);

  @override
  Object? start(int midi, {double speed = 1}) {
    final key = _keys[midi];
    if (key == null) return null;
    key.fade?.cancel();
    key.fade = null;
    final voice = ++key.voice;
    final p = key.player;
    // Not awaited: the calls reach the plugin in order, and waiting for
    // each reply would only delay the sound.
    unawaited(_quietly(p.stop()));
    if (key.volume != 1) {
      key.volume = 1;
      unawaited(_quietly(p.setVolume(1)));
    }
    if (key.speed != speed) {
      key.speed = speed;
      unawaited(_quietly(p.setPlaybackRate(speed)));
    }
    unawaited(_quietly(p.resume()));
    return (midi, voice);
  }

  @override
  void release(Object voice, Duration fade) {
    if (voice is! (int, int)) return;
    final (midi, n) = voice;
    final key = _keys[midi];
    if (key == null || key.voice != n) return;
    key.fade?.cancel();
    var step = 0;
    key.fade = Timer.periodic(fade ~/ fadeSteps, (t) {
      step++;
      if (key.voice != n) return t.cancel();
      if (step >= fadeSteps) {
        t.cancel();
        key.fade = null;
        unawaited(_quietly(key.player.stop()));
        return;
      }
      key.volume = 1 - step / fadeSteps;
      unawaited(_quietly(key.player.setVolume(key.volume)));
    });
  }

  @override
  void dispose() {
    _sampler.dispose();
    for (final k in _keys.values) {
      k.fade?.cancel();
      unawaited(_quietly(k.player.dispose()));
    }
    _keys.clear();
  }
}

/// A key's player and what it was last set to.
class _Key {
  _Key(this.player);

  final AudioPlayer player;

  /// Counts the starts, so a fade from an older one leaves a new one be.
  int voice = 0;
  double volume = 1;
  double speed = 1;
  Timer? fade;
}

Future<void> _quietly(Future<void> call) =>
    call.catchError((Object e) => debugPrint('Piano: $e'));
