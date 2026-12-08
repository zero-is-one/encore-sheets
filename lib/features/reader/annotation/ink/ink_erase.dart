import 'dart:ui';

import 'ink_model.dart';
import 'ink_shapes.dart';

/// What's left of [item] after the eraser passes at [at] with radius
/// [reach] (page fractions), like a real eraser. A stroke loses only the
/// part under the eraser, and may split in two. Text and symbols go whole.
/// Untouched, it comes back as it was (the same object). [aspect] is the
/// page's width over height.
List<InkItem> eraseFrom(InkItem item, Offset at, double reach, double aspect) {
  if (!inkTouches(item, at, reach, aspect)) return [item];
  if (!item.isStroke || item.style.box) return const [];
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
  final kept = <InkItem>[];
  var changed = false;
  for (final item in items) {
    if (skip?.call(item) ?? false) {
      kept.add(item);
      continue;
    }
    var left = [item];
    for (final p in at) {
      if (left.isEmpty) break;
      left = [for (final i in left) ...eraseFrom(i, p, reach, aspect)];
    }
    if (left.length != 1 || !identical(left.first, item)) changed = true;
    kept.addAll(left);
  }
  return changed ? kept : null;
}
