import 'dart:io';
import 'dart:typed_data';

import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/library/library_import.dart';
import 'package:encore_sheets/core/library/pdf_pages.dart';
import 'package:encore_sheets/core/models/score.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/pdf.dart' show PdfPageFormat;
import 'package:pdf/widgets.dart' as pw;
import 'package:pdfrx/pdfrx.dart';

/// Three pages in its contents list, the first with a link to the last.
Future<Uint8List> _songbook() {
  final doc = pw.Document();
  for (var i = 0; i < 3; i++) {
    doc.addPage(
      pw.Page(
        pageFormat: const PdfPageFormat(300, 400),
        build: (_) => pw.Column(
          children: [
            pw.Outline(name: 'p$i', title: 'Piece $i', child: pw.Text('$i')),
            if (i == 0)
              pw.Link(destination: 'p2', child: pw.Text('To the last')),
          ],
        ),
      ),
    );
  }
  return doc.save();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => pdfrxInitialize());

  late Directory tmp;
  late Score book;

  setUp(() async {
    tmp = Directory.systemTemp.createTempSync('encore-pdf-pages-');
    await AppStorage.init(dir: tmp);
    await Library.load();
    book = await Library.shared.importPdf(
      await _songbook(),
      fileName: 'book.pdf',
    );
  });

  tearDown(() async {
    await AppStorage.flush();
    await Library.close();
    AppStorage.reset();
    tmp.deleteSync(recursive: true);
  });

  test('turning pages keeps the links and contents of the PDF', () async {
    final out = await PdfDocument.openData(
      await assemblePdf(book, [
        for (var p = 1; p <= 3; p++)
          (source: 'self', page: p, quarterTurns: p == 2 ? 1 : 0),
      ]),
    );
    addTearDown(out.dispose);
    expect(
      [for (final p in out.pages) (p.width.round(), p.height.round())],
      [(300, 400), (400, 300), (300, 400)],
    );
    expect(
      [for (final n in await out.loadOutline()) (n.title, n.dest?.pageNumber)],
      [('Piece 0', 1), ('Piece 1', 2), ('Piece 2', 3)],
    );
    final links = await out.pages.first.loadLinks();
    expect(links.map((l) => l.dest?.pageNumber), [3]);
  });

  test('a piece of a book turned is still only its pages', () async {
    final piece = Library.shared.addItem(book, title: 'Piece', from: 1, to: 2);
    final out = await PdfDocument.openData(
      await assemblePdf(piece, const [
        (source: 'self', page: 1, quarterTurns: 1),
        (source: 'self', page: 2, quarterTurns: 0),
      ]),
    );
    addTearDown(out.dispose);
    expect([for (final p in out.pages) p.width.round()], [400, 300]);
  });
}
