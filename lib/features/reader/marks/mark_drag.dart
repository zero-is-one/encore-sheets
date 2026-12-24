import 'package:material_ui/material_ui.dart';

import '../pages_shown.dart';

/// A button, or one end of a jump, being dragged in the Buttons editor,
/// also from one page showing onto another. The page it was picked up on
/// holds on to it until it's let go: the finger is still that page's.
class MarkDrag {
  /// The pages the editor shows its marks on.
  final pages = PagesShown();

  Object? _mark;
  bool _landing = false;
  int? _from;

  /// From the mark's middle to the finger, on screen.
  Offset _grip = Offset.zero;

  /// Whether [mark] (for a jump, its [landing] or its start) was picked up
  /// on [page] and is still held.
  bool holds(Object mark, int page, {bool landing = false}) =>
      identical(mark, _mark) && landing == _landing && page == _from;

  /// The finger at [finger] (on screen) picks up [mark], at [at] on [page].
  void start(
    Object mark,
    int page,
    Offset at,
    Offset finger, {
    bool landing = false,
  }) {
    _mark = mark;
    _landing = landing;
    _from = page;
    final on = pages.of(page);
    final middle = on == null ? null : PagesShown.globalOf(on.context, at);
    _grip = middle == null ? Offset.zero : finger - middle;
  }

  /// Where the mark, now on [page], goes with the finger at [finger]: the
  /// page under its middle, or as near as it gets on [page]. Null when the
  /// page has gone.
  ({int page, Offset at})? moved(int page, Offset finger) {
    final middle = finger - _grip;
    final on = pages.at(middle, prefer: page) ?? pages.of(page);
    if (on == null) return null;
    final shown = PagesShown.visibleRect(on.context);
    if (shown == null) return null;
    final at = PagesShown.fractionOn(
      on.context,
      Offset(
        middle.dx.clamp(shown.left, shown.right),
        middle.dy.clamp(shown.top, shown.bottom),
      ),
    );
    if (at == null) return null;
    return (
      page: on.page,
      at: Offset(at.dx.clamp(0.02, 0.98), at.dy.clamp(0.02, 0.98)),
    );
  }

  void end() {
    _mark = null;
    _from = null;
  }

  /// Page [page] goes, and with it the finger on what was picked up there:
  /// that's let go. Whether there was any.
  bool endOn(int page) {
    if (_mark == null || page != _from) return false;
    end();
    return true;
  }
}
