import 'dart:math' as math;
import 'dart:typed_data';

import 'page_ink.dart';

/// Five staff lines found on a page, in pixels. A scan may be tilted or
/// bent, so its height is known at several places along it.
class Staff {
  Staff._(this._at, this.space, this.left, this.right);

  /// Where the top line is ([y]) at some [x]s, left to right.
  final List<({double x, double y})> _at;

  /// From one line to the next.
  final double space;

  /// The ends of the lines.
  final int left;
  final int right;

  int get width => right - left;

  /// The top line's height at [x]; past the ends, as it was there.
  double topAt(num x) {
    if (x <= _at.first.x) return _at.first.y;
    for (var i = 1; i < _at.length; i++) {
      final a = _at[i - 1], b = _at[i];
      if (x <= b.x) return a.y + (b.y - a.y) * (x - a.x) / (b.x - a.x);
    }
    return _at.last.y;
  }

  double bottomAt(num x) => topAt(x) + 4 * space;

  /// The highest and lowest its lines get.
  late final double top = _at.map((p) => p.y).reduce(math.min);
  late final double bottom = _at.map((p) => p.y).reduce(math.max) + 4 * space;
}

/// Five lines seen in one strip of the page.
typedef _Hit = ({int strip, double y, double space, double score});

/// The staves on a page, top to bottom: found by their five evenly spaced
/// lines, whatever is printed on and around them.
///
/// The page is looked at in narrow upright strips, where even a tilted line
/// is level, and what the strips show is joined up across the page. Strips
/// where notes hide the lines are bridged.
List<Staff> findStaves(PageInk ink) {
  final space = _lineSpacing(ink);
  if (space == null) return const [];
  final strip = math.max(12, ink.width ~/ 32);
  final strips = ink.width ~/ strip;
  final shown = _linesByStrip(ink, strip, strips);
  final hits = [
    for (final (s, lines) in shown.indexed) _hitsIn(lines, s, strip, space),
  ];
  return _withoutOverlaps([
    for (final run in _joined(hits, strip)) ?_staffOf(ink, run, strip),
  ]);
}

/// The staff space of most staves on the page: the commonest distance between
/// lines one above the other where five in a row are evenly spaced. Small
/// print makes many more close lines, but seldom even ones. Null when no
/// distance stands out.
int? _lineSpacing(PageInk ink) {
  final most = math.max(24, ink.width ~/ 25);
  final seen = Uint32List(most + 2);
  // The last four lines passed in every column (from the top of the page).
  final above = Int32List(ink.width * 4)..fillRange(0, ink.width * 4, -1);
  for (final at in ink.lines) {
    final y = at ~/ ink.width, c = (at - y * ink.width) * 4;
    final y0 = above[c], y1 = above[c + 1], y2 = above[c + 2];
    final y3 = above[c + 3];
    above[c] = y1;
    above[c + 1] = y2;
    above[c + 2] = y3;
    above[c + 3] = y;
    if (y0 < 0 || y - y0 > most * 4) continue;
    final space = (y - y0) / 4;
    final room = math.max(1, space * 0.25);
    bool even(int gap) => (gap - space).abs() <= room;
    if (even(y1 - y0) && even(y2 - y1) && even(y3 - y2) && even(y - y3)) {
      seen[space.round()]++;
    }
  }
  // Lines fall between pixels, so a space shows as two neighbors.
  int near(int d) => seen[d] * 2 + seen[d - 1] + seen[d + 1];
  var best = 0, count = 0;
  for (var d = 4; d <= most; d++) {
    final n = near(d);
    if (n > count) {
      count = n;
      best = d;
    }
  }
  // A picture's texture shows ever more lines the closer they are.
  return count < ink.width ~/ 10 || near(3) > count ? null : best;
}

/// How many pixels of each strip have a thin line at each height or a pixel
/// lower.
List<Uint16List> _linesByStrip(PageInk ink, int strip, int strips) {
  final counts = [for (var s = 0; s < strips; s++) Uint16List(ink.height + 1)];
  for (final at in ink.lines) {
    final y = at ~/ ink.width, s = (at - y * ink.width) ~/ strip;
    if (s >= strips) continue;
    counts[s][y]++;
    if (y > 0) counts[s][y - 1]++;
  }
  return counts;
}

/// Where five lines show in strip [s], the clearest first where several
/// readings overlap. [lines]: how much line it has at each height.
List<_Hit> _hitsIn(Uint16List lines, int s, int strip, int space) {
  final h = lines.length - 1;
  final starts = [
    for (var y = 0; y < h; y++)
      if (lines[y] >= 0.4 * strip) y,
  ];
  // The same a pixel higher or lower.
  final close = Uint16List(h + 1);
  for (var y = 1; y < h; y++) {
    close[y] = math.max(lines[y], lines[y - 1]);
  }

  final found = <_Hit>[];
  // Cue staves and ossias are smaller than the rest.
  for (var d = space * 0.6; d <= space * 1.3; d += 0.25) {
    if (d < 3.5) continue;
    final on = [for (var k = 0; k < 5; k++) (k * d).round()];
    final off = [for (var k = 0; k < 4; k++) ((k + 0.5) * d).floor()];
    for (final y in starts) {
      if (y + 4 * d >= h) break;
      var sum = 0, missed = 0;
      for (var k = 0; k < 5 && missed < 2; k++) {
        final n = close[y + on[k]];
        sum += n;
        if (n < 0.5 * strip) missed++;
      }
      if (missed > 1 || sum < 3 * strip) continue;
      var between = 0;
      for (var k = 0; k < 4; k++) {
        between += lines[y + off[k]];
      }
      final score = (sum / 5 - between / 4) / strip;
      if (score < 0.35) continue;
      found.add((strip: s, y: y.toDouble(), space: d, score: score));
    }
  }
  found.sort((a, b) => b.score.compareTo(a.score));
  final kept = <_Hit>[];
  for (final f in found) {
    if (kept.every((k) => (k.y - f.y).abs() > 3.5 * k.space)) kept.add(f);
  }
  return kept;
}

