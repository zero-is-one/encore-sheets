import 'dart:math' as math;

/// Where each page sits in the scrolling list (Scroll mode): one under
/// another, each as wide as the list and as tall as its own shape needs,
/// [gap] after each. Offsets are from the first page's top.
class ScrollPages {
  ScrollPages({
    required this.width,
    required List<double> aspects,
    required this.gap,
  }) : heights = [for (final a in aspects) a > 0 ? width / a : 0] {
    var y = 0.0;
    for (final h in heights) {
      tops.add(y);
      y += h + gap;
    }
    end = y;
  }

  final double width;
  final double gap;

  /// Each page's height (no gap).
  final List<double> heights;

  /// Each page's top.
  final List<double> tops = [];

  /// Past the last page and its gap.
  late final double end;

  int get count => heights.length;

  /// [page]'s top; the end past the last page.
  double topOf(int page) {
    if (count == 0 || page <= 0) return 0;
    return page >= count ? end : tops[page];
  }

  /// The page under [y] (the first before the start, the last past the
  /// end).
  int pageAt(double y) {
    if (count == 0) return 0;
    var lo = 0;
    var hi = count - 1;
    while (lo < hi) {
      final mid = (lo + hi + 1) ~/ 2;
      if (tops[mid] <= y) {
        lo = mid;
      } else {
        hi = mid - 1;
      }
    }
    return lo;
  }

  /// [y] as a page and how far down it (0–1, gap included), so a place in
  /// the music survives a new width.
  ({int page, double t}) anchorAt(double y) {
    final p = pageAt(y);
    if (count == 0) return (page: 0, t: 0);
    final stride = heights[p] + gap;
    if (stride <= 0) return (page: p, t: 0);
    return (page: p, t: ((y - tops[p]) / stride).clamp(0.0, 1.0));
  }

  /// The offset of an [anchorAt] result in this layout.
  double yOf(({int page, double t}) a) {
    if (count == 0) return 0;
    final p = a.page.clamp(0, count - 1);
    return tops[p] + a.t * (heights[p] + gap);
  }

  /// The turn stops near [offset]: the tops of the page there and its
  /// neighbours, and with [splitOf] their split lines (fractions of each
  /// page's height; null for a page that doesn't stop at its split),
  /// [splitShift] further down. Only those, even for a very long score.
  List<double> nearbyStops(
    double offset, {
    double? Function(int page)? splitOf,
    double splitShift = 0,
  }) {
    if (count == 0) return const [];
    final page = pageAt(offset);
    final first = math.max(0, page - 1);
    final last = math.min(count - 1, page + 1);
    return [
      for (var p = first; p <= last; p++) ...[
        tops[p],
        if (splitOf?.call(p) case final s?)
          tops[p] + s * heights[p] + splitShift,
      ],
    ];
  }
}
