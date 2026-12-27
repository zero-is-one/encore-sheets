import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';

import '../../../../core/text_reader/text_reader.dart';
import '../../marks/systems/page_ink.dart';

/// [picture] without the rows of dots that lead from a title to its page
/// number: readers take them for letters, or lose the number after them.
Future<GrayPicture> withoutDotLeaders(GrayPicture picture) => Isolate.run(() {
  final (:gray, :width, :height) = picture;
  return (
    gray: eraseDotLeaders(gray, width, height),
    width: width,
    height: height,
  );
});

/// A mark on the page: a dot, or a letter.
class _Dot {
  _Dot(this.left, this.top, this.right, this.bottom);

  final int left;
  final int top;
  final int right;
  final int bottom;

  double get x => (left + right) / 2;
  double get y => (top + bottom) / 2;
  int get height => bottom - top + 1;
  int get size => math.max(right - left + 1, height);
}

/// As few dots as make a leader; "..." ends a title.
const _least = 5;

Uint8List eraseDotLeaders(Uint8List gray, int width, int height) {
  final ink = PageInk.of(PageGrey(width, height, gray));
  final (:dots, :all) = _marks(ink, width, height, math.max(4, width ~/ 110));
  final out = Uint8List.fromList(gray);
  // By rows as tall as a dot may stray, so its neighbors are found quickly.
  final band = math.max(4, width ~/ 200);
  final rows = <int, List<_Dot>>{};
  for (final d in dots) {
    (rows[d.y ~/ band] ??= []).add(d);
  }
  for (final r in rows.values) {
    r.sort((a, b) => a.x.compareTo(b.x));
  }

  /// The dot about [step] right of [d], or the nearest one when that isn't
  /// known yet.
  _Dot? next(_Dot d, double? step) {
    _Dot? best;
    final row = d.y ~/ band;
    final reach = step == null ? width / 28 : step * 1.4;
    for (var r = row - 1; r <= row + 1; r++) {
      for (final o in rows[r] ?? const <_Dot>[]) {
        final across = o.x - d.x;
        if (across <= d.size || across > reach) continue;
        if (step != null && across < step * 0.6) continue;
        if ((o.y - d.y).abs() > math.max(2, d.size * 0.6)) continue;
        if ((o.size - d.size).abs() > math.max(2, d.size * 0.25)) continue;
        if (best == null || o.x < best.x) best = o;
      }
    }
    return best;
  }

  final used = <_Dot>{};
  for (final d in [...dots]..sort((a, b) => a.x.compareTo(b.x))) {
    if (used.contains(d)) continue;
    final chain = [d];
    double? step;
    for (var at = d; ;) {
      final o = next(at, step);
      if (o == null) break;
      step ??= o.x - at.x;
      // Kept up as it goes, as print is a pixel off now and then.
      step = step * 0.7 + (o.x - at.x) * 0.3;
      chain.add(o);
      at = o;
    }
    if (chain.length < _least || !_isLeader(chain, all, width)) continue;
    used.addAll(chain);
    for (final c in chain) {
      _paper(out, width, height, c);
    }
  }
  return out;
}

/// Whether [chain] is dots: the letters and numbers on its line are several
/// times as tall. In small print, a row of letters like "moon" is a chain
/// too, and nothing beside it is even twice its height.
bool _isLeader(List<_Dot> chain, List<_Dot> all, int width) {
  final first = chain.first, last = chain.last;
  final size = ([for (final d in chain) d.size]..sort())[chain.length ~/ 2];
  final slope = (last.y - first.y) / (last.x - first.x);
  final reach = width / 4;
  final own = chain.toSet();
  final heights = [
    for (final m in all)
      if (m.x > first.x - reach && m.x < last.x + reach && !own.contains(m))
        if (first.y + slope * (m.x - first.x) case final y
            when m.top < y && m.bottom > y - size)
          m.height,
  ]..sort();
  // Alone on its line.
  if (heights.isEmpty) return size <= math.max(4, width ~/ 200);
  return heights[heights.length * 9 ~/ 10] > size * 2.4;
}

/// The marks on the page, and those at most [most] pixels across and down.
({List<_Dot> dots, List<_Dot> all}) _marks(
  PageInk ink,
  int width,
  int height,
  int most,
) {
  final seen = Uint8List(width * height);
  final dots = <_Dot>[];
  final all = <_Dot>[];
  final stack = <int>[];
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      final i = y * width + x;
      if (seen[i] == 1 || !ink.at(x, y)) continue;
      seen[i] = 1;
      stack.add(i);
      var l = x, r = x, t = y, b = y, count = 0;
      while (stack.isNotEmpty) {
        final at = stack.removeLast();
        final ax = at % width, ay = at ~/ width;
        count++;
        l = math.min(l, ax);
        r = math.max(r, ax);
        t = math.min(t, ay);
        b = math.max(b, ay);
        for (
          var ny = math.max(0, ay - 1);
          ny <= math.min(height - 1, ay + 1);
          ny++
        ) {
          for (
            var nx = math.max(0, ax - 1);
            nx <= math.min(width - 1, ax + 1);
            nx++
          ) {
            final n = ny * width + nx;
            if (seen[n] == 1 || !ink.at(nx, ny)) continue;
            seen[n] = 1;
            stack.add(n);
          }
        }
      }
      final w = r - l + 1, h = b - t + 1;
      final mark = _Dot(l, t, r, b);
      // Not a frame or a picture.
      if (h <= most * 8) all.add(mark);
      if (w <= most && h <= most && count > 1 && w <= h * 2.5 && h <= w * 2.5) {
        dots.add(mark);
      }
    }
  }
  return (dots: dots, all: all);
}

/// Paints [d] over with the paper around it.
void _paper(Uint8List gray, int width, int height, _Dot d) {
  final l = math.max(0, d.left - 2), r = math.min(width - 1, d.right + 2);
  final t = math.max(0, d.top - 2), b = math.min(height - 1, d.bottom + 2);
  var sum = 0, n = 0;
  for (var x = l; x <= r; x++) {
    sum += gray[t * width + x] + gray[b * width + x];
    n += 2;
  }
  final paper = sum ~/ n;
  for (var y = t; y <= b; y++) {
    for (var x = l; x <= r; x++) {
      if (gray[y * width + x] < paper) gray[y * width + x] = paper;
    }
  }
}
