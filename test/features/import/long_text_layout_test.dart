import 'package:encore_sheets/features/import/job/chordpro.dart';
import 'package:encore_sheets/features/import/job/docx/docx_model.dart';
import 'package:encore_sheets/features/import/job/docx/docx_pdf.dart';
import 'package:encore_sheets/features/import/job/song_sheet_rows.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:pdfrx/pdfrx.dart';

/// [pdf]'s pages, each as its words.
Future<List<List<String>>> wordsOf(Uint8List pdf) async {
  final doc = await PdfDocument.openData(pdf);
  final pages = [
    for (final p in doc.pages)
      ((await p.loadText())?.fullText ?? '')
          .split(RegExp(r'\s+'))
          .where((w) => w.isNotEmpty)
          .toList(),
  ];
  await doc.dispose();
  return pages;
}

/// [count] different words.
List<String> words(int count) => [for (var i = 0; i < count; i++) 'w${i}x'];

DocxDocument document(List<DocBlock> blocks) => DocxDocument(
  title: '',
  pageWidth: 595,
  pageHeight: 842,
  margins: const DocMargins(72, 72, 72, 72),
  blocks: blocks,
);

DocParagraph paragraph(
  String text, {
  DocRunStyle style = const DocRunStyle(),
}) => DocParagraph([DocText(text, style)], markStyle: style);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(pdfrxInitialize);

  Future<List<List<String>>> song(String text, {bool chords = true}) async {
    final sheet = parseSongSheet(text, chords: chords);
    return wordsOf(await songSheetPdf(sheet, await SheetText.of(sheet)));
  }

  test('a text line longer than a page is printed whole', () async {
    final all = words(3000);
    for (final text in [
      all.join(' '),
      '{comment: ${all.join(' ')}}',
      '{title: ${all.join(' ')}}\nla',
    ]) {
      final pages = await song(text);
      expect(pages.length, inInclusiveRange(2, 40));
      expect(pages.expand((p) => p).where((w) => w != 'la'), all);
    }
    expect((await song(all.join(' '), chords: false)).expand((p) => p), all);
  });

  test('a long line without spaces is printed whole', () async {
    final all = words(2000).join();
    expect((await song(all)).expand((p) => p).join(), all);
  });

  test('a long line the fonts lack is drawn in pieces', () async {
    for (final s in ['さ' * 6000, '[C]${'さく ' * 1500}', '{c: ${'さ' * 6000}}']) {
      final sheet = parseSongSheet(s);
      final pdf = await songSheetPdf(sheet, await SheetText.of(sheet));
      final doc = await PdfDocument.openData(pdf);
      expect(doc.pages.length, inInclusiveRange(2, 40));
      await doc.dispose();
    }
  });

  test('each row of a long line has its own chords over it', () async {
    final line = [for (var i = 0; i < 20; i++) '[C$i]word$i and${i}more ']
        .join();
    final all = (await song(line)).single;
    for (var i = 0; i < 20; i++) {
      // Its chord comes just before the row it's in, not a row late.
      expect(all.indexOf('C$i'), lessThan(all.indexOf('word$i')));
      if (i > 5) {
        expect(all.indexOf('C$i'), greaterThan(all.indexOf('word${i - 6}')));
      }
    }
  });

  test('rows keep every character and whole chords', () {
    final sheet = parseSongSheet(
      [for (var i = 0; i < 40; i++) '[Bbmaj$i]la$i lo ng'].join(' '),
    );
    final line = sheet.lines.single as LyricLine;
    final rows = lyricRows(line, 30);
    expect(rows.map((r) => r.lyrics).join(), line.lyrics);
    for (final r in rows) {
      expect(r.lyrics.length, lessThanOrEqualTo(30));
      expect(r.chords.length, lessThanOrEqualTo(30));
    }
    List<String> chords(String s) => s.trim().split(RegExp(r'\s+'));
    expect([
      for (final r in rows)
        if (r.chords.trim().isNotEmpty) ...chords(r.chords),
    ], chords(line.chords));
    expect(lyricRows(const LyricLine('short'), 30).single.lyrics, 'short');
    expect(textPieces('ab🎵cd', 3), ['ab', '🎵c', 'd']);
  });

  group('Word', () {
    Future<List<List<String>>> printed(List<DocBlock> blocks) async =>
        wordsOf(await docxPdf(document(blocks), await DocxFonts.load()));

    test('a table cell or list item taller than a page prints whole', () async {
      final all = words(3000);
      for (final block in [
        DocTable(
          const [100],
          [
            [
              DocCell([paragraph(all.join(' '))]),
            ],
          ],
        ),
        DocTable(
          const [100, 100],
          [
            [
              DocCell([for (final w in all.take(300)) paragraph(w)]),
              const DocCell([]),
            ],
          ],
        ),
        DocParagraph([DocText(all.join(' '), const DocRunStyle())], label: '•'),
      ]) {
        final pages = await printed([block]);
        expect(pages.length, inInclusiveRange(2, 60));
        final got = [
          for (final w in pages.expand((p) => p))
            if (w != '•') w,
        ];
        expect(got, all.take(got.length > 300 ? 3000 : 300));
      }
    });

    test('a line taller than a page is made smaller', () async {
      final pages = await printed([
        paragraph('Huge', style: const DocRunStyle(size: 1600)),
        paragraph('after'),
      ]);
      expect(pages.expand((p) => p), contains('after'));
      expect(pages.length, lessThan(5));
    });

    test('a full-page picture leaves room for the space above it', () async {
      final png = img.encodePng(img.Image(width: 40, height: 80));
      final pages = await printed([
        DocParagraph(
          [DocImage(png, 400, 800)],
          spaceBefore: 60,
          spaceAfter: 60,
        ),
      ]);
      expect(pages, hasLength(1));
    });
  });
}
