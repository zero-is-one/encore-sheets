import 'dart:math' as math;

/// Scrubbing logic for the reader's seek bar: which page a touch on the
/// track lands on. It keeps the bar usable from a 4-page piece up to a
/// several-hundred-page book.
///
/// How the seek bar behaves:
///
/// * **Short scores** ([count] up to [window] pages) always show one
///   numbered pill (segment) per page, and no "1 / 4" count, which the
///   pills already say. A touch lands on the pill under the finger.
/// * **Long scores** show a "47 / 212" count and a plain line filled up to
///   the current page, with a knob. Touching or dragging maps the finger
///   across the whole score (coarse), so one swipe can reach any page.
/// * **Magnifier:** while scrubbing a long score, holding the finger still
///   for [holdDelay] zooms the bar to the [window] pages around the
///   target, drawn as the same numbered pills. From then until release the
///   drag is relative: moving one pill's width moves one page, so an exact
///   page is easy to land on. The window follows the target and stops at
///   the start and end of the score.
/// * Releasing jumps to the target. In two-up layouts, targets snap to the
///   left page of a spread ([step] 2).
///
/// The widget side (timers, painting) lives in `SeekBar` and `SeekTrack`.
/// This class holds no timers, so it can be tested directly.
class SeekScrub {
  SeekScrub({required this.count, this.step = 1});

  /// Pages in the score.
  final int count;

  /// 1 for single pages, 2 for two-up spreads.
  final int step;

  /// Pages shown as segments: the whole score when it is this short, or the
  /// magnified window around the target.
  static const window = 9;

  /// How long the finger must rest before the magnifier opens.
  static const holdDelay = Duration(milliseconds: 350);

  /// Movement (in logical pixels) that still counts as resting.
  static const holdSlop = 4.0;

  /// The page the finger is on while scrubbing; null otherwise.
  int? target;

  bool _magnified = false;
  double _anchorX = 0;
  int _anchorPage = 0;

  /// The score is short enough to always show every page as a segment.
  bool get short => count <= window;

  /// The bar shows segments (always for short scores, or magnified).
  bool get zoomed => short || _magnified;

  /// The magnifier is open on a long score.
  bool get magnified => _magnified;

  /// Finger down at [x] on a track [width] wide.
  void press(double x, double width) => target = _absolute(x, width);

  /// Finger moved to [x].
  void move(double x, double width) {
    if (target == null) return;
    target = _magnified ? _relative(x, width) : _absolute(x, width);
  }

  /// Opens the magnifier around the current target, with the finger at
  /// [x] as the anchor for relative dragging. It has no effect on short
  /// scores, which are already zoomed. Returns whether it opened.
  bool magnify(double x) {
    final page = target;
    if (short || _magnified || page == null) return false;
    _magnified = true;
    _anchorX = x;
    _anchorPage = page;
    return true;
  }

  /// Finger up: returns the page to jump to (null if not scrubbing) and
  /// resets.
  int? release() {
    final page = target;
    target = null;
    _magnified = false;
    return page;
  }

  /// First page of the segments shown around [page]: 0 for short scores,
  /// otherwise a [window]-page run centered on [page] where the score
  /// allows.
  int windowStart(int page) {
    if (short) return 0;
    return (page - window ~/ 2).clamp(0, math.max(0, count - window));
  }

  /// Number of segments drawn while [zoomed].
  int get segments => short ? count : window;

  /// Where along a track [width] wide [page] is drawn: the line position
  /// for long scores, or the middle of its segment while zoomed.
  double xOf(int page, double width) {
    if (zoomed) {
      final slot = width / segments;
      return (page - windowStart(page) + 0.5) * slot;
    }
    return count <= 1 ? 0 : page / (count - 1) * width;
  }

  int _absolute(double x, double width) {
    final f = width <= 0 ? 0.0 : (x / width).clamp(0.0, 1.0);
    final page = short
        ? (f * count).floor().clamp(0, count - 1)
        : (f * (count - 1)).round();
    return _snap(page);
  }

  int _relative(double x, double width) {
    final slot = width / window;
    final moved = ((x - _anchorX) / slot).round();
    return _snap((_anchorPage + moved * step).clamp(0, count - 1));
  }

  int _snap(int page) => page - page % step;
}
