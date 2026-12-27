import 'package:file_selector/file_selector.dart';
import 'package:flutter/widgets.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../../core/pdf/cached_page_view.dart';
import '../../../core/text_file.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/widgets/score_document.dart';
import '../marks/bookmark_import.dart';
import '../marks/score_marks.dart';
import '../marks/songbook_index.dart';
import 'index_import/index_import_dialog.dart';

/// Adds [document]'s outline to [marks] as bookmarks, each running to the
/// next one. Returns how many were added (0: the PDF has no outline).
Future<int> importOutlineBookmarks(
  PdfDocument document,
  ScoreMarks marks,
) async {
  final outline = await document.loadOutline();
  final entries = <({String title, int page})>[];
  void walk(List<PdfOutlineNode> nodes) {
    for (final n in nodes) {
      if (n.dest case final d?) {
        if (pageOfDest(document, d) case final page?) {
          entries.add((title: n.title, page: page));
        }
      }
      walk(n.children);
    }
  }

  walk(outline);
  final found = bookmarksFromOutline(entries, document.pages.length);
  if (found.isEmpty) return 0;
  marks.bookmarks.addAll(found);
  marks.bookmarksChanged();
  return found.length;
}

/// Asks for a songbook index (CSV), shows it as a table to check, and adds
/// the rows the user accepts to [marks] as items with their details.
/// Returns how many were added (0: the file is empty), or null when no
/// file was picked or the user cancelled.
Future<int?> importSongbookBookmarks(
  BuildContext context,
  PdfDocument document,
  ScoreMarks marks,
) async {
  final file = await openFile(
    acceptedTypeGroups: const [
      XTypeGroup(
        label: 'CSV',
        extensions: ['csv', 'tsv', 'txt'],
        uniformTypeIdentifiers: [
          'public.comma-separated-values-text',
          'public.tab-separated-values-text',
          'public.plain-text',
        ],
        mimeTypes: ['text/csv', 'text/tab-separated-values', 'text/plain'],
      ),
    ],
  );
  if (file == null) return null;
  final sheet = SongbookSheet.parse(decodeTextFile(await file.readAsBytes()));
  if (sheet.rows.isEmpty) return 0;
  if (!context.mounted) return null;
  final rows = await showIndexImport(
    context,
    sheet: sheet,
    pageCount: document.pages.length,
    pageView: (page) => CachedPageView(
      document: document,
      pageNumber: page,
      blank: EncoreColors.paperWhite,
    ),
  );
  return rows == null ? null : addSongbookItems(marks, rows);
}
