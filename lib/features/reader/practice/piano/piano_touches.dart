/// Which key each finger (or the mouse) is on. A finger sliding onto
/// another key releases the one it left and presses the new one, so a
/// glissando plays every key it crosses. A key two fingers share sounds
/// once and stops when the last of them leaves.
class PianoTouches {
  PianoTouches({required this.onDown, required this.onUp});

  /// A key went down (no finger was on it before).
  final void Function(int midi) onDown;

  /// A key came up (the last finger on it left).
  final void Function(int midi) onUp;

  final _at = <int, int?>{};
  final _fingers = <int, int>{};

  /// Keys held down now.
  Iterable<int> get held => _fingers.keys;

  /// [pointer] touched down on [midi] (null: off the keys).
  void down(int pointer, int? midi) {
    _at[pointer] = null;
    move(pointer, midi);
  }

  /// [pointer] moved onto [midi] (null: off the keys).
  void move(int pointer, int? midi) {
    if (!_at.containsKey(pointer)) return;
    final old = _at[pointer];
    if (old == midi) return;
    _at[pointer] = midi;
    if (old != null) _release(old);
    if (midi != null) _press(midi);
  }

  /// [pointer] lifted (or was cancelled).
  void up(int pointer) {
    if (!_at.containsKey(pointer)) return;
    final old = _at.remove(pointer);
    if (old != null) _release(old);
  }

  /// Lifts every finger.
  void cancelAll() {
    for (final p in [..._at.keys]) {
      up(p);
    }
  }

  void _press(int midi) {
    final n = (_fingers[midi] ?? 0) + 1;
    _fingers[midi] = n;
    if (n == 1) onDown(midi);
  }

  void _release(int midi) {
    final n = (_fingers[midi] ?? 0) - 1;
    if (n > 0) {
      _fingers[midi] = n;
    } else {
      _fingers.remove(midi);
      onUp(midi);
    }
  }
}
