import 'dart:ui' show Offset;

/// Spots a tap made with several fingers at once: they all land within
/// [gather] of the first, none moves more than [slop], and the last one
/// lifts within [hold] of the first going down. A pinch, a pan or a slow
/// touch is not one. Fingers that land together and stay put are
/// [resting], for a hold.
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

  /// How many fingers landed together and haven't moved or lifted since; 0
  /// once any has.
  int get resting => _spoiled || _down.length != _most ? 0 : _most;

  /// The middle of where the fingers now down landed.
  Offset get centre =>
      _down.values.fold(Offset.zero, (sum, at) => sum + at) /
      _down.length.toDouble();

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

  /// [pointer] lifted at [time]: how many fingers tapped, if it was the
  /// last one of a tap with several; else 0.
  int up(int pointer, Duration time) {
    if (_down.remove(pointer) == null) return 0;
    if (time - _first! > hold) _spoiled = true;
    return _down.isEmpty && !_spoiled && _most > 1 ? _most : 0;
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
