import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'page_ink.dart';
import 'staff_finder.dart';

/// The systems on [page] (page fractions, top to bottom): the staves played
/// together, with the lyrics, dynamics and tempo marks around them. Null
/// when it shows no staves.
List<Rect>? findSystems(PageGrey page) {
  final ink = PageInk.of(page);
  final staves = findStaves(ink);
  if (staves.isEmpty) return null;
  return _boxes(ink, _systems(ink, staves));
}

/// [staves] grouped into systems.
List<List<Staff>> _systems(PageInk ink, List<Staff> staves) {
  final systems = [
    [staves.first],
  ];
  for (final (i, s) in staves.indexed.skip(1)) {
    _joins(ink, staves[i - 1], s) ? systems.last.add(s) : systems.add([s]);
  }
  return _withOssias(_mended(ink, systems));
}

/// [systems] with those a worn or patchy scan broke up put together again:
/// parts that make up one as large as most on the page, with some of the
/// line that joined them left.
List<List<Staff>> _mended(PageInk ink, List<List<Staff>> systems) {
  final staves = systems.expand((s) => s).length;
  int? usual;
  for (final s in systems) {
    final same = systems.where((o) => o.length == s.length).length;
    if (s.length > 1 && same * s.length * 2 >= staves) usual = s.length;
  }
  if (usual == null) return systems;
  final out = <List<Staff>>[];
  for (var i = 0; i < systems.length; i++) {
    final whole = [...systems[i]];
    var to = i;
    while (whole.length < usual &&
        to + 1 < systems.length &&
        _joins(ink, whole.last, systems[to + 1].first, worn: true)) {
      whole.addAll(systems[++to]);
    }
    if (whole.length == usual) {
      out.add(whole);
      i = to;
    } else {
      out.add(systems[i]);
    }
  }
  return out;
}

/// Whether [a] and [b], the next staff down, are played together: a line or
/// a brace joins them at the left, or bar lines run through both. [worn]:
/// half of the line is enough.
bool _joins(PageInk ink, Staff a, Staff b, {bool worn = false}) {
  final space = math.max(a.space, b.space);
  final left = math.min(a.left, b.left), right = math.max(a.left, b.left);
  if (_runsDown(
    ink,
    a,
    b,
    _pastEdge(ink, a, b, left - 3 * space, left - 0.5 * space),
    right + 0.8 * space,
    worn ? 0.5 : 0.85,
  )) {
    return true;
  }
  // A long stem can cross the gap once; bar lines do it all along.
  var lines = 0;
  final end = math.min(a.right, b.right) + space;
  for (var x = right + 2 * space; x < end; x += space) {
    if (_runsDown(ink, a, b, x, x + space, 0.97)) {
      if (++lines == 2) return true;
      x += space;
    }
  }
  return false;
}

/// [from], or where the paper starts when it does between there and [to]:
/// its edge against the table under a photographed page or a scanner's bed
/// is a dark line too, but a brace has paper on its far side.
double _pastEdge(PageInk ink, Staff a, Staff b, double from, double to) {
  final top = a.bottom.round(), bottom = b.top.round();
  if (bottom <= top) return from;
  final space = math.max(a.space, b.space);
  double light(int x) => ink.lightness(x, top, bottom);
  var paper = 0.0;
  for (var i = 1; i <= 6; i++) {
    paper = math.max(paper, light((to + i * space).round()));
  }
  final out = math.max(0, (from - 1.5 * space).floor());
  var x = out;
  while (x < to && light(x) < 0.85 * paper) {
    x++;
  }
  // And a little more, as the edge is seldom straight or sharp.
  return x == out ? from : math.max(from, math.min(to, x + 0.5 * space));
}

/// Whether a line of ink runs from [a]'s bottom line down to [b]'s top line
/// between [from] and [to] (pixels across), at most a pixel aside with each
/// row, so tilted bar lines and curved braces count. [solid] of it must be
/// there: scans break lines up.
bool _runsDown(
  PageInk ink,
  Staff a,
  Staff b,
  double from,
  double to,
  double solid,
) {
  final l = math.max(0, from.floor());
  final r = math.min(ink.width - 1, to.ceil());
  if (r < l) return false;
  final top = a.bottomAt((l + r) / 2).round();
  final bottom = b.topAt((l + r) / 2).round();
  final rows = bottom - top;
  if (rows <= 0) return true;
  final needed = rows * solid;
  // The most ink on any way down to each pixel of the row, with a column of
  // nothing on either side.
  var best = Int32List(r - l + 3), next = Int32List(r - l + 3);
  for (var y = top; y < bottom; y++) {
    var most = 0;
    for (var i = 1; i < best.length - 1; i++) {
      final up = math.max(best[i], math.max(best[i - 1], best[i + 1]));
      final n = ink.at(l + i - 1, y) ? up + 1 : up;
      next[i] = n;
      if (n > most) most = n;
    }
    // Too much missing already, as in most places.
    if (most + bottom - y - 1 < needed) return false;
    (best, next) = (next, best);
  }
  return true;
}

/// [systems] with an ossia or a sample above or below the music (a small,
/// short staff close to a system) put with the system it's nearest to.
List<List<Staff>> _withOssias(List<List<Staff>> systems) {
  final spaces = [
    for (final s in systems)
      for (final staff in s) staff.space,
  ]..sort();
  final usual = spaces[spaces.length ~/ 2];
  final widest = systems.expand((s) => s).map((s) => s.width).reduce(math.max);
  final out = <List<Staff>>[];
  var pending = <Staff>[];
  for (final (i, s) in systems.indexed) {
    final small =
        s.length == 1 &&
        s.first.space < 0.8 * usual &&
        s.first.width < 0.75 * widest;
    final above = out.isEmpty
        ? double.infinity
        : s.first.top - out.last.last.bottom;
    final below = i + 1 == systems.length
        ? double.infinity
        : systems[i + 1].first.top - s.last.bottom;
    if (small && math.min(above, below) < 8 * usual) {
      above <= below ? out.last.addAll(s) : pending.addAll(s);
      continue;
    }
    out.add([...pending, ...s]);
    pending = [];
  }
  if (pending.isNotEmpty) out.add(pending);
  return out;
}

