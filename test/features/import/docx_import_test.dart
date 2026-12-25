import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:encore_sheets/features/import/job/docx/docx_model.dart';
import 'package:encore_sheets/features/import/job/docx/docx_numbering.dart';
import 'package:encore_sheets/features/import/job/docx/docx_parse.dart';
import 'package:encore_sheets/features/import/job/docx/docx_pdf.dart';
import 'package:encore_sheets/features/import/job/docx/docx_pictures.dart';
import 'package:encore_sheets/features/import/job/import_readers.dart';
import 'package:encore_sheets/features/import/job/import_report.dart';
import 'package:encore_sheets/features/import/job/import_units.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:pdfrx/pdfrx.dart';
import 'package:xml/xml.dart';

const _w =
    'xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main" '
    'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships" '
    'xmlns:wp="http://schemas.openxmlformats.org/drawingml/2006/wordprocessingDrawing" '
    'xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main"';

const _rels =
    '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
    '<Relationship Id="rId1" '
    'Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" '
    'Target="word/document.xml"/></Relationships>';

const _styles =
    '<w:styles $_w>'
    '<w:docDefaults><w:rPrDefault><w:rPr><w:sz w:val="22"/></w:rPr></w:rPrDefault>'
    '<w:pPrDefault><w:pPr><w:spacing w:after="160"/></w:pPr></w:pPrDefault></w:docDefaults>'
    '<w:style w:type="paragraph" w:default="1" w:styleId="Normal"><w:name w:val="Normal"/></w:style>'
    '<w:style w:type="paragraph" w:styleId="Title"><w:name w:val="Title"/>'
    '<w:basedOn w:val="Normal"/><w:rPr><w:b/><w:sz w:val="56"/></w:rPr></w:style>'
    '<w:style w:type="paragraph" w:styleId="ListParagraph"><w:name w:val="List Paragraph"/>'
    '<w:pPr><w:contextualSpacing/></w:pPr></w:style>'
    '<w:style w:type="table" w:styleId="TableGrid"><w:name w:val="Table Grid"/>'
    '<w:tblPr><w:tblBorders><w:top w:val="single"/></w:tblBorders></w:tblPr></w:style>'
    '</w:styles>';

const _numbering =
    '<w:numbering $_w>'
    '<w:abstractNum w:abstractNumId="0">'
    '<w:lvl w:ilvl="0"><w:start w:val="1"/><w:numFmt w:val="decimal"/>'
    '<w:lvlText w:val="%1."/><w:pPr><w:ind w:left="720" w:hanging="360"/></w:pPr></w:lvl>'
    '<w:lvl w:ilvl="1"><w:start w:val="1"/><w:numFmt w:val="lowerLetter"/>'
    '<w:lvlText w:val="%1.%2)"/></w:lvl></w:abstractNum>'
    '<w:abstractNum w:abstractNumId="1"><w:lvl w:ilvl="0"><w:numFmt w:val="bullet"/>'
    '<w:lvlText w:val=""/></w:lvl></w:abstractNum>'
    '<w:num w:numId="1"><w:abstractNumId w:val="0"/></w:num>'
    '<w:num w:numId="2"><w:abstractNumId w:val="1"/></w:num>'
    '</w:numbering>';

/// A .docx whose body is [body], with styles, numbering and [media].
Uint8List docx(
  String body, {
  String? title,
  Map<String, List<int>> media = const {},
}) {
  final docRels = StringBuffer(
    '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
    '<Relationship Id="rS" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" Target="styles.xml"/>'
    '<Relationship Id="rN" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/numbering" Target="numbering.xml"/>',
  );
  for (final name in media.keys) {
    docRels.write(
      '<Relationship Id="$name" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/image" Target="media/$name.png"/>',
    );
  }
  docRels.write('</Relationships>');
  final files = <String, List<int>>{
    '_rels/.rels': utf8.encode(_rels),
    'word/document.xml': utf8.encode(
      '<w:document $_w><w:body>$body'
      '<w:sectPr><w:pgSz w:w="11906" w:h="16838"/>'
      '<w:pgMar w:top="1440" w:right="1440" w:bottom="1440" w:left="1440"/></w:sectPr>'
      '</w:body></w:document>',
    ),
    'word/_rels/document.xml.rels': utf8.encode(docRels.toString()),
    'word/styles.xml': utf8.encode(_styles),
    'word/numbering.xml': utf8.encode(_numbering),
    if (title != null)
      'docProps/core.xml': utf8.encode(
        '<cp:coreProperties xmlns:cp="http://schemas.openxmlformats.org/package/2006/metadata/core-properties" '
        'xmlns:dc="http://purl.org/dc/elements/1.1/"><dc:title>$title</dc:title></cp:coreProperties>',
      ),
    for (final MapEntry(:key, :value) in media.entries)
      'word/media/$key.png': value,
  };
  final archive = Archive();
  for (final MapEntry(:key, :value) in files.entries) {
    archive.addFile(ArchiveFile(key, value.length, value));
  }
  return Uint8List.fromList(ZipEncoder().encode(archive));
}

