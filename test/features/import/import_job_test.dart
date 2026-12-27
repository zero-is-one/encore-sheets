import 'dart:convert';
import 'dart:typed_data';

import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/library/pdf_sources.dart';
import 'package:encore_sheets/features/import/import_options.dart';
import 'package:encore_sheets/features/import/job/chordpro.dart';
import 'package:encore_sheets/features/import/job/import_fingerprints.dart';
import 'package:encore_sheets/features/import/job/import_job.dart';
import 'package:encore_sheets/features/import/job/import_naming.dart';
import 'package:encore_sheets/features/import/job/import_units.dart';
import 'package:encore_sheets/features/import/job/pdf_title.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/widgets.dart' as pw;

XFile _file(String name, [String body = 'x']) => XFile.fromData(
  Uint8List.fromList(utf8.encode(body)),
  name: name,
  path: name,
);

/// Song [text] printed.
Future<Uint8List> printed(String text) async {
  final sheet = parseSongSheet(text);
  return songSheetPdf(sheet, await SheetText.of(sheet));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('importUnits', () {
    test('joins numbered images in number order', () {
      final units = importUnits([
        _file('song_2.jpg'),
        _file('intro.pdf'),
        _file('song_10.jpg'),
        _file('song_1.jpg'),
        _file('cover.png'),
      ], joinImages: true);
      expect(
        [for (final u in units) u.name],
        ['song', 'intro.pdf', 'cover.png'],
      );
      expect(
        [for (final f in units.first.files) f.name],
        ['song_1.jpg', 'song_2.jpg', 'song_10.jpg'],
      );
      expect(units.first.fileName, 'song.jpg');
    });

    test('joins images numbered in parentheses, as Windows does', () {
      final units = importUnits([
        _file('Bach (10).jpg'),
        _file('Bach (2).jpg'),
        _file('Bach (1).jpg'),
        _file('Bach 2).jpg'),
      ], joinImages: true);
      expect([for (final u in units) u.name], ['Bach', 'Bach 2).jpg']);
      expect(
        [for (final f in units.first.files) f.name],
        ['Bach (1).jpg', 'Bach (2).jpg', 'Bach (10).jpg'],
      );
    });

    test('joins an unnumbered first page to the numbered ones', () {
      final units = importUnits([
        _file('Scan 2.jpeg'),
        _file('cover.png'),
        _file('Scan 1.jpeg'),
        _file('Scan.jpeg'),
        _file('Scan.pdf'),
      ], joinImages: true);
      expect(
        [for (final u in units) u.name],
        ['Scan', 'cover.png', 'Scan.pdf'],
      );
      expect(
        [for (final f in units.first.files) f.name],
        ['Scan.jpeg', 'Scan 1.jpeg', 'Scan 2.jpeg'],
      );
      expect(units.first.fileName, 'Scan.jpeg');
    });

    test('joins Windows’ first page, whose own name may end in a number', () {
      List<List<String>> joined(List<String> names) => [
        for (final u in importUnits([
          for (final n in names) _file(n),
        ], joinImages: true))
          [for (final f in u.files) f.name],
      ];
      expect(joined(['Scan (2).jpg', 'Scan.jpg']), [
        ['Scan.jpg', 'Scan (2).jpg'],
      ]);
      expect(
        joined(['Scan_2025.jpg', 'Scan_2025 (3).jpg', 'Scan_2025 (2).jpg']),
        [
          ['Scan_2025.jpg', 'Scan_2025 (2).jpg', 'Scan_2025 (3).jpg'],
        ],
      );
      // Numbered pages stay together, whatever copies there are.
      expect(joined(['Page 1.jpg', 'Page 2.jpg', 'Page 1 (2).jpg']), [
        ['Page 1.jpg', 'Page 2.jpg'],
        ['Page 1 (2).jpg'],
      ]);
      expect(joined(['Page.jpg', 'Page.png']), [
        ['Page.jpg'],
        ['Page.png'],
      ]);
    });

    test('images from two cloud folders stay apart', () {
      XFile from(String folder, String name) {
        final f = _file(name);
        fileSources[f] = PdfSource(
          origin: PdfOrigin.cloud,
          account: 'a',
          folder: folder,
        );
        return f;
      }

      final bach = [from('Bach', 'page_1.jpg'), from('Bach', 'page_2.jpg')];
      final mozart = [from('Mozart', 'page_1.jpg'), from('Mozart', 'page.jpg')];
      final units = importUnits([
        bach[1],
        mozart[0],
        bach[0],
        mozart[1],
      ], joinImages: true);
      expect(
        [for (final u in units) u.files],
        [bach, mozart.reversed.toList()],
      );
    });

    test('keeps every image apart when joining is off', () {
      final units = importUnits([
        _file('song_1.jpg'),
        _file('song_2.jpg'),
      ], joinImages: false);
      expect(units, hasLength(2));
    });

    test('a lone numbered image stays as it is', () {
      final units = importUnits([_file('page 3.png')], joinImages: true);
      expect(units.single.name, 'page 3.png');
      expect(units.single.joined, isFalse);
    });

    test('kinds come from the extension', () {
      expect(ImportKind.of('a.PDF'), ImportKind.pdf);
      expect(ImportKind.of('scan.tiff'), ImportKind.image);
      expect(ImportKind.of('song.cho'), ImportKind.chordPro);
      expect(ImportKind.of('notes.txt'), ImportKind.text);
      expect(ImportKind.of('take.mp3'), ImportKind.audio);
      expect(ImportKind.of('x.xlsx'), ImportKind.unsupported);
    });
  });

  group('nameFromFile', () {
    test('smart tidies, splits and capitalises', () {
      expect(
        nameFromFile('clair_de_lune - claude debussy.pdf', TitleRule.smart),
        (title: 'Clair De Lune', composer: 'Claude Debussy'),
      );
    });

    test('exact keeps the name as it is', () {
      expect(nameFromFile('clair_de_lune - debussy.pdf', TitleRule.exact), (
        title: 'clair_de_lune - debussy',
        composer: '',
      ));
    });
  });

  group('pdfTitle', () {
    test('reads the information dictionary the trailer names', () {
      const pdf =
          '%PDF-1.4\n1 0 obj << /Type /Catalog >> endobj\n'
          '4 0 obj << /Title (Bookmark one) >> endobj\n'
          '7 0 obj << /Producer (x) /Title (Moonlight \\(Op. 27\\)) >> endobj\n'
          'trailer << /Root 1 0 R /Info 7 0 R >>\n%%EOF';
      expect(
        pdfTitle(Uint8List.fromList(latin1.encode(pdf))),
        'Moonlight (Op. 27)',
      );
    });

    test('decodes UTF-16 hex strings', () {
      const pdf =
          '%PDF-1.4\n3 0 obj << /Title <FEFF00C90074007500640065> >> endobj\n'
          'trailer << /Info 3 0 R >>';
      expect(pdfTitle(Uint8List.fromList(latin1.encode(pdf))), 'Étude');
    });

    test('reads a title the pdf package saved', () async {
      final doc = pw.Document(title: 'Gymnopédie No. 1')
        ..addPage(pw.Page(build: (_) => pw.Text('x')));
      expect(pdfTitle(await doc.save()), 'Gymnopédie No. 1');
    });

    test('null without one', () {
      expect(pdfTitle(Uint8List.fromList(latin1.encode('%PDF-1.4\n'))), isNull);
    });
  });

  group('parseSongSheet', () {
    test('reads directives and lines chords up over the lyrics', () {
      final sheet = parseSongSheet(
        '{title: Amazing Grace}\n{artist: John Newton}\n'
        '# a comment\n[G]Amazing [C]grace\n{soc}\n[D]How sweet\n{eoc}\n',
      );
      expect(sheet.title, 'Amazing Grace');
      expect(sheet.composer, 'John Newton');
      final first = sheet.lines.first as LyricLine;
      expect(first.chords, 'G       C');
      expect(first.lyrics, 'Amazing grace');
      expect((sheet.lines.last as LyricLine).chorus, isTrue);
    });

    test('plain text keeps brackets and still reads a title line', () {
      final sheet = parseSongSheet(
        '{title: Notes}\n[Verse]\nla la',
        chords: false,
      );
      expect(sheet.title, 'Notes');
      expect((sheet.lines.first as LyricLine).lyrics, '[Verse]');
    });

    test('tabs reach the next eighth column, so chords stay in place', () {
      for (final chords in [false, true]) {
        final sheet = parseSongSheet(
          'Am\t\tG\tC\nSing\tme a song\tnow\n',
          chords: chords,
        );
        expect(
          [for (final l in sheet.lines) (l as LyricLine).lyrics],
          ['Am              G       C', 'Sing    me a song       now'],
        );
      }
    });

    test('prints to a PDF', () async {
      final pdf = await printed('[C]Hi ☃');
      expect(latin1.decode(pdf.sublist(0, 5)), '%PDF-');
    });
  });

  test('fingerprints tell file sets apart by content and order', () {
    final a = utf8.encode('a');
    final b = utf8.encode('b');
    expect(
      ImportFingerprints.of([a]),
      ImportFingerprints.of([utf8.encode('a')]),
    );
    expect(ImportFingerprints.of([a, b]), isNot(ImportFingerprints.of([b, a])));
  });

  test('options remember the lasting choices only', () {
    const o = ImportOptions(
      title: 'One off',
      naming: TitleRule.exact,
      autoCrop: true,
      duplicates: DuplicateRule.addAgain,
      after: AfterImport.details,
      groups: ImportGroups(tags: ['Jazz']),
    );
    final back = ImportOptions.fromJson(o.toJson());
    expect(back.naming, TitleRule.exact);
    expect(back.autoCrop, isTrue);
    expect(back.duplicates, DuplicateRule.addAgain);
    expect(back.after, AfterImport.details);
    expect(back.title, '');
    expect(back.groups.tags, isEmpty);
  });

  test('trying again keeps the title typed for the only file', () {
    ImportJob job(int files) => ImportJob(
      [
        for (var i = 0; i < files; i++)
          ImportUnit(ImportKind.pdf, [_file('$i.pdf')]),
      ],
      const ImportOptions(title: 'Minuet'),
      library: Library.sample(),
    );
    final one = job(1);
    expect(one.retry(one.units).options.title, 'Minuet');
    // Of several files, the one left didn't get it the first time either.
    final two = job(2);
    expect(two.retry([two.units.first]).options.title, '');
  });

  test('images named with very long numbers join in order', () {
    final units = importUnits([
      XFile('scan_202612211430221234568.jpg'),
      XFile('scan_202612211430221234567.jpg'),
    ], joinImages: true);
    expect(units.single.files.map((f) => f.name), [
      'scan_202612211430221234567.jpg',
      'scan_202612211430221234568.jpg',
    ]);
  });

  test("a protected PDF's scrambled title isn't read", () {
    const pdf =
        '%PDF-1.4\n7 0 obj << /Title <9C1F03E27AB4> >> endobj\n'
        'trailer << /Root 1 0 R /Info 7 0 R /Encrypt 8 0 R >>\n%%EOF';
    expect(pdfTitle(latin1.encode(pdf)), isNull);
  });
}
