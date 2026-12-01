import 'dart:async';

import 'sound.dart';
import 'wav.dart';

/// Plays piano notes, several at once: each sounding note has a player of
/// its own from a small pool, and the oldest note gives up its player when
/// they run out.
class PianoVoices {
  PianoVoices({int voices = 10})
    : _pool = List.generate(voices, (_) => Sound());

  final List<Sound> _pool;

  /// Sounding notes, oldest first, each with its player.
  final _sounding = <int, Sound>{};

  /// Starts [midi] (again, if it's still ringing), with A4 at [a4] Hz.
  void play(int midi, {required int a4}) {
    final voice = _sounding.remove(midi) ?? _free();
    _sounding[midi] = voice;
    unawaited(
      voice.playMade((
        'piano',
        midi,
        a4,
      ), () => pianoNote(midiHz(midi, a4: a4.toDouble()), seconds: 2.4)),
    );
  }

  Sound _free() {
    final busy = _sounding.values.toSet();
    for (final s in _pool) {
      if (!busy.contains(s)) return s;
    }
    final oldest = _sounding.keys.first;
    return _sounding.remove(oldest)!;
  }

  /// Stops [midi].
  void stop(int midi) {
    if (_sounding.remove(midi) case final voice?) unawaited(voice.stop());
  }

  /// Stops every note except those in [keep].
  void stopAll({Set<int> keep = const {}}) {
    for (final midi in [..._sounding.keys]) {
      if (!keep.contains(midi)) stop(midi);
    }
  }

  Future<void> dispose() async {
    _sounding.clear();
    for (final s in _pool) {
      await s.dispose();
    }
  }
}