String p(String text, {String pPr = '', String rPr = ''}) =>
    '<w:p><w:pPr>$pPr</w:pPr><w:r><w:rPr>$rPr</w:rPr>'
    '<w:t xml:space="preserve">$text</w:t></w:r></w:p>';

String listItem(String text, int numId, [int level = 0]) => p(
  text,
  pPr:
      '<w:pStyle w:val="ListParagraph"/><w:numPr><w:ilvl w:val="$level"/>'
      '<w:numId w:val="$numId"/></w:numPr>',
);

List<DocParagraph> paragraphs(DocxDocument d) =>
    d.blocks.whereType<DocParagraph>().toList();

String textOf(DocParagraph p) =>
    p.inlines.whereType<DocText>().map((t) => t.text).join();

void main() {
  setUpAll(pdfrxInitialize);

  group('parseDocx', () {
    test('reads text, run styles, page size and the title', () {
      final d = parseDocx(
        docx(
          '${p('Danny Boy', pPr: '<w:pStyle w:val="Title"/>')}'
          '<w:p><w:pPr><w:jc w:val="center"/></w:pPr>'
          '<w:r><w:t xml:space="preserve">Oh </w:t></w:r>'
          '<w:r><w:rPr><w:b/><w:i/><w:color w:val="FF0000"/></w:rPr>'
          '<w:t>Danny</w:t></w:r>'
          '<w:r><w:rPr><w:vanish/></w:rPr><w:t>hidden</w:t></w:r>'
          '<w:del><w:r><w:delText>gone</w:delText></w:r></w:del></w:p>',
        ),
      );
      expect(d.title, 'Danny Boy');
      expect(d.pageWidth, closeTo(595.3, 0.1));
      expect(d.margins.left, 72);
      final [title, line] = paragraphs(d);
      final titleRun = title.inlines.single as DocText;
      expect(titleRun.style.bold, isTrue);
      expect(titleRun.style.size, 28);
      expect(line.align, DocAlign.center);
      expect(textOf(line), 'Oh Danny');
      final danny = line.inlines[1] as DocText;
      expect(danny.style.italic, isTrue);
      expect(danny.style.color, 0xFF0000);
      expect(danny.style.size, 11);
      expect(line.spaceAfter, 8);
    });

    test('the document properties title wins', () {
      final d = parseDocx(
        docx(p('Heading', pPr: '<w:pStyle w:val="Title"/>'), title: 'Real'),
      );
      expect(d.title, 'Real');
    });

    test('numbers and bullets list items, with nested counters', () {
      final d = parseDocx(
        docx(
          listItem('one', 1) +
              listItem('two', 1) +
              listItem('two a', 1, 1) +
              listItem('two b', 1, 1) +
              listItem('three', 1) +
              listItem('dot', 2),
        ),
      );
      expect(paragraphs(d).map((p) => p.label), [
        '1.',
        '2.',
        '2.a)',
        '2.b)',
        '3.',
        '•',
      ]);
      final first = paragraphs(d).first;
      expect(first.indentLeft, 36);
      expect(first.firstLine, -18);
      // Contextual spacing: no gap between items of one style.
      expect(first.spaceAfter, 0);
      expect(paragraphs(d)[1].spaceBefore, 0);
    });

    test('splits a paragraph at a page break', () {
      final d = parseDocx(
        docx(
          '<w:p><w:r><w:t>Verse</w:t><w:br w:type="page"/>'
          '<w:t>Chorus</w:t></w:r></w:p>',
        ),
      );
      expect(d.blocks, hasLength(3));
      expect(d.blocks[1], isA<DocPageBreak>());
      expect(textOf(d.blocks[2] as DocParagraph), 'Chorus');
    });

    test('keeps words with a phonetic guide', () {
      final d = parseDocx(
        docx(
          '<w:p><w:r><w:t>赤</w:t></w:r>'
          '<w:r><w:ruby><w:rubyPr/><w:rt><w:r><w:t>とんぼ</w:t></w:r></w:rt>'
          '<w:rubyBase><w:r><w:t>蜻蛉</w:t></w:r></w:rubyBase></w:ruby></w:r>'
          '<w:r><w:t>の歌</w:t></w:r></w:p>',
        ),
      );
      expect(textOf(paragraphs(d).single), '赤蜻蛉の歌');
    });

    /// A paragraph ending a section that starts as [type] says.
    String sectionEnd(String text, [String? type]) => p(
      text,
      pPr:
          '<w:sectPr>${type == null ? '' : '<w:type w:val="$type"/>'}</w:sectPr>',
    );

    /// The text of each page.
    List<String> pagesOf(String body) {
      final pages = [''];
      for (final b in parseDocx(docx(body)).blocks) {
        if (b is DocPageBreak) {
          pages.add('');
        } else {
          pages.last += textOf(b as DocParagraph);
        }
      }
      return pages;
    }

    test('starts a page at a section break', () {
      expect(
        pagesOf(
          '${sectionEnd('One')}${sectionEnd('Two', 'oddPage')}'
          '${sectionEnd('Three', 'evenPage')}${p('Four')}',
        ),
        ['One', 'Two', 'Three', 'Four'],
      );
    });

    test('a continuous section stays on the page', () {
      // The type is of the section it ends, not of the next.
      expect(
        pagesOf(
          '${sectionEnd('One')}${sectionEnd('Two', 'continuous')}${p('Three')}',
        ),
        ['OneTwo', 'Three'],
      );
    });

    test('a page break beside a section break makes no empty page', () {
      const breaks = '<w:pageBreakBefore/>';
      expect(
        pagesOf('${sectionEnd('One')}${p('Two', pPr: breaks)}${p('Three')}'),
        ['One', 'TwoThree'],
      );
    });

    test('reads tables with spans and the style\'s borders', () {
      final d = parseDocx(
        docx(
          '<w:tbl><w:tblPr><w:tblStyle w:val="TableGrid"/></w:tblPr>'
          '<w:tblGrid><w:gridCol w:w="2000"/><w:gridCol w:w="4000"/></w:tblGrid>'
          '<w:tr><w:tc><w:tcPr><w:gridSpan w:val="2"/></w:tcPr>${p('G')}</w:tc></w:tr>'
          '<w:tr><w:tc>${p('C')}</w:tc><w:tc>${p('D')}</w:tc></w:tr></w:tbl>',
        ),
      );
      final t = d.blocks.single as DocTable;
      expect(t.columns, [100, 200]);
      expect(t.borders, isTrue);
      expect(t.rows.first.single.span, 2);
      expect(textOf(t.rows.last.last.blocks.single as DocParagraph), 'D');
    });

    test('reads table rows and cells inside content controls', () {
      String cell(String t) => '<w:tc>${p(t)}</w:tc>';
      String control(String x) =>
          '<w:sdt><w:sdtPr/><w:sdtContent>$x</w:sdtContent></w:sdt>';
      final d = parseDocx(
        docx(
          '<w:tbl><w:tr>${cell('A')}${control(cell('B'))}${cell('C')}</w:tr>'
          '${control('<w:tr>${cell('D')}</w:tr>')}</w:tbl>',
        ),
      );
      final t = d.blocks.single as DocTable;
      expect(
        [
          for (final row in t.rows)
            [for (final c in row) textOf(c.blocks.single as DocParagraph)]
                .join(),
        ],
        ['ABC', 'D'],
      );
    });

    test('reads a picture at its size', () {
      final png = img.encodePng(img.Image(width: 4, height: 2));
      final d = parseDocx(
        docx(
          '<w:p><w:r><w:drawing><wp:inline><wp:extent cx="1270000" cy="635000"/>'
          '<a:graphic><a:graphicData><a:blip r:embed="pic1"/></a:graphicData>'
          '</a:graphic></wp:inline></w:drawing></w:r></w:p>',
          media: {'pic1': png},
        ),
      );
      final image = paragraphs(d).single.inlines.single as DocImage;
      expect(image.width, 100);
      expect(image.height, 50);
    });

    test('rejects a file that is not a zip', () {
      expect(
        () => parseDocx(Uint8List.fromList(utf8.encode('hello'))),
        throwsA(isA<DocxFormatException>()),
      );
    });
  });

  test('a list can start at 0', () {
    final list = DocxNumbering.parse(
      XmlDocument.parse(
        '<w:numbering $_w><w:abstractNum w:abstractNumId="0"><w:lvl w:ilvl="0">'
        '<w:start w:val="0"/><w:numFmt w:val="decimal"/><w:lvlText w:val="%1."/>'
        '</w:lvl></w:abstractNum>'
        '<w:num w:numId="1"><w:abstractNumId w:val="0"/></w:num></w:numbering>',
      ),
    );
    expect(
      [for (var i = 0; i < 3; i++) list.next(1, 0)!.label],
      ['0.', '1.', '2.'],
    );
  });

  test('formats list numbers as Word does', () {
    expect(formatNumber(4, 'upperRoman'), 'IV');
    expect(formatNumber(1994, 'lowerRoman'), 'mcmxciv');
    expect(formatNumber(28, 'lowerLetter'), 'bb');
    expect(formatNumber(3, 'decimalZero'), '03');
  });

  group('import', () {
    test('a .docx is a Word document', () {
      expect(ImportKind.of('Lyrics.DOCX'), ImportKind.word);
      expect(ImportKind.of('old.doc'), ImportKind.unsupported);
      expect(ImportKind.importable, contains('docx'));
    });

    test('prints to a PDF with the document title', () async {
      final bytes = docx(
        '${p('Amazing Grace', pPr: '<w:pStyle w:val="Title"/>')}'
        '${listItem('[G]Amazing [B♭]grace ☃ →', 2)}'
        '<w:tbl><w:tblGrid><w:gridCol w:w="4000"/></w:tblGrid>'
        '<w:tr><w:tc>${p('cell')}</w:tc></w:tr></w:tbl>',
      );
      final read = (await readUnits(
        ImportUnit(ImportKind.word, [XFile.fromData(bytes, name: 'g.docx')]),
      )).single;
      expect(read.title, 'Amazing Grace');
      expect(latin1.decode(read.pdf.sublist(0, 5)), '%PDF-');
    });

    test('a document with nothing in it is empty', () async {
      final unit = ImportUnit(ImportKind.word, [
        XFile.fromData(docx(p(' ')), name: 'blank.docx'),
      ]);
      await expectLater(
        readUnits(unit),
        throwsA(
          isA<ImportFailure>().having(
            (f) => f.problem,
            'problem',
            ImportProblem.empty,
          ),
        ),
      );
    });

    test('a broken file is unreadable', () async {
      final unit = ImportUnit(ImportKind.word, [
        XFile.fromData(Uint8List.fromList([1, 2, 3]), name: 'x.docx'),
      ]);
      await expectLater(
        readUnits(unit),
        throwsA(
          isA<ImportFailure>().having(
            (f) => f.problem,
            'problem',
            ImportProblem.unreadable,
          ),
        ),
      );
    });

    test('a damaged picture is left out, the rest is imported', () async {
      final whole = img.Image(width: 400, height: 300);
      for (final p in whole) {
        p.setRgb(p.x * 7 % 256, p.y * 5 % 256, p.x * p.y % 256);
      }
      String drawing(String id) =>
          '<w:p><w:r><w:drawing><wp:inline>'
          '<wp:extent cx="1270000" cy="635000"/><a:graphic><a:graphicData>'
          '<a:blip r:embed="$id"/></a:graphicData></a:graphic></wp:inline>'
          '</w:drawing></w:r></w:p>';
      final png = img.encodePng(whole);
      final bytes = docx(
        '${p('Amazing Grace')}${drawing('png')}${drawing('jpg')}'
        '${drawing('good')}',
        media: {
          // Cut short: in the picture itself, and before it says its size.
          'png': png.sublist(0, png.length ~/ 2),
          'jpg': img.encodeJpg(whole).sublist(0, 30),
          'good': png,
        },
      );
      expect(
        paragraphs(parseDocx(bytes))
            .expand((p) => p.inlines)
            .whereType<DocImage>(),
        hasLength(1),
      );
      final read = (await readUnits(
        ImportUnit(ImportKind.word, [XFile.fromData(bytes, name: 'g.docx')]),
      )).single;
      expect(latin1.decode(read.pdf.sublist(0, 5)), '%PDF-');
    });

    test('a cropped picture shows only the part kept', () async {
      // Green along the top, below it red on the left and blue on the
      // right: the crop keeps the blue.
      final picture = img.Image(width: 400, height: 200);
      for (final p in picture) {
        final (r, g, b) = p.y < 50
            ? (0, 255, 0)
            : p.x < 200
            ? (255, 0, 0)
            : (0, 0, 255);
        p.setRgb(r, g, b);
      }
      const drawing =
          '<w:drawing><wp:inline><wp:extent cx="1270000" cy="1270000"/>'
          '<a:graphic><a:graphicData><a:blipFill><a:blip r:embed="pic1"/>'
          '<a:srcRect l="50000" t="25000"/></a:blipFill></a:graphicData>'
          '</a:graphic></wp:inline></w:drawing>';
      const old =
          '<w:pict><v:shape xmlns:v="urn:schemas-microsoft-com:vml" '
          'style="width:100pt;height:100pt"><v:imagedata r:id="pic1" '
          'cropleft="32768f" croptop=".25"/></v:shape></w:pict>';
      for (final content in [drawing, old]) {
        final pdf = await docxPdf(
          parseDocx(
            docx(
              '<w:p><w:r>$content</w:r></w:p>',
              media: {'pic1': img.encodePng(picture)},
            ),
          ),
          await DocxFonts.load(),
        );
        final doc = await PdfDocument.openData(pdf);
        addTearDown(doc.dispose);
        final page = await doc.pages.first.render(
          fullWidth: doc.pages.first.width,
          fullHeight: doc.pages.first.height,
          backgroundColor: 0xFFFFFFFF,
        );
        addTearDown(page!.dispose);
        (int, int, int) at(int x, int y) {
          final o = (y * page.width + x) * 4;
          final [b, g, r] = page.pixels.sublist(o, o + 3);
          return (r, g, b);
        }

        // How far the picture reaches on the white paper.
        var (left, top, right, bottom) = (9999, 9999, 0, 0);
        for (var y = 0; y < page.height; y++) {
          for (var x = 0; x < page.width; x++) {
            final (r, g, b) = at(x, y);
            if (r > 200 && g > 200 && b > 200) continue;
            if (x < left) left = x;
            if (x > right) right = x;
            if (y < top) top = y;
            if (y > bottom) bottom = y;
          }
        }
        // Its edges are blurred with what's cut off.
        for (final x in [left + 3, right - 3]) {
          for (final y in [top + 3, bottom - 3]) {
            expect(at(x, y), (0, 0, 255), reason: '$content at $x, $y');
          }
        }
        expect(right - left, closeTo(100, 2));
        expect(bottom - top, closeTo(100, 2));
      }
    });

    test('a long document runs over several pages', () async {
      final body = List.generate(200, (i) => p('Line $i of the song')).join();
      final pdf = await docxPdf(parseDocx(docx(body)), await DocxFonts.load());
      final pages = RegExp(r'/Type\s*/Page(?!s)')
          .allMatches(latin1.decode(pdf));
      expect(pages.length, greaterThan(1));
    });
  });

  testWidgets('text in other scripts is drawn, the rest stays text', (
    tester,
  ) async {
    final doc = parseDocx(docx(p('Amazing Grace') + p('奇異恩典') + p('שלום')));
    final drawn = (await tester.runAsync(() => withDrawnText(doc)))!;
    final [plain, chinese, hebrew] = paragraphs(drawn);
    expect(textOf(plain), 'Amazing Grace');
    expect(chinese.inlines.single, isA<DocPicture>());
    expect(chinese.align, DocAlign.left);
    expect(hebrew.inlines.single, isA<DocPicture>());
    expect(hebrew.align, DocAlign.right);
  });
}
