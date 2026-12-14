import 'package:file_selector/file_selector.dart';
import 'package:pdfrx/pdfrx.dart';

import '../marks/bookmark_import.dart';
import '../marks/score_marks.dart';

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
        entries.add((title: n.title, page: d.pageNumber - 1));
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

/// Asks for a songbook index (CSV) and adds its rows to [marks] as items,
/// one per row, with their details. Returns how many were added, or null
/// when no file was picked.
Future<int?> importSongbookBookmarks(
  PdfDocument document,
  ScoreMarks marks,
) async {
  final file = await openFile(
    acceptedTypeGroups: const [
      XTypeGroup(
        label: 'CSV',
        extensions: ['csv', 'tsv', 'txt'],
        uniformTypeIdentifiers: ['public.comma-separated-values-text'],
        mimeTypes: ['text/csv', 'text/tab-separated-values', 'text/plain'],
      ),
    ],
  );
  if (file == null) return null;
  final rows = parseSongbookIndex(
    await file.readAsString(),
    document.pages.length,
  );
  return rows.isEmpty ? 0 : addSongbookItems(marks, rows);
}
