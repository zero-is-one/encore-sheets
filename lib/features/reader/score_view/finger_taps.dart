import 'dart:ui' show Offset;

/// Spots a tap made with two or three fingers at once: every finger lands
/// within [gather] of the first, none moves more than [slop], and the last
/// one lifts within [hold] of the first going down. A pinch, a pan, a
/// two-finger hold (the unlock ring) or a slow touch is not one.
///
/// Feed it touch pointers only. [most] stays the most fingers of the
/// latest touch until the next one starts, so a one-finger tap that turns
/// out to have had company can be told apart.
class FingerTaps {
  FingerTaps({
    this.slop = 18,
    this.gather = const Duration(milliseconds: 150),
    this.hold = const Duration(milliseconds: 400),
  });

  /// How far (logical px) a finger may move and still tap.
  final double slop;
  final Duration gather;
  final Duration hold;

  final _down = <int, Offset>{};
  Duration? _first;
  bool _spoiled = false;

  /// The most fingers down at once in the latest touch.
  int get most => _most;
  int _most = 0;

  void down(int pointer, Offset at, Duration time) {
    if (_down.isEmpty) {
      _first = time;
      _most = 0;
      _spoiled = false;
    } else if (time - _first! > gather) {
      _spoiled = true;
    }
    _down[pointer] = at;
    if (_down.length > _most) _most = _down.length;
  }

  void move(int pointer, Offset at) {
    final from = _down[pointer];
    if (from != null && (at - from).distance > slop) _spoiled = true;
  }

  /// [pointer] lifted at [time]: once it was the last one, how many
  /// fingers tapped (2 or 3), else null.
  int? up(int pointer, Duration time) {
    if (_down.remove(pointer) == null) return null;
    if (time - _first! > hold) _spoiled = true;
    if (_down.isNotEmpty || _spoiled || _most < 2 || _most > 3) return null;
    return _most;
  }

  /// A pen or mouse went down: with no finger on the page, the latest
  /// touch is over ([most] is 0).
  void reset() {
    if (_down.isEmpty) _most = 0;
  }

  /// [pointer] was taken away (the system claimed it): no tap.
  void cancel(int pointer) {
    if (_down.remove(pointer) != null) _spoiled = true;
  }
}
