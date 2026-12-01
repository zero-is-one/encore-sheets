/// The zone editor's changes to a page's Reflow zones (rects in page
/// fractions), kept apart from the widgets so they can be tested on their
/// own.
library;

import 'dart:ui';

/// The smallest a zone may be, as a fraction of the page.
const minZone = 0.02;

/// Zones in reading order: top to bottom, then left to right for zones
/// that start at about the same height.
List<Rect> sortZones(List<Rect> zones) => [...zones]
  ..sort((a, b) {
    final dy = a.top - b.top;
    if (dy.abs() > minZone) return dy.sign.toInt();
    return a.left.compareTo(b.left);
  });

/// [zones] with zone [i] split in two at height [y] (page fraction). Null
/// when [y] would leave a part smaller than [minZone].
List<Rect>? splitZone(List<Rect> zones, int i, double y) {
  final r = zones[i];
  if (y < r.top + minZone || y > r.bottom - minZone) return null;
  return [...zones]
    ..removeAt(i)
    ..insertAll(i, [
      Rect.fromLTRB(r.left, r.top, r.right, y),
      Rect.fromLTRB(r.left, y, r.right, r.bottom),
    ]);
}

/// [r] with the edges named by [handle] moved by [delta] (page fractions):
/// -1 moves the left or top edge, 1 the right or bottom, 0 neither. Kept on
/// the page and at least [minZone] across.
Rect resizeZone(Rect r, ({int x, int y}) handle, Offset delta) {
  var l = r.left;
  var t = r.top;
  var rt = r.right;
  var b = r.bottom;
  if (handle.x < 0) l = (l + delta.dx).clamp(0.0, rt - minZone);
  if (handle.x > 0) rt = (rt + delta.dx).clamp(l + minZone, 1.0);
  if (handle.y < 0) t = (t + delta.dy).clamp(0.0, b - minZone);
  if (handle.y > 0) b = (b + delta.dy).clamp(t + minZone, 1.0);
  return Rect.fromLTRB(l, t, rt, b);
}

/// A new zone for a page with [zones]: the full width of the zones there
/// (or most of the page), in the tallest band of the page that no zone
/// covers, at most [height] tall and centred in it. Null when no band is
/// [minZone] tall.
Rect? newZone(List<Rect> zones, {double height = 0.15}) {
  var left = 0.05;
  var right = 0.95;
  if (zones.isNotEmpty) {
    left = zones.map((z) => z.left).reduce((a, b) => a < b ? a : b);
    right = zones.map((z) => z.right).reduce((a, b) => a > b ? a : b);
  }
  final taken = [...zones]..sort((a, b) => a.top.compareTo(b.top));
  var gapTop = 0.0;
  var bestTop = 0.0;
  var bestSize = 0.0;
  void consider(double bottom) {
    if (bottom - gapTop > bestSize) {
      bestTop = gapTop;
      bestSize = bottom - gapTop;
    }
  }

  for (final z in taken) {
    consider(z.top);
    if (z.bottom > gapTop) gapTop = z.bottom;
  }
  consider(1);
  if (bestSize < minZone) return null;
  final h = bestSize < height ? bestSize : height;
  final top = bestTop + (bestSize - h) / 2;
  return Rect.fromLTRB(left, top, right, top + h);
}
