import 'dart:async';
import 'dart:typed_data';

import '../../../../core/audio/audio_engine.dart';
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

  /// Get [midi]'s sample ready before the rest: its key is pressed.
  void prepareNow(int midi);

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

/// Notes rendered from the SoundFont by [PianoSampler], each held decoded
/// in memory by the [AudioEngine]. A press starts a new voice of its
/// note's sample, so a re-struck key rings on under the new one while it
/// fades, and chords mix in one output.
class EnginePianoOutput extends PianoOutput {
  EnginePianoOutput() {
    _engine.onLost.add(_lost);
  }

  late PianoSampler _sampler = PianoSampler(onNote: _rendered);

  /// The notes asked for, to get ready again after [_lost].
  List<int> _wanted = const [];

  /// The output went to another window, and the notes with it. They're made
  /// again once a key is pressed here.
  void _lost() {
    if (_keys.isEmpty) return;
    _keys.clear();
    _sampler.dispose();
    _sampler = PianoSampler(onNote: _rendered);
    _again = true;
  }

  bool _again = false;

  final _keys = <int, AudioSource>{};

  AudioEngine get _engine => AudioEngine.shared;

  @override
  void open() {
    unawaited(_engine.start());
    unawaited(_sampler.start());
  }

  @override
  void close() {}

  @override
  void prepare(Iterable<int> midis) {
    final list = _wanted = midis.toList();
    _again = false;
    list.forEach(_reload);
    unawaited(_sampler.start().then((_) => _sampler.want(list)));
  }

  @override
  void prepareNow(int midi) {
    if (_again) prepare(_wanted);
    _reload(midi);
    unawaited(_sampler.start().then((_) => _sampler.wantNow(midi)));
  }

  void _reload(int midi) {
    final wav = _unloaded.remove(midi);
    if (wav != null) unawaited(_rendered(midi, wav));
  }

  /// Notes rendered while the output couldn't be opened, for another try
  /// when they are wanted again.
  final _unloaded = <int, Uint8List>{};

  Future<void> _rendered(int midi, Uint8List wav) async {
    final source = await _engine.loadBytes(('piano', midi), wav);
    if (source == null) {
      _unloaded[midi] = wav;
      return;
    }
    _keys[midi] = source;
    onReady?.call(midi);
  }

  @override
  bool has(int midi) => _keys.containsKey(midi);

  @override
  Object? start(int midi, {double speed = 1}) {
    final source = _keys[midi];
    if (source == null) return null;
    final h = _engine.play(source, speed: speed);
    return h == null ? null : _Voice(h);
  }

  @override
  void release(Object voice, Duration fade) {
    if (voice is _Voice) _engine.fadeOut(voice.handle, fade);
  }

  @override
  void dispose() {
    _engine.onLost.remove(_lost);
    _sampler.dispose();
    for (final midi in _keys.keys) {
      unawaited(_engine.unload(('piano', midi)));
    }
    _keys.clear();
  }
}

/// A sounding note (SoundHandle is an extension type, so it can't be told
/// apart from other voices by type on its own).
final class _Voice {
  const _Voice(this.handle);
  final SoundHandle handle;
}
