/// The arithmetic behind page turns, kept apart from the widgets so it can
/// be tested on its own.
library;

import 'dart:math' as math;
import 'dart:ui' show Offset;

/// The share of the screen a scroll turn moves when the next stop is
/// further than one screen away. The rest (30%) stays on screen, so no
/// music is skipped. The default Scroll step (`ScrollStep.most`).
const scrollStepFraction = 0.7;

/// Where a scroll turn in direction [dir] goes from [offset]: [step] of a
/// [viewport] on, or the nearest stop ([stops], scroll offsets of page
/// tops, and of split lines with half-page turns) when that comes first.
/// A stop a little past the step is taken too, rather than leaving a
/// sliver for the next turn: up to one screen at the default step, and
/// as much further for other steps (so a whole screen at most).
/// Null at the end (the turn goes past it). [min] and [max] are the
/// smallest and largest scroll offsets.
double? scrollTurnTarget({
  required double offset,
  required double viewport,
  required double max,
  double min = 0,
  required List<double> stops,
  required int dir,
  double step = scrollStepFraction,
}) {
  if (dir > 0 ? offset >= max - 1 : offset <= min + 1) return null;
  double? stop;
  for (final s in stops) {
    final ahead = dir > 0 ? s > offset + 1 : s < offset - 1;
    if (ahead && (stop == null || (s - offset).abs() < (stop - offset).abs())) {
      stop = s;
    }
  }
  final reach = viewport * math.min(1, step / scrollStepFraction);
  final target = stop != null && (stop - offset).abs() <= reach
      ? stop
      : offset + dir * viewport * step;
  return target.clamp(min, max);
}

/// Space left above a line of music that a line-by-line turn brings to
/// the top of the screen (logical px).
const lineTurnMargin = 12.0;

/// Line by line: where a scroll turn in direction [dir] goes from
/// [offset], given the [lines] of music near it (scroll offsets of each
/// system's top and bottom, top to bottom).
///
/// Going on, the first line cut off at the bottom of the screen lands
/// whole at the top; nothing below the screen is skipped, so a move is a
/// screen at most: with no line there to land on, a whole screen on
/// ([lines] may not reach to the end). Going back, whole lines above fill the screen down to
/// where it was (the line cut off at the top included).
///
/// Null when lines don't help, and the caller takes an ordinary step: at
/// either end, when the move would be shorter than [minMove] (a line
/// taller than the screen), or when no line fits. [min] is the smallest
/// scroll offset.
double? lineTurnTarget({
  required double offset,
  required double viewport,
  required double max,
  double min = 0,
  required List<({double top, double bottom})> lines,
  required int dir,
  double minMove = 48,
}) {
  if (dir > 0 ? offset >= max - 1 : offset <= min + 1) return null;
  if (dir > 0) {
    final bottom = offset + viewport;
    final cut = lines.where((l) => l.bottom > bottom + 1).firstOrNull;
    // No line there: past the last one, or past what [lines] covers.
    if (cut == null) return math.min(bottom, max);
    final target = math.min(cut.top - lineTurnMargin, bottom);
    if (target - offset < minMove) return null;
    return target.clamp(min, max);
  }
  final atTop = lines
      .where((l) => l.top < offset - 1 && l.bottom > offset + 1)
      .firstOrNull;
  final keep = (atTop?.bottom ?? offset) + lineTurnMargin;
  final fits = lines.where(
    (l) => l.top < offset - 1 && l.top - lineTurnMargin >= keep - viewport,
  );
  if (fits.isEmpty) return null;
  final target = math.max(min, fits.first.top - lineTurnMargin);
  if (offset - target < minMove) return null;
  return target;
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

/// Predictable button turns: quick (about 120 ms a page), so a tap, pedal
/// or key turn lands at once yet still reads as a slide; a touch release
/// can shorten the settle when the finger was already moving towards its
/// destination. Rapid turns don't queue up: each one lands the slide
/// before it (the score view's slide turns).
Duration slideSettleDuration({
  required double distance,
  required bool button,
  double speedTowardTarget = 0,
}) {
  if (distance == 0) return Duration.zero;
  final milliseconds = button
      ? (100 + 20 * distance).round().clamp(100, 140)
      : (180 + 140 * distance).round().clamp(180, 320);
  final duration = speedTowardTarget > 0
      ? math.min(
          milliseconds,
          math.max(140, (1000 * distance / speedTowardTarget).round()),
        )
      : milliseconds;
  return Duration(milliseconds: duration);
}

/// The pages of a two-page spread, left to right. [first] is the lower
/// page shown. With [alternate] turns one side changes at a time, so even
/// pages (0-based) stay on the left and odd ones on the right: 0|1, 2|1,
/// 2|3, 4|3…
List<int> spreadPages(
  int first,
  int count, {
  required bool alternate,
  bool offset = false,
}) {
  final pages = [for (var p = first; p < first + 2 && p < count; p++) p];
  return alternate && (first.isOdd != offset) ? pages.reversed.toList() : pages;
}

/// Where an empty slot holds the missing partner's place in the spread at
/// [first] of a score [count] pages long, so a last page left alone keeps
/// the size it would have beside another ([SpreadRow.blankAt]). Null when
/// two pages show, or the score is one page long and shows whole.
int? spreadBlankAt(
  int first,
  int count, {
  required bool alternate,
  bool offset = false,
}) {
  if (count < 2 || first != count - 1) return null;
  // The page keeps its side: with Alternate sides odd pages are on the
  // right ([spreadPages]).
  return alternate && (first.isOdd != offset) ? 0 : 1;
}

/// Alternate sides in a setlist: the spread of a score's [last] page
/// (0-based) with the next piece's first page. The last page keeps its
/// side ([spreadPages]: even left, odd right), so the incoming page takes
/// the left when [last] is odd.
bool incomingOnLeft(int last) => last.isOdd;

/// Half-page turns: where a turn in direction [dir] goes from [page],
/// [half] (the next page's top showing over this one's bottom), in a score
/// [count] pages long. A page [stopsAt] says no to turns whole. With
/// [nextPiece] another score follows (a setlist): the last page stops
/// half-way too, the next score's first page showing over its bottom.
/// Null when it goes past the first or last page.
({int page, bool half})? halfTurn(
  int page, {
  required bool half,
  required int dir,
  required int count,
  bool Function(int page)? stopsAt,
  bool nextPiece = false,
}) {
  bool stops(int p) => stopsAt?.call(p) ?? true;
  if (dir > 0) {
    if (page + 1 >= count) {
      return nextPiece && !half && stops(page)
          ? (page: page, half: true)
          : null;
    }
    if (half) return (page: page + 1, half: false);
    return stops(page)
        ? (page: page, half: true)
        : (page: page + 1, half: false);
  }
  if (half) return (page: page, half: false);
  if (page <= 0) return null;
  return (page: page - 1, half: stops(page - 1));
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

/// A centred page can move sideways only by the width it overflows
/// after a pinch. At fit width both edges stay on screen.
double clampWidthPan(
  double x, {
  required double viewport,
  required double paperWidth,
  required double scale,
}) {
  final center = viewport * (1 - scale) / 2;
  final travel = math.max(0.0, paperWidth * scale - viewport) / 2;
  return x.clamp(center - travel, center + travel);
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
