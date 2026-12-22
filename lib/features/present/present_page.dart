import 'package:material_ui/material_ui.dart';

import '../../core/library/library.dart';
import '../../core/models/score.dart';
import '../reader/reader_models.dart';

/// What the second screen shows: a page (or, in two-up, a spread) of a
/// score's PDF, from its file ([path]) or a bundled [asset], on [paper].
/// Always the music only: no markings or controls.
@immutable
class PresentPage {
  const PresentPage({
    required this.page,
    this.path,
    this.asset,
    this.twoUp = false,
    this.paper = Paper.white,
    this.beside,
    this.revision = 0,
  });

  /// Page [page] of [score] (0-based). The second screen opens the whole
  /// PDF: a piece's pages start part-way through its book's, and its last
  /// one shows alone, not beside the book's next, unless [beside] is there.
  factory PresentPage.of(
    Score score,
    int page, {
    bool twoUp = false,
    Paper paper = Paper.white,
    PresentPage? beside,
  }) {
    final path = Library.pathOf(score);
    final at = score.isItem ? score.from + page : page;
    return PresentPage(
      page: at,
      path: path,
      asset: path == null ? Library.assetOf(score) : null,
      twoUp: twoUp && (!score.isItem || at < score.to || beside != null),
      paper: paper,
      beside: beside,
      revision: documentVersion(score).revision,
    );
  }

  /// 0-based page index (the left page in two-up).
  final int page;
  final String? path;
  final String? asset;
  final bool twoUp;
  final Paper paper;

  /// Two-up on the score's last page in a setlist: the next piece's first
  /// page, which shares the spread ([page] of its own PDF).
  final PresentPage? beside;

  /// The PDF's [Library.revisionOf]: a page edit rewrites the same file,
  /// which then has to be opened again.
  final int revision;

  /// The document's identity: a new one means opening another file.
  String get source =>
      (path ?? 'asset:$asset') + (revision > 0 ? '#$revision' : '');

  Map<String, Object?> toMap() => {
    'path': path,
    'asset': asset,
    'page': page,
    'twoUp': twoUp,
    'paper': paper.name,
    'revision': revision,
    if (beside case final b?) 'beside': b.toMap(),
  };

  /// From [toMap] as the platform channel delivers it (null when it isn't
  /// one).
  static PresentPage? fromMap(Object? m) {
    if (m is! Map) return null;
    final page = m['page'];
    if (page is! int) return null;
    return PresentPage(
      page: page,
      path: m['path'] as String?,
      asset: m['asset'] as String?,
      twoUp: m['twoUp'] == true,
      paper: Paper.values.asNameMap()[m['paper']] ?? Paper.white,
      beside: fromMap(m['beside']),
      revision: m['revision'] as int? ?? 0,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is PresentPage &&
      other.page == page &&
      other.path == path &&
      other.asset == asset &&
      other.twoUp == twoUp &&
      other.paper == paper &&
      other.beside == beside &&
      other.revision == revision;

  @override
  int get hashCode =>
      Object.hash(page, path, asset, twoUp, paper, beside, revision);
}
