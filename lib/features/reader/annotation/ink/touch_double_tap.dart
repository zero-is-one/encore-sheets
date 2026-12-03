import 'package:flutter/gestures.dart';

/// Spots a quick double tap with one finger while annotating: two short
/// touches, each lifting within [hold] without moving more than [slop],
/// the second landing within [window] of the first lifting and within
/// [near] of it. A pen, a second finger or a drag starts over.
///
/// [down] takes the ink's undo step from before the touch did anything,
/// and [up] hands back the one from before the first tap, so what the two
/// taps drew (dots) can be undone.
class TouchDoubleTap {
  TouchDoubleTap({
    this.slop = 18,
    this.near = 48,
    this.hold = const Duration(milliseconds: 250),
    this.window = const Duration(milliseconds: 300),
  });

  final double slop;
  final double near;
  final Duration hold;
  final Duration window;

  int? _pointer;
  Offset _at = Offset.zero;
  Duration _downAt = Duration.zero;
  bool _spoiled = false;
  int _mark = 0;

  /// The first tap, once it lifted: where, when, and the step before it.
  ({Offset at, Duration up, int mark})? _first;

  void down(PointerDownEvent e, int mark) {
    if (e.kind != PointerDeviceKind.touch || _pointer != null) {
      // A pen, or a second finger: not a one-finger tap.
      _first = null;
      _spoiled = true;
      return;
    }
    _pointer = e.pointer;
    _at = e.position;
    _downAt = e.timeStamp;
    _spoiled = false;
    final first = _first;
    final follows =
        first != null &&
        e.timeStamp - first.up <= window &&
        (e.position - first.at).distance <= near;
    if (!follows) _first = null;
    _mark = follows ? first.mark : mark;
  }

  /// [e] moved; with [spoil] the touch is doing something else, not
  /// tapping, wherever it is.
  void move(PointerMoveEvent e, {bool spoil = false}) {
    if (e.pointer == _pointer &&
        (spoil || (e.position - _at).distance > slop)) {
      _spoiled = true;
    }
  }

  /// [e] lifted: on the second tap of a double tap, the undo step from
  /// before the first one, else null.
  int? up(PointerEvent e) {
    if (e.pointer != _pointer) return null;
    _pointer = null;
    final tapped =
        e is PointerUpEvent && !_spoiled && e.timeStamp - _downAt <= hold;
    if (!tapped) {
      _first = null;
      return null;
    }
    if (_first != null) {
      _first = null;
      return _mark;
    }
    _first = (at: _at, up: e.timeStamp, mark: _mark);
    return null;
  }
}
