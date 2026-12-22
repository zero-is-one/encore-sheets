import 'dart:io';
import 'dart:typed_data';

import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/library/library_import.dart';
import 'package:encore_sheets/core/models/score.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/core/widgets/score_document.dart';
import 'package:encore_sheets/features/reader/bookmarks/bookmark_imports.dart';
import 'package:encore_sheets/features/reader/marks/score_marks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:pdfrx/pdfrx.dart';

/// Six pages, each in the outline and with a link to the next.
Future<Uint8List> _book() {
  final doc = pw.Document();
  for (var i = 0; i < 6; i++) {
    doc.addPage(
      pw.Page(
        build: (_) => pw.Column(
          children: [
            pw.Outline(name: 'p$i', title: 'Song $i', child: pw.Text('$i')),
            pw.Link(destination: 'p${(i + 1) % 6}', child: pw.Text('next')),
          ],
        ),
      ),
    );
  }
  return doc.save();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tmp;
  late Score book;
  late Score piece;

  setUpAll(() => pdfrxInitialize());

  setUp(() async {
    tmp = Directory.systemTemp.createTempSync('encore-piece-links-');
    await AppStorage.init(dir: tmp);
    await Library.load();
    final lib = Library.shared;
    book = await lib.importPdf(await _book(), fileName: 'book.pdf');
    piece = lib.addItem(book, title: 'Piece', from: 2, to: 4);
  });

  tearDown(() async {
    await AppStorage.flush();
    await Library.close();
    AppStorage.reset();
    ScoreMarks.clearCache();
    tmp.deleteSync(recursive: true);
  });

  /// Where the link on each page of [s] goes.
  Future<List<int?>> links(Score s) async {
    final doc = await openScoreDocument(s);
    try {
      return [
        for (final page in doc.pages)
          for (final l in await page.loadLinks(enableAutoLinkDetection: false))
            pageOfDest(doc, l.dest!),
      ];
    } finally {
      await doc.dispose();
    }
  }

  test("a PDF link in a piece goes to the piece's own page", () async {
    expect(await links(book), [1, 2, 3, 4, 5, 0]);
    // The last goes on in the book, out of the piece.
    expect(await links(piece), [1, 2, null]);
  });

  test("a piece's outline import takes the entries on its pages", () async {
    final doc = await openScoreDocument(piece);
    final marks = ScoreMarks.of(piece.id);
    expect(await importOutlineBookmarks(doc, marks), 3);
    await doc.dispose();
    expect(
      [for (final b in marks.bookmarks) (b.title, b.start)],
      [('Song 2', 0), ('Song 3', 1), ('Song 4', 2)],
    );
  });
}
