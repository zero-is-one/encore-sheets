import 'dart:ui';

/// The fingers down on the pages that take taps in the Buttons editor
/// (`SpotCatcher`, `PlacingTapCatcher`). Each page hears only its own, but
/// one on each of two pages is zooming too, not two taps.
class FingersOnPages {
  final _down = <int, VoidCallback>{};

  /// Finger [pointer] lands. Whether it's the only one: else it and those
  /// down already are no taps, and each page is told ([cancel]).
  bool land(int pointer, VoidCallback cancel) {
    _down[pointer] = cancel;
    if (_down.length == 1) return true;
    for (final c in _down.values) {
      c();
    }
    return false;
  }

  void lift(int pointer) => _down.remove(pointer);
}

final fingersOnPages = FingersOnPages();
