import 'dart:math' as math;

import 'seek_pages.dart';

/// Geometry of the page grid: how many thumbnails fit across, how tall a
/// row is, and where a page's row starts, so the grid can open scrolled to
/// the current page without building every thumbnail before it. Pages run
/// on without breaks, also from one setlist piece to the next.
class PageGridLayout {
  PageGridLayout({
    required double width,
    this.sections = const [],
    double textScale = 1,
  }) : columns = math.max(2, (width + spacing) ~/ (minCell + spacing)),
       labelHeight = (sections.isEmpty ? 26 : 42) * textScale {
    final cell = (width - (columns - 1) * spacing) / columns;
    rowHeight = cell / cellAspect + labelHeight;
  }

  /// Narrowest a thumbnail gets.
  static const minCell = 120.0;
  static const spacing = 12.0;

  /// Every cell's shape, US Letter: each page fits inside at its own.
  static const cellAspect = 8.5 / 11;

  final int columns;

  /// Where each setlist piece starts, in order; empty for a single score.
  final List<SeekSection> sections;

  /// The line under each thumbnail: a page number, or in a setlist room
  /// for a piece's title on two lines.
  final double labelHeight;
  late final double rowHeight;

  /// Scroll offset of the row holding [page].
  double offsetOf(int page) => page ~/ columns * (rowHeight + spacing);

  /// What goes under [page]: its number within its piece (or score), and
  /// the piece's title if it is the piece's first page.
  ({int number, String? title}) labelOf(int page) {
    // The last section starting at or before the page.
    var low = 0;
    var high = sections.length;
    while (low < high) {
      final mid = (low + high) ~/ 2;
      if (sections[mid].start <= page) {
        low = mid + 1;
      } else {
        high = mid;
      }
    }
    if (low == 0) return (number: page + 1, title: null);
    final section = sections[low - 1];
    return (
      number: page - section.start + 1,
      title: page == section.start ? section.title : null,
    );
  }
}
