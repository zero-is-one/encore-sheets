/// The arithmetic behind page turns, kept apart from the widgets so it can
/// be tested on its own.
library;

import 'dart:math' as math;
import 'dart:ui' show Offset;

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

/// The nearest scroll stops are on the current or immediately adjacent
/// pages. Build only those stops, even for a very long score.
List<double> nearbyScrollStops({
  required double offset,
  required int count,
  required double pageHeight,
  required double gap,
  double Function(int page)? splitOf,
}) {
  final stride = pageHeight + gap;
  if (count <= 0 || stride <= 0) return const [];
  final page = (offset / stride).floor().clamp(0, count - 1);
  final first = math.max(0, page - 1);
  final last = math.min(count - 1, page + 1);
  return [
    for (var p = first; p <= last; p++) ...[
      p * stride,
      if (splitOf != null) p * stride + splitOf(p) * pageHeight,
    ],
  ];
}

/// Short predictable button turns; a touch release can shorten the settle
/// when the finger was already moving towards its destination.
Duration slideSettleDuration({
  required double distance,
  required bool button,
  double speedTowardTarget = 0,
}) {
  if (distance == 0) return Duration.zero;
  final milliseconds = button
      ? (75 + 75 * distance).round().clamp(75, 160)
      : (80 + 105 * distance).round().clamp(80, 190);
  final duration = speedTowardTarget > 0
      ? math.min(
          milliseconds,
          math.max(70, (1000 * distance / speedTowardTarget).round()),
        )
      : milliseconds;
  return Duration(milliseconds: duration);
}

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

/// Which way a one-finger drag on a page goes.
enum DragAxis { undecided, sideways, vertical }

/// The way a drag that has [moved] this far goes: undecided until it's
/// [slop] away, then sideways when more across than up or down (by
/// [ratio]), else vertical. The caller keeps the first answer that isn't
/// undecided until the finger lifts.
DragAxis dragAxis(Offset moved, {double slop = 8, double ratio = 1}) {
  final x = moved.dx.abs();
  final y = moved.dy.abs();
  final distance = moved.distanceSquared;
  if (distance < slop * slop) return DragAxis.undecided;
  if (x > y * ratio) return DragAxis.sideways;
  if (ratio > 1 && y < x * ratio && distance < 9 * slop * slop) {
    return DragAxis.undecided;
  }
  return DragAxis.vertical;
}

/// Clamp the zoom translation using the paper's untransformed bounds.
/// When the paper fits, keep its current position within the viewport.
double clampPanY(
  double y, {
  required double viewport,
  required double scale,
  required double paperTop,
  required double paperHeight,
  required double currentY,
}) {
  final top = -paperTop * scale;
  final bottom = viewport - (paperTop + paperHeight) * scale;
  return bottom <= top ? y.clamp(bottom, top) : currentY.clamp(top, bottom);
}

/// Zoomed in, a one-finger drag swipes only when this many times as far
/// across as up or down ([dragAxis]); anything else pans.
const zoomedSwipeRatio = 2.0;

/// Zoomed in, a swipe let go after going at least this far across
/// (logical px, so it scales with the screen), at [zoomedFlingSpeed] or
/// faster, turns the page.
const zoomedFlingDistance = 130.0;

/// See [zoomedFlingDistance] (logical px/s).
const zoomedFlingSpeed = 125.0;

/// The turn a swipe on a zoomed page makes when let go having [moved]
/// this far across at [velocity] (px/s): 1 next (finger went left), -1
/// previous, 0 none (it falls back to the usual swipe rules).
int zoomedFlingTurn(double moved, double velocity) {
  if (moved.abs() < zoomedFlingDistance) return 0;
  if (velocity.abs() < zoomedFlingSpeed || (velocity < 0) != (moved < 0)) {
    return 0;
  }
  return moved < 0 ? 1 : -1;
}

/// While annotating, or scrolling pages, a sideways swipe turns only when
/// this fast (logical px/s), so drawing and scrolling don't turn pages by
/// accident.
const fastSwipeSpeed = 5000.0;

/// The turn a swipe that [moved] this far and was let go at [velocity]
/// (px/s across) makes while annotating or scrolling: 1 next (finger went
/// left), -1 previous, 0 none. It must be at least [fastSwipeSpeed] that
/// way, [zoomedFlingDistance] across, and [zoomedSwipeRatio] times as far
/// across as up or down.
int fastSwipeTurn(Offset moved, double velocity) {
  if (moved.dx.abs() < zoomedFlingDistance ||
      moved.dx.abs() <= moved.dy.abs() * zoomedSwipeRatio) {
    return 0;
  }
  if (velocity.abs() < fastSwipeSpeed || (velocity < 0) != (moved.dx < 0)) {
    return 0;
  }
  return moved.dx < 0 ? 1 : -1;
}

/// How far down a page [pageHeight] tall to scroll so a point [fy] of the
/// way down it sits [margin] below the top of the screen (a jump's
/// landing). Never above the page's top.
double landingOffset(double fy, double pageHeight, {double margin = 24}) =>
    math.max<double>(0, fy.clamp(0.0, 1.0) * pageHeight - margin);
