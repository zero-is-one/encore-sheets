import 'dart:math' as math;
import 'dart:ui';

import 'ink_model.dart';
import 'ink_shapes.dart';

/// What's left of [item] after the eraser passes at [at] with radius
/// [reach] (page fractions), like a real eraser. A stroke loses only the
/// part under the eraser, and may split in two. Text, symbols, boxes and
/// filled shapes go whole.
/// Untouched, it comes back as it was (the same object). [aspect] is the
/// page's width over height.
List<InkItem> eraseFrom(InkItem item, Offset at, double reach, double aspect) {
  if (!inkTouches(item, at, reach, aspect)) return [item];
  if (!item.isStroke || item.style.box || item.isFilledShape) return const [];
  // Gaps between points are filled in finely enough that a pass over the
  // middle of a long straight line cuts it there.
  final dense = _densify(item, reach / 2);
  final r = reach + item.width / 1600;
  final pieces = <InkItem>[];
  var start = -1;
  void close(int end) {
    if (start >= 0 && end - start >= 2) {
      pieces.add(_slice(dense, start, end));
    }
    start = -1;
  }

  for (var n = 0; n < dense.points.length; n++) {
    final gone = (dense.points[n] - at).distance < r;
    if (gone) {
      close(n);
    } else if (start < 0) {
      start = n;
    }
  }
  close(dense.points.length);
  return pieces;
}

/// [item] with points added along each segment so none is longer than
/// [step]; pressures and tilts are blended in between.
InkItem _densify(InkItem item, double step) {
  final pts = item.points;
  if (pts.length < 2 || step <= 0) return item;
  final pressures = item.pressures.length == pts.length;
  final tilts = item.tilts.length == pts.length;
  final p = <Offset>[pts.first];
  final pr = <double>[if (pressures) item.pressures.first];
  final tl = <double>[if (tilts) item.tilts.first];
  for (var n = 1; n < pts.length; n++) {
    final a = pts[n - 1];
    final b = pts[n];
    final steps = ((b - a).distance / step).ceil().clamp(1, 400);
    for (var k = 1; k <= steps; k++) {
      final t = k / steps;
      p.add(Offset.lerp(a, b, t)!);
      if (pressures) {
        pr.add(lerpDouble(item.pressures[n - 1], item.pressures[n], t)!);
      }
      if (tilts) tl.add(lerpDouble(item.tilts[n - 1], item.tilts[n], t)!);
    }
  }
  return _with(item, p, pr, tl);
}

InkItem _slice(InkItem item, int start, int end) => _with(
  item,
  item.points.sublist(start, end),
  item.pressures.length == item.points.length
      ? item.pressures.sublist(start, end)
      : const [],
  item.tilts.length == item.points.length
      ? item.tilts.sublist(start, end)
      : const [],
);

InkItem _with(
  InkItem item,
  List<Offset> points,
  List<double> pressures,
  List<double> tilts,
) => InkItem(
  kind: item.kind,
  layer: item.layer,
  color: item.color,
  width: item.width,
  opacity: item.opacity,
  points: points,
  pressures: pressures,
  tilts: tilts,
  text: item.text,
  style: item.style,
);

/// What's left of [items] after the eraser is drawn along [path] with
/// radius [reach] (page fractions), as [eraseFrom] at every point of it.
/// Gaps between the path's points are filled in so a quick swipe misses
/// nothing. [skip] items are kept as they are (hidden layers). Null when
/// nothing changed.
List<InkItem>? eraseAlong(
  List<InkItem> items,
  List<Offset> path,
  double reach,
  double aspect, {
  bool Function(InkItem item)? skip,
}) {
  if (path.isEmpty) return null;
  final step = reach / 2;
  final at = <Offset>[path.first];
  for (var n = 1; n < path.length; n++) {
    final a = at.last;
    final b = path[n];
    final steps = ((b - a).distance / step).floor().clamp(0, 400);
    for (var k = 1; k <= steps; k++) {
      at.add(Offset.lerp(a, b, k / steps)!);
    }
  }
  final trail = _boundsOf(at);
  final kept = <InkItem>[];
  var changed = false;
  for (final item in items) {
    if (skip?.call(item) ?? false) {
      kept.add(item);
      continue;
    }
    // Only the trail's points near the item can touch it (or its pieces,
    // which lie within it).
    final near = item
        .boundsOn(aspect)
        .inflate(reach + item.width / 1600 + 1e-6);
    if (!near.overlaps(trail)) {
      kept.add(item);
      continue;
    }
    var left = [item];
    for (final p in at) {
      if (left.isEmpty) break;
      if (!near.contains(p)) continue;
      left = [for (final i in left) ...eraseFrom(i, p, reach, aspect)];
    }
    if (left.length == 1 && identical(left.first, item)) {
      kept.add(item);
      continue;
    }
    changed = true;
    // Cut pieces drop the points filled in to cut them.
    kept.addAll([for (final i in left) simplifyStroke(i)]);
  }
  return changed ? kept : null;
}

Rect _boundsOf(List<Offset> pts) {
  var r = Rect.fromPoints(pts.first, pts.first);
  for (final p in pts) {
    r = r.expandToInclude(Rect.fromPoints(p, p));
  }
  return r;
}

/// [item] with the points dropped that lie within [tolerance] (page
/// fractions) of the line through their neighbours, and whose pressure
/// and tilt follow it too (Ramer–Douglas–Peucker): the points an erased
/// stroke's pieces were filled in with, which change nothing drawn.
/// Strokes of three points or fewer, and anything else, come back as
/// they were.
InkItem simplifyStroke(InkItem item, {double tolerance = 1e-4}) {
  final pts = item.points;
  if (!item.isStroke || item.style.box || pts.length < 3) return item;
  final pr = item.pressures.length == pts.length ? item.pressures : null;
  final tl = item.tilts.length == pts.length ? item.tilts : null;
  final keep = List.filled(pts.length, false);
  keep[0] = keep[pts.length - 1] = true;
  // Pressure and tilt (0–1) may stray this far from a straight blend.
  const shade = 0.02;
  final spans = [(0, pts.length - 1)];
  while (spans.isNotEmpty) {
    final (a, b) = spans.removeLast();
    if (b - a < 2) continue;
    final ab = pts[b] - pts[a];
    final len2 = ab.distanceSquared;
    var worst = 0.0;
    var at = -1;
    for (var n = a + 1; n < b; n++) {
      final ap = pts[n] - pts[a];
      final t = len2 == 0
          ? 0.0
          : ((ap.dx * ab.dx + ap.dy * ab.dy) / len2).clamp(0.0, 1.0);
      var off = (ap - ab * t).distance / tolerance;
      double strays(List<double> v) =>
          (v[n] - (v[a] + (v[b] - v[a]) * t)).abs() / shade;
      if (pr != null) off = math.max(off, strays(pr));
      if (tl != null) off = math.max(off, strays(tl));
      if (off > worst) {
        worst = off;
        at = n;
      }
    }
    if (worst <= 1) continue;
    keep[at] = true;
    spans
      ..add((a, at))
      ..add((at, b));
  }
  final kept = [
    for (var n = 0; n < pts.length; n++)
      if (keep[n]) n,
  ];
  if (kept.length == pts.length) return item;
  return _with(
    item,
    [for (final n in kept) pts[n]],
    pr == null ? const [] : [for (final n in kept) pr[n]],
    tl == null ? const [] : [for (final n in kept) tl[n]],
  );
}
