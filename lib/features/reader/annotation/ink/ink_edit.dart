import 'dart:math' as math;
import 'dart:ui';

import 'ink_model.dart';
import 'ink_page_space.dart';

/// Smallest and largest line width or font size scaling may leave an item
/// with, in points on a page 800 wide.
const minInkSize = 8.0;
const maxInkSize = 240.0;

/// Union of the bounds of [items] at the indexes in [chosen] on a page of
/// [aspect] (width over height), or null if none of them are there.
Rect? chosenBounds(List<InkItem> items, Set<int> chosen, double aspect) {
  Rect? r;
  for (final n in chosen) {
    if (n < 0 || n >= items.length) continue;
    final b = items[n].boundsOn(aspect);
    r = r == null ? b : r.expandToInclude(b);
  }
  return r;
}

/// [factor] limited so no chosen text or stamp grows past [maxInkSize] or
/// shrinks under [minInkSize] (strokes keep their own minimum of 0.5).
double clampScale(List<InkItem> items, Set<int> chosen, double factor) {
  var lo = 0.05;
  var hi = 20.0;
  for (final n in chosen) {
    if (n < 0 || n >= items.length) continue;
    final i = items[n];
    final min = i.isStroke ? 0.5 : minInkSize;
    // One past a limit already goes no further, but may stay as it is.
    lo = math.max(lo, math.min(1, min / i.width));
    hi = math.min(hi, math.max(1, maxInkSize / i.width));
  }
  return factor.clamp(lo, hi);
}

/// [items] with the chosen ones grown by [factor] (limited by
/// [clampScale]) around [about], or the middle of their bounds on a page
/// of [aspect].
List<InkItem> scaleChosen(
  List<InkItem> items,
  Set<int> chosen,
  double factor, {
  required double aspect,
  Offset? about,
}) {
  final c = about ?? chosenBounds(items, chosen, aspect)?.center;
  if (c == null) return items;
  final f = clampScale(items, chosen, factor);
  return [
    for (final (n, i) in items.indexed) chosen.contains(n) ? i.scaled(f, c) : i,
  ];
}

/// [items] with copies of the chosen ones added at the end, moved by [by]
/// but kept on their page, of [aspect]; returns the new list and the
/// copies' indexes.
(List<InkItem>, Set<int>) duplicateChosen(
  List<InkItem> items,
  Set<int> chosen,
  Offset by, {
  required double aspect,
}) {
  final copies = inkOnPage([
    for (final (n, i) in items.indexed)
      if (chosen.contains(n)) i.moved(by),
  ], aspect);
  return (
    [...items, ...copies],
    {for (var k = 0; k < copies.length; k++) items.length + k},
  );
}