/// What the strips show, joined into runs along the page.
List<List<_Hit>> _joined(List<List<_Hit>> hits, int strip) {
  final runs = <List<_Hit>>[];
  for (final here in hits) {
    for (final hit in here) {
      List<_Hit>? best;
      var off = double.infinity;
      for (final run in runs) {
        final last = run.last;
        final gap = hit.strip - last.strip;
        if (gap < 1 || gap > 10) continue;
        if ((hit.space - last.space).abs() > 0.15 * last.space) continue;
        // On along the slope so far, once there's enough to tell it.
        final back = run[math.max(0, run.length - 6)];
        final slope = last.strip - back.strip < 3
            ? 0.0
            : (last.y - back.y) / (last.strip - back.strip);
        final miss = (hit.y - last.y - slope * gap).abs();
        final room = math.max(2, 0.3 * hit.space) + 0.02 * strip * gap;
        if (miss <= math.min(room, 0.7 * hit.space) && miss < off) {
          off = miss;
          best = run;
        }
      }
      best == null ? runs.add([hit]) : best.add(hit);
    }
  }
  return runs;
}

/// The staff [run] shows, or null when there's too little of it.
Staff? _staffOf(PageInk ink, List<_Hit> run, int strip) {
  final span = run.last.strip - run.first.strip + 1;
  if (run.length < 3 || run.length < span * 0.25) return null;
  final spaces = [for (final h in run) h.space]..sort();
  final space = spaces[spaces.length ~/ 2];
  final at = [for (final h in run) (x: (h.strip + 0.5) * strip, y: h.y)];
  final rough = Staff._(at, space, 0, 0);
  bool onStaff(int x) {
    final top = rough.topAt(x);
    var lines = 0, between = 0;
    for (var k = 0; k < 5; k++) {
      final y = (top + k * space).round();
      if (ink.at(x, y) || ink.at(x, y - 1) || ink.at(x, y + 1)) lines++;
      if (k < 4 && ink.at(x, (top + (k + 0.5) * space).round())) between++;
    }
    // Dark all the way down is a bar line, or what's beyond the paper.
    return lines >= 3 && between < 4;
  }

  // The lines go on past the strips that show them clearly, up to a gap.
  int end(int x, int step) {
    var last = x, missed = 0;
    for (var i = x; i >= 0 && i < ink.width && missed < space; i += step) {
      if (onStaff(i)) {
        last = i;
        missed = 0;
      } else {
        missed++;
      }
    }
    return last;
  }

  final left = end(run.first.strip * strip + strip ~/ 2, -1);
  final right = end(run.last.strip * strip + strip ~/ 2, 1);
  if (right - left < ink.width * 0.08 || right - left < 8 * space) return null;
  final staff = Staff._(at, space, left, right);
  return _unbroken(ink, staff) < 0.4 ? null : staff;
}

/// How much of [s]'s five lines is unbroken for two spaces or more (0–1).
/// Rows of small print can look like a staff, but have a gap at each letter.
double _unbroken(PageInk ink, Staff s) {
  var long = 0;
  final run = Uint16List(5);
  final enough = 2 * s.space;
  final lines = [for (var k = 0; k < 5; k++) k * s.space + 0.5];
  // Along the staff piece by piece, its height worked out on the way: this
  // looks at every pixel of every line.
  var i = 0;
  for (var x = s.left; x <= s.right; x++) {
    while (i < s._at.length && s._at[i].x < x) {
      i++;
    }
    final double top;
    if (i == 0 || i == s._at.length) {
      top = s._at[math.min(i, s._at.length - 1)].y;
    } else {
      final a = s._at[i - 1], b = s._at[i];
      top = a.y + (b.y - a.y) * (x - a.x) / (b.x - a.x);
    }
    for (var k = 0; k < 5; k++) {
      final y = (top + lines[k]).toInt();
      if (ink.at(x, y) || ink.at(x, y - 1) || ink.at(x, y + 1)) {
        run[k]++;
        continue;
      }
      if (run[k] >= enough) long += run[k];
      run[k] = 0;
    }
  }
  for (final n in run) {
    if (n >= enough) long += n;
  }
  return long / (5 * (s.width + 1));
}

/// [staves] top to bottom, with the parts of one broken staff (or two side
/// by side) as one, and without false ones that lie across a wider one.
List<Staff> _withoutOverlaps(List<Staff> staves) {
  final kept = <Staff>[];
  for (final s in [...staves]..sort((a, b) => b.width - a.width)) {
    final i = kept.indexWhere((k) {
      final x = (s.left + s.right) / 2;
      final near = x.clamp(k.left, k.right);
      return (k.topAt(near) - s.topAt(x)).abs() < 4 * k.space;
    });
    if (i < 0) {
      kept.add(s);
      continue;
    }
    final k = kept[i];
    final beside = s.left > k.right - k.space || s.right < k.left + k.space;
    if (!beside) continue;
    kept[i] = Staff._(
      s.left < k.left ? [...s._at, ...k._at] : [...k._at, ...s._at],
      k.space,
      math.min(s.left, k.left),
      math.max(s.right, k.right),
    );
  }
  return kept..sort((a, b) => a.top.compareTo(b.top));
}
