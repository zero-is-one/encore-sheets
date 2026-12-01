import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

/// What the seek bar seeks through: one score's pages, or every page of a
/// setlist as one run. Indexes are 0-based along that run.
class SeekPages {
  const SeekPages({
    required this.count,
    required this.page,
    required this.pageAt,
    required this.onSeek,
    this.labelAt,
  });

  /// One score's pages, with each page's bookmark name from [bookmarkAt].
  factory SeekPages.score({
    required PdfDocument document,
    required int page,
    required ValueChanged<int> onSeek,
    String? Function(int page)? bookmarkAt,
  }) => SeekPages(
    count: document.pages.length,
    page: page,
    pageAt: (i) => (document: document, page: i),
    onSeek: onSeek,
    labelAt: bookmarkAt,
  );

  final int count;

  /// The current page.
  final int page;

  /// The document page that index [i] shows (for the preview).
  final ({PdfDocument document, int page}) Function(int i) pageAt;

  /// The line under the preview's page number (bookmark, piece title).
  final String? Function(int i)? labelAt;

  /// Released on index [i].
  final ValueChanged<int> onSeek;
}
