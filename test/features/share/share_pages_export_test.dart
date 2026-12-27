import 'dart:io';
import 'dart:typed_data';

import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/library/library_import.dart';
import 'package:encore_sheets/core/models/score.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_model.dart';
import 'package:encore_sheets/features/reader/marks/score_marks.dart';
import 'package:encore_sheets/features/share/score_package.dart';
import 'package:encore_sheets/features/share/share_export.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdf/pdf.dart' show PdfColor, PdfPageFormat;
import 'package:pdf/widgets.dart' as pw;
import 'package:pdfrx/pdfrx.dart';

/// Six blank pages, told apart by their width: 100, 110, … 150.
Future<Uint8List> _sixPages() {
  final doc = pw.Document();
  for (var i = 0; i < 6; i++) {
    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat(100.0 + i * 10, 200),
        build: (_) => pw.SizedBox(),
      ),
    );
  }
  return doc.save();
}

/// A red line across page [page] (0-based) of [s].
void _mark(Score s, int page) => ScoreInk.of(s.id).add(
  page,
  const InkItem(
    kind: InkKind.pen,
    layer: 0,
    color: Color(0xFFFF0000),
    width: 8,
    points: [Offset(0.1, 0.5), Offset(0.9, 0.5)],
  ),
);

/// Each page of [pdf]: its width, and whether there's red ink on it.
Future<List<(int, bool)>> _read(Uint8List pdf) async {
  final doc = await PdfDocument.openData(pdf);
  try {
    final out = <(int, bool)>[];
    for (final page in doc.pages) {
      final img = (await page.render(backgroundColor: 0xFFFFFFFF))!;
      final px = img.pixels;
      // BGRA.
      final red = [
        for (var i = 0; i < px.length; i += 4)
          if (px[i + 2] > 180 && px[i] < 140) i,
      ].isNotEmpty;
      out.add((page.width.round(), red));
      img.dispose();
    }
    return out;
  } finally {
    await doc.dispose();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tmp;
  late Score book;

  setUpAll(() => pdfrxInitialize());

  setUp(() async {
    tmp = Directory.systemTemp.createTempSync('encore-share-pages-');
    await AppStorage.init(dir: tmp);
    await Library.load();
    book = await Library.shared.importPdf(
      await _sixPages(),
      fileName: 'book.pdf',
    );
  });

  tearDown(() async {
    await AppStorage.flush();
    await Library.close();
    AppStorage.reset();
    ScoreInk.clearCache();
    ScoreMarks.clearCache();
    tmp.deleteSync(recursive: true);
  });

  test('some pages go out, each with its own markings', () async {
    _mark(book, 3);
    const pages = (from: 2, to: 3);
    expect(await _read(await markedPdf(book, pages: pages)), [
      (120, false),
      (130, true),
    ]);
    expect(await _read(await scorePdfBytes(book, pages: pages)), [
      (120, false),
      (130, false),
    ]);
  });

  test('a separate piece counts from its own first page', () async {
    final piece = Library.shared.addItem(book, title: 'Piece', from: 2, to: 4);
    _mark(piece, 1);
    const second = (from: 1, to: 1);
    expect(await _read(await markedPdf(piece, pages: second)), [(130, true)]);
    expect(await _read(await scorePdfBytes(piece, pages: second)), [
      (130, false),
    ]);
    // Whole, it's only its own pages, not the book's.
    expect(await _read(await scorePdfBytes(piece)), hasLength(3));
    // Asked past its end, it stays inside the piece.
    expect(await _read(await scorePdfBytes(piece, pages: (from: 1, to: 9))), [
      (130, false),
      (140, false),
    ]);
  });

  test('a huge page is drawn smaller, and stays its size', () async {
    final doc = pw.Document()
      ..addPage(
        pw.Page(
          pageFormat: const PdfPageFormat(2550, 3300),
          build: (_) => pw.SizedBox(),
        ),
      );
    final scan = await Library.shared.importPdf(
      await doc.save(),
      fileName: 'scan.pdf',
    );
    final out = await PdfDocument.openData(await markedPdf(scan));
    addTearDown(out.dispose);
    final page = out.pages.single;
    expect((page.width, page.height), (2550, 3300));
    expect(inkPageSize(page, 150), (width: 2705, height: 3500));
    final png = await pageWithInk(page, ScoreInk.of(scan.id), 0);
    // Its header says how big it is.
    final head = ByteData.sublistView(png, 16, 24);
    expect((head.getUint32(0), head.getUint32(4)), (2705, 3500));
  });

  test('an ordinary page is drawn at the dpi asked for', () async {
    final doc = await PdfDocument.openData(await _sixPages());
    addTearDown(doc.dispose);
    expect(inkPageSize(doc.pages.first, 150), (width: 208, height: 417));
  });

  test('only the picked layers are drawn', () async {
    _mark(book, 1);
    Future<bool> red(Set<int>? layers) async =>
        (await _read(await markedPdf(book, layers: layers)))[1].$2;
    expect(await red(null), isTrue);
    expect(await red({0}), isTrue);
    expect(await red({7}), isFalse);
  });

  test('without a marking on it, a score goes out as its own PDF', () async {
    _mark(book, 1);
    // The printed pages, not pictures of them.
    expect(
      await scorePdf(book, layers: const {}, pasted: true),
      await scorePdfBytes(book),
    );
    final marked = await scorePdf(book, layers: const {0}, pasted: false);
    expect((await _read(marked))[1], (110, true));
  });

  test('cut music stays when it is left out of the markings', () async {
    final doc = pw.Document()
      ..addPage(
        pw.Page(
          pageFormat: const PdfPageFormat(100, 200),
          build: (_) => pw.Container(color: const PdfColor(1, 0, 0)),
        ),
      );
    final red = await Library.shared.importPdf(
      await doc.save(),
      fileName: 'red.pdf',
    );
    ScoreMarks.of(red.id).cuts
        .add((page: 0, rect: const Rect.fromLTWH(0, 0, 1, 1)));
    Future<bool> shows({required bool pasted}) async =>
        (await _read(await scorePdf(red, layers: const {}, pasted: pasted)))
            .single
            .$2;
    expect(await shows(pasted: false), isTrue);
    expect(await shows(pasted: true), isFalse);
  });

  test('several scores in one PDF, in order, each with its markings', () async {
    final piece = Library.shared.addItem(book, title: 'Piece', from: 2, to: 3);
    _mark(piece, 1);
    final out = await scoresPdf(
      [piece, book, piece],
      layers: const {0},
      pasted: true,
    );
    final pages = await _read(out);
    expect(pages, hasLength(10));
    expect(pages.take(3), [(120, false), (130, true), (100, false)]);
    expect(pages.last, (130, true));
  });
}
