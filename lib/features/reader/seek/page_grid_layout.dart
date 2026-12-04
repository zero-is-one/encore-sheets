import 'dart:math' as math;

import 'seek_pages.dart';

/// Geometry of the page grid: how many thumbnails fit across, how tall a
/// row is, and where a page's row starts, so the grid can open scrolled to
/// the current page without building every thumbnail before it.
class PageGridLayout {
  PageGridLayout({
    required double width,
    required this.count,
    List<SeekSection> sections = const [],
  }) : columns = math.max(2, (width + spacing) ~/ (minCell + spacing)),
       sections = sections.isEmpty ? [(start: 0, title: '')] : sections {
    final cell = (width - (columns - 1) * spacing) / columns;
    rowHeight = cell / cellAspect + labelHeight;
  }

  /// Narrowest a thumbnail gets.
  static const minCell = 120.0;
  static const spacing = 12.0;

  /// The page number under each thumbnail.
  static const labelHeight = 26.0;

  /// A setlist piece's title above its pages.
  static const headerHeight = 40.0;

  /// Every cell's shape, US Letter: each page fits inside at its own.
  static const cellAspect = 8.5 / 11;

  final int count;
  final int columns;

  /// The runs of pages, each under its title; one untitled run for a
  /// single score.
  final List<SeekSection> sections;
  late final double rowHeight;

  /// Whether sections get a title row (only in a setlist).
  bool get titled => sections.length > 1 || sections.first.title.isNotEmpty;

  /// The pages from section [i] on: its start to the next one's.
  ({int start, int end}) rangeOf(int i) => (
    start: sections[i].start,
    end: i + 1 < sections.length ? sections[i + 1].start : count,
  );

  int _rows(int pages) => (pages + columns - 1) ~/ columns;

  double _sectionHeight(int i) {
    final r = rangeOf(i);
    final rows = _rows(r.end - r.start);
    return (titled ? headerHeight : 0) +
        rows * rowHeight +
        math.max(0, rows - 1) * spacing +
        spacing;
  }

  /// Scroll offset of the row holding [page].
  double offsetOf(int page) {
    var y = 0.0;
    for (var i = 0; i < sections.length; i++) {
      final r = rangeOf(i);
      if (page < r.end || i == sections.length - 1) {
        final row = (page - r.start).clamp(0, count) ~/ columns;
        return y + (titled ? headerHeight : 0) + row * (rowHeight + spacing);
      }
      y += _sectionHeight(i);
    }
    return y;
  }
}
