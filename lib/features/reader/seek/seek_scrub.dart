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
///   for [holdDelay] zooms the bar to [window] pages, drawn as the same
///   numbered pills, with the target's pill under the finger. From then
///   until release the finger lands on the pill under it, so an exact page
///   is easy to reach. Dragging past either end of the bar slides the
///   window on a page per pill width, as far as the start or end of the
///   score.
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

  /// First page of the magnified window.
  int _start = 0;

  /// [_start] when the finger left the bar, while it's past an end.
  int? _edgeStart;

  /// The score is short enough to always show every page as a segment.
  bool get short => count <= window;

  /// The bar shows segments (always for short scores, or magnified).
  bool get zoomed => short || _magnified;

  /// The magnifier is open on a long score.
  bool get magnified => _magnified;

  int get _lastStart => math.max(0, count - window);

  /// Finger down at [x] on a track [width] wide.
  void press(double x, double width) => target = _absolute(x, width);

  /// Finger moved to [x].
  void move(double x, double width) {
    if (target == null) return;
    target = _magnified ? _underFinger(x, width) : _absolute(x, width);
  }

  /// Opens the magnifier on the current target, its pill placed under the
  /// finger at [x] on a track [width] wide (as near as the ends of the
  /// score allow). It has no effect on short scores, which are already
  /// zoomed. Returns whether it opened.
  bool magnify(double x, double width) {
    final page = target;
    if (short || _magnified || page == null) return false;
    _magnified = true;
    _edgeStart = null;
    _start = (page - _slot(x, width).clamp(0, window - 1)).clamp(
      0,
      _lastStart,
    );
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

  /// First page of the segments shown: 0 for short scores, the magnified
  /// window's while magnified, otherwise a [window]-page run centered on
  /// [page] where the score allows.
  int windowStart(int page) {
    if (short) return 0;
    if (_magnified) return _start;
    return (page - window ~/ 2).clamp(0, _lastStart);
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

  /// Which of the [window] pill slots [x] is in (negative, or [window] and
  /// up, past the ends of the track).
  int _slot(double x, double width) =>
      width <= 0 ? 0 : (x / (width / window)).floor();

  /// Magnified: the page of the pill under the finger. Past an end of the
  /// bar, the window slides on one page per pill width beyond it.
  int _underFinger(double x, double width) {
    final slot = _slot(x, width);
    if (slot >= 0 && slot < window) {
      _edgeStart = null;
      return _snap((_start + slot).clamp(0, count - 1));
    }
    final from = _edgeStart ??= _start;
    final over = slot < 0 ? slot : slot - window + 1;
    _start = (from + over).clamp(0, _lastStart);
    final page = slot < 0 ? _start : _start + window - 1;
    return _snap(page.clamp(0, count - 1));
  }

  int _snap(int page) => page - page % step;
}
