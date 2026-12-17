import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../../core/models/score.dart';
import '../../../core/widgets/score_document.dart';

/// A run of pages with a title: one setlist piece in the page grid.
typedef SeekSection = ({int start, String title});

/// What the seek bar seeks through: one score's pages, or every page of a
/// setlist as one run. Indexes are 0-based along that run.
class SeekPages {
  const SeekPages({
    required this.count,
    required this.page,
    required this.pageAt,
    required this.onSeek,
    this.scoreAt,
    this.labelAt,
    this.gridSections,
  });

  /// Score [scoreId]'s pages, with each page's bookmark name from
  /// [bookmarkAt].
  factory SeekPages.score({
    required PdfDocument document,
    required int scoreId,
    required int page,
    required ValueChanged<int> onSeek,
    String? Function(int page)? bookmarkAt,
  }) => SeekPages(
    count: document.pages.length,
    page: page,
    pageAt: (i) => (document: document, page: i, score: scoreId),
    onSeek: onSeek,
    labelAt: bookmarkAt,
  );

  final int count;

  /// The current page.
  final int page;

  /// The document page that index [i] shows, and the score it belongs to
  /// (whose markings it carries).
  final ({PdfDocument? document, int page, int score}) Function(int i) pageAt;
  final Score Function(int)? scoreAt;

  /// The cell owns its PDF reference while visible, independently of
  /// the reader's sliding window.
  Widget preview(
    int index,
    Widget Function(({PdfDocument document, int page, int score})) build,
  ) {
    final at = pageAt(index);
    Widget loaded(PdfDocument? doc) =>
        doc == null || at.page >= doc.pages.length
        ? const Center(child: CircularProgressIndicator())
        : build((document: doc, page: at.page, score: at.score));
    if (scoreAt == null) return loaded(at.document);
    return ScoreDocumentBuilder(
      score: scoreAt!(index),
      builder: (_, doc) => loaded(doc),
    );
  }

  /// The line under the preview's page number (bookmark, piece title).
  final String? Function(int i)? labelAt;

  /// Released on index [i].
  final ValueChanged<int> onSeek;

  /// Where each setlist piece starts, in order (empty for one score). The
  /// page grid puts its title under its first page.
  // Only the grid needs the full list, never a normal page turn.
  final List<SeekSection> Function()? gridSections;
}
