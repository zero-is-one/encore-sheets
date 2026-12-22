import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';

/// The touches on the pages being marked up. Each page has a canvas of its
/// own, and the two fingers of a pinch may land on two of them: they tell
/// each other here.
class PageTouches {
  final _fingers = <int, Object>{};
  final _pages = <Object, _Page>{};

  /// How many fingers are down, on any page.
  int get fingers => _fingers.length;

  /// Page [canvas] joins: [busy] says whether a press is at work on it, and
  /// [onPress] hears each press on another page.
  void join(
    Object canvas, {
    required bool Function() busy,
    required ValueChanged<PointerDownEvent> onPress,
  }) => _pages[canvas] = (busy: busy, onPress: onPress);

  /// Page [canvas] goes, and the fingers on it no longer count: they may
  /// lift unheard.
  void leave(Object canvas) {
    _pages.remove(canvas);
    _fingers.removeWhere((_, on) => identical(on, canvas));
  }

  /// [e] pressed on [canvas]. True if a press was at work on another page.
  bool down(Object canvas, PointerDownEvent e) {
    if (e.kind == PointerDeviceKind.touch) _fingers[e.pointer] = canvas;
    final others = [
      for (final p in _pages.entries)
        if (!identical(p.key, canvas) && p.value.busy()) p.value,
    ];
    for (final p in others) {
      p.onPress(e);
    }
    return others.isNotEmpty;
  }

  void up(PointerEvent e) => _fingers.remove(e.pointer);
}

typedef _Page = ({
  bool Function() busy,
  ValueChanged<PointerDownEvent> onPress,
});
