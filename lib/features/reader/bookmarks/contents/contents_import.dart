import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../../../core/pdf/cached_page_view.dart';
import '../../../../core/text_reader/page_words.dart';
import '../../../../core/text_reader/text_reader.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../marks/bookmark_import.dart';
import '../../marks/score_marks.dart';
import '../../marks/songbook_index.dart';
import '../index_import/index_import_dialog.dart';
import 'contents_pages_dialog.dart';
import 'contents_rows.dart';
import 'dot_leaders.dart';

/// Asks which pages of [document] (or photos) list its pieces, reads them,
/// shows what they say as a table to check, and adds the rows the user
/// accepts to [marks] as items. Returns how many were added, or null when
/// the user cancelled.
Future<int?> importContentsPage(
  BuildContext context,
  PdfDocument document,
  ScoreMarks marks,
) async {
  Widget pageView(int page) => CachedPageView(
    document: document,
    pageNumber: page,
    blank: EncoreColors.paperWhite,
  );
  final rows = await showContentsPages(
    context,
    pageCount: document.pages.length,
    pageView: pageView,
    readPage: (page) => readContentsPage(document.pages[page - 1]),
    readPhoto: readContentsPhoto,
  );
  if (rows == null || !context.mounted) return null;
  final pieces = await showIndexImport(
    context,
    sheet: SongbookSheet.of(rows),
    pageCount: document.pages.length,
    pageView: pageView,
    editable: true,
  );
  return pieces == null ? null : addSongbookItems(marks, pieces);
}

/// The pieces listed on [page]: from the words saved in the PDF, or for a
/// scan from its print.
Future<ContentsRows> readContentsPage(PdfPage page) async {
  final saved = await savedWords(page);
  if (readable(saved, page)) return contentsRows(saved);
  final picture = await pictureOfPage(page);
  return picture == null ? const [] : _read(picture);
}

/// The pieces listed on a page in [photo].
Future<ContentsRows> readContentsPhoto(Uint8List photo) async {
  final picture = await pictureOfPhoto(photo);
  return picture == null ? const [] : _read(picture);
}

Future<ContentsRows> _read(GrayPicture picture) async {
  final clean = await withoutDotLeaders(picture);
  return contentsRows(
    await TextReader.shared.read(clean, list: true) ?? const [],
  );
}