/// A box around each of [systems] and what belongs to it.
List<Rect> _boxes(PageInk ink, List<List<Staff>> systems) {
  final w = ink.width, h = ink.height;
  final all = systems.expand((s) => s);
  final space = all.map((s) => s.space).reduce(math.max);
  // Across: the staves and what hangs on their ends (names, braces, bar
  // numbers), not a scan's dark edge farther out.
  final staffLeft = all.map((s) => s.left).reduce(math.min);
  final staffRight = math.min(w, all.map((s) => s.right).reduce(math.max) + 1);
  final top = all.first.top.floor().clamp(0, h - 1);
  final bottom = all.last.bottom.ceil().clamp(0, h - 1);
  // Up to [reach] spaces out from [x], or to what's dark most of the way
  // down: the gutter of a book. A bracket is too, but right by the staves.
  final dark = Uint32List(w);
  ink.addColumns(dark, top, bottom);
  int out(int x, int step, double reach) {
    for (var i = (3 * space).ceil(); i < reach * space; i++) {
      final at = x + i * step;
      if (at < 0 || at >= w) return at.clamp(0, w);
      if (dark[at] > 0.5 * (bottom - top)) return at;
    }
    return (x + reach * step * space).round().clamp(0, w);
  }

  final l = out(staffLeft, -1, 14), r = out(staffRight, 1, 5);
  final speck = math.max(2, w * 0.004);
  final blank = [for (var y = 0; y < h; y++) ink.inRow(y, l, r) <= speck];

  final ranges = <(int, int)>[];
  for (final s in systems) {
    ranges.add((
      s.map((x) => x.top).reduce(math.min).floor().clamp(0, h - 1),
      s.map((x) => x.bottom).reduce(math.max).ceil().clamp(0, h - 1),
    ));
  }
  final spans = <(int, int)>[];
  for (final (i, (top, bottom)) in ranges.indexed) {
    // Up and down to the cuts between the systems, or to a clear stretch of
    // paper: past that it's a title or a footer.
    final from = i == 0 ? 0 : _cut(ink, ranges[i - 1].$2, top, blank, l, r);
    final to = i + 1 == ranges.length
        ? h - 1
        : _cut(ink, bottom, ranges[i + 1].$1, blank, l, r);
    spans.add((
      _lastInk(blank, top, from, -1, space),
      _lastInk(blank, bottom, to, 1, space),
    ));
  }

  final printed = Uint32List(w);
  for (final (top, bottom) in spans) {
    ink.addColumns(printed, top, bottom + 1);
  }
  var left = w, right = 0;
  for (var x = l; x < r; x++) {
    if (printed[x] < math.max(3, space)) continue;
    left = math.min(left, x);
    right = math.max(right, x);
  }
  left = math.min(left, staffLeft);
  right = math.max(right, staffRight);
  const pad = 0.008;
  return [
    for (final (i, (top, bottom)) in spans.indexed)
      Rect.fromLTRB(
        (left / w - pad).clamp(0, 1),
        // Never into the system above or below.
        math.max(
          (top / h - pad).clamp(0, 1),
          i == 0 ? 0 : (spans[i - 1].$2 + top) / 2 / h,
        ),
        (right / w + pad).clamp(0, 1),
        math.min(
          ((bottom + 1) / h + pad).clamp(0, 1),
          i + 1 == spans.length ? 1 : (bottom + spans[i + 1].$1) / 2 / h,
        ),
      ),
  ];
}

/// Where to cut between a system that ends at [bottom] and the next, whose
/// staves start at [top]: the middle of the widest blank stretch, or, when
/// notes and slurs of both fill the gap, the row with the least ink.
int _cut(PageInk ink, int bottom, int top, List<bool> blank, int l, int r) {
  if (top - bottom < 2) return (top + bottom) ~/ 2;
  var best = 0, at = 0, run = 0;
  for (var y = bottom + 1; y < top; y++) {
    run = blank[y] ? run + 1 : 0;
    if (run > best) {
      best = run;
      at = y - run ~/ 2;
    }
  }
  if (best > 0) return at;
  final middle = (top + bottom) / 2;
  var least = double.infinity;
  for (var y = bottom + 1; y < top; y++) {
    // The middle wins between rows as good as each other.
    final n = ink.inRow(y, l, r) + 4 * (y - middle).abs() / (top - bottom);
    if (n < least) {
      least = n;
      at = y;
    }
  }
  return at;
}

/// The last printed row from [y] on towards [end] that belongs to the staves
/// at [y]: up to three staff spaces ([space]) of clear paper. More than a
/// few lines of lyrics can't be told from a hymn's verses printed below it;
/// then only what's close to the staves counts.
int _lastInk(List<bool> blank, int y, int end, int step, double space) {
  int until(double clear, double from) {
    var last = y, gap = 0;
    // On a tilted page [end] can lie on the other side of [y]: nothing then.
    for (var i = y; (end - i) * step >= 0; i += step) {
      if (!blank[i]) {
        last = i;
        gap = 0;
      } else if (++gap >= clear && (last - y).abs() >= from) {
        break;
      }
    }
    return last;
  }

  final last = until(3 * space, 0);
  return (last - y).abs() <= 18 * space ? last : until(0.4 * space, 4 * space);
}
