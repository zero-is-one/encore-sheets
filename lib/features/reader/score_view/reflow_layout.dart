import 'dart:ui';

/// A zone of a page in Reflow: page (0-based) and its rect in page
/// fractions.
typedef ReflowZone = ({int page, Rect rect});

/// Where each zone sits in Reflow's horizontal strip: zones end to end, left
/// to right, all at one scale, with a gap after each (a larger one where the
/// page changes). Offsets are from the strip's start.
class ReflowLayout {
  const ReflowLayout._({
    required this.zones,
    required this.lefts,
    required this.sizes,
    required this.extents,
    required this.width,
    required this.band,
    required this.pageSizes,
  });

  final List<ReflowZone> zones;

  /// Each zone's whole page's size at this zoom (zones are drawn cut out
  /// of it): pages of other shapes are as wide, and as tall as each needs.
  final List<Size> pageSizes;

  /// Each zone's left edge.
  final List<double> lefts;

  /// Each zone's size on screen.
  final List<Size> sizes;

  /// Each zone's width plus the gap after it.
  final List<double> extents;

  /// The whole strip's width.
  final double width;

  /// The tallest zone: the height of the strip.
  final double band;

  bool get isEmpty => zones.isEmpty;

  /// The zone under [x] (the last one past the end, the first before the
  /// start).
  int indexAt(double x) {
    if (zones.isEmpty) return 0;
    var lo = 0;
    var hi = zones.length - 1;
    while (lo < hi) {
      final mid = (lo + hi + 1) ~/ 2;
      if (lefts[mid] <= x) {
        lo = mid;
      } else {
        hi = mid - 1;
      }
    }
    return lo;
  }

  /// [x] as a zone and how far across it (0–1, gap included), so a place in
  /// the music survives a new zoom or screen size.
  ({int index, double t}) anchorAt(double x) {
    final i = indexAt(x);
    if (zones.isEmpty || extents[i] <= 0) return (index: i, t: 0);
    return (index: i, t: ((x - lefts[i]) / extents[i]).clamp(0.0, 1.0));
  }

  /// The offset of an [anchorAt] result in this layout.
  double xOf(({int index, double t}) a) {
    if (zones.isEmpty) return 0;
    final i = a.index.clamp(0, zones.length - 1);
    return lefts[i] + a.t * extents[i];
  }

  /// The left edge of [page]'s first zone (the next page's when it has
  /// none).
  double xOfPage(int page) {
    for (final (i, z) in zones.indexed) {
      if (z.page >= page) return lefts[i];
    }
    return zones.isEmpty ? 0 : lefts.last;
  }
}

/// Lays out [zones] at [zoom] on a screen whose shorter side is [shortSide]:
/// a page shows `zoom * shortSide` wide, its [aspectOf] (width / height,
/// 0-based page) giving its height, and each zone is its share of that.
ReflowLayout layoutReflow({
  required List<ReflowZone> zones,
  required double zoom,
  required double shortSide,
  required double Function(int page) aspectOf,
  double zoneGap = 24,
  double pageGap = 48,
}) {
  final pw = zoom * shortSide;
  final lefts = <double>[];
  final sizes = <Size>[];
  final pageSizes = <Size>[];
  final extents = <double>[];
  var x = 0.0;
  var band = 0.0;
  for (final (i, z) in zones.indexed) {
    final ph = pw / aspectOf(z.page);
    final size = Size(z.rect.width * pw, z.rect.height * ph);
    pageSizes.add(Size(pw, ph));
    final last = i == zones.length - 1;
    final gap = last
        ? 0.0
        : zones[i + 1].page != z.page
        ? pageGap
        : zoneGap;
    lefts.add(x);
    sizes.add(size);
    extents.add(size.width + gap);
    x += size.width + gap;
    if (size.height > band) band = size.height;
  }
  return ReflowLayout._(
    zones: zones,
    lefts: lefts,
    sizes: sizes,
    extents: extents,
    width: x,
    band: band,
    pageSizes: pageSizes,
  );
}
