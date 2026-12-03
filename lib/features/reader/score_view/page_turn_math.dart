/// The arithmetic behind page turns, kept apart from the widgets so it can
/// be tested on its own.
library;

/// The share of the screen a scroll turn moves when the next stop is
/// further than one screen away. The rest (30%) stays on screen, so no
/// music is skipped.
const scrollStepFraction = 0.7;

/// Where a scroll turn in direction [dir] goes from [offset]: the nearest
/// stop ([stops], scroll offsets of page tops, and of split lines with
/// half-page turns) if it's at most one [viewport] away, otherwise
/// [scrollStepFraction] of a screen. Null at the end (the turn goes past
/// it). [max] is the largest scroll offset.
double? scrollTurnTarget({
  required double offset,
  required double viewport,
  required double max,
  required List<double> stops,
  required int dir,
}) {
  if (dir > 0 ? offset >= max - 1 : offset <= 1) return null;
  double? stop;
  for (final s in stops) {
    final ahead = dir > 0 ? s > offset + 1 : s < offset - 1;
    if (ahead && (stop == null || (s - offset).abs() < (stop - offset).abs())) {
      stop = s;
    }
  }
  final target = stop != null && (stop - offset).abs() <= viewport
      ? stop
      : offset + dir * viewport * scrollStepFraction;
  return target.clamp(0.0, max);
}

/// Reflow's Page mode: where a turn in direction [dir] goes from [offset],
/// half of a [viewport] on, up to [max]. Null at either end (the turn goes
/// past it).
double? reflowTurnTarget({
  required double offset,
  required double viewport,
  required double max,
  required int dir,
}) {
  if (dir > 0 ? offset >= max - 1 : offset <= 1) return null;
  return (offset + dir * viewport / 2).clamp(0.0, max);
}

/// Reflow's Scroll mode speeds, slowest first, in seconds per screen width.
const reflowSpeeds = <double>[60, 45, 34, 26, 20, 15, 11, 8, 6];

/// The speed index one step from [index]: faster with [dir] 1, slower with
/// -1, kept inside [reflowSpeeds].
int nextSpeed(int index, int dir) =>
    (index + dir).clamp(0, reflowSpeeds.length - 1);

/// Scroll stops for pages [pageHeight] tall (each followed by [gap]): every
/// page top, and with [splitOf] each page's split line too.
List<double> scrollStops({
  required int count,
  required double pageHeight,
  required double gap,
  double Function(int page)? splitOf,
}) => [
  for (var p = 0; p < count; p++) ...[
    p * (pageHeight + gap),
    if (splitOf != null) p * (pageHeight + gap) + splitOf(p) * pageHeight,
  ],
];

/// The pages of a two-page spread, left to right. [first] is the lower
/// page shown. With [alternate] turns one side changes at a time, so even
/// pages (0-based) stay on the left and odd ones on the right: 0|1, 2|1,
/// 2|3, 4|3…
List<int> spreadPages(int first, int count, {required bool alternate}) {
  final pages = [for (var p = first; p < first + 2 && p < count; p++) p];
  return alternate && first.isOdd ? pages.reversed.toList() : pages;
}

/// Half-page turns: where a turn in direction [dir] goes from [page],
/// [half] (the next page's top showing over this one's bottom), in a score
/// [count] pages long. Null when it goes past the first or last page.
({int page, bool half})? halfTurn(
  int page, {
  required bool half,
  required int dir,
  required int count,
}) {
  if (dir > 0) {
    if (half) return (page: page + 1, half: false);
    return page + 1 < count ? (page: page, half: true) : null;
  }
  if (half) return (page: page, half: false);
  return page > 0 ? (page: page - 1, half: true) : null;
}

/// A one-finger swipe on a zoomed page that [moved] this far and let go at
/// [speed] (px/s across): the turn it makes, 1 next, -1 previous, 0 none
/// (it only panned). It must go at least 40 px across, mostly across. It
/// turns when the page already showed that side's edge as the finger went
/// down ([atLeft], [atRight]), when flung at over 1500 px/s, or always
/// while [performing] (the page doesn't pan then).
int zoomedSwipeTurn({
  required double movedX,
  required double movedY,
  required double speed,
  required bool atLeft,
  required bool atRight,
  bool performing = false,
}) {
  if (movedX.abs() < 40 || movedX.abs() < movedY.abs() * 1.5) return 0;
  // A finger going left brings the next page.
  final dir = movedX < 0 ? 1 : -1;
  final flung = speed.abs() > 1500 && (speed < 0) == (dir > 0);
  final atEdge = dir > 0 ? atRight : atLeft;
  return performing || flung || atEdge ? dir : 0;
}
