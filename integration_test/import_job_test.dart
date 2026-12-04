// The import job end to end with the real PDF engine (page counts,
// outlines, margin trimming), which unit tests can't load. Run with
// `fvm flutter test integration_test/import_job_test.dart -d windows`
// (or any device id).
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/features/import/import_options.dart';
import 'package:encore_sheets/features/import/job/import_job.dart';
import 'package:encore_sheets/features/import/job/import_report.dart';
import 'package:encore_sheets/features/import/job/import_units.dart';
import 'package:encore_sheets/features/reader/marks/score_marks.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:integration_test/integration_test.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:pdfrx/pdfrx.dart';

XFile _file(String name, List<int> bytes) =>
    XFile.fromData(Uint8List.fromList(bytes), name: name, path: name);

/// Two A4 pages with a small box of "music" in the middle, an outline
/// entry on each, and a saved title.
Future<Uint8List> _book() {
  final doc = pw.Document(title: 'Saved Title');
  for (final name in ['First', 'Second']) {
    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        build: (_) => pw.Center(
          child: pw.Outline(
            name: name,
            title: name,
            child: pw.Container(
              width: 200,
              height: 120,
              color: PdfColors.black,
            ),
          ),
        ),
      ),
    );
  }
  return doc.save();
}

Uint8List _tiff() {
  final image = img.Image(width: 40, height: 60)
    ..clear(img.ColorRgb8(255, 255, 255));
  return img.encodeTiff(image);
}

Uint8List _png() => img.encodePng(
  img.Image(width: 40, height: 60)..clear(img.ColorRgb8(200, 200, 200)),
);

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('imports every kind, reporting each file', (tester) async {
    await pdfrxFlutterInitialize();
    final dir = await Directory.systemTemp.createTemp('encore-import-');
    addTearDown(() => dir.delete(recursive: true));
    await AppStorage.init(dir: dir);
    Library.shared = Library.sample();
    final library = Library.shared;
    final setlist = library.setlists.first;

    final book = await _book();
    final files = [
      _file('clair_de_lune - debussy.pdf', book),
      _file('song_1.png', _png()),
      _file('song_2.tiff', _tiff()),
      _file('grace.cho', utf8.encode('{title: Amazing Grace}\n[G]Amazing')),
      _file('broken.pdf', utf8.encode('not a pdf at all')),
      _file('empty.pdf', const []),
      _file('take.mp3', const [1, 2, 3]),
    ];
    const options = ImportOptions(
      autoCrop: true,
      groups: ImportGroups(tags: ['New'], genres: ['Impressionist']),
    );
    final units = importUnits(files, joinImages: true);
    final job = ImportJob(
      units,
      options.copyWith(groups: options.groups.copyWith(setlists: [setlist.id])),
    );
    final report = await job.run();

    expect(report.total, 6);
    expect(report.succeeded, 3);
    expect(
      {for (final o in report.problems) o.name: o.problem},
      {
        'broken.pdf': ImportProblem.unreadable,
        'empty.pdf': ImportProblem.empty,
        'take.mp3': ImportProblem.audio,
      },
    );

    final [pdf, images, sheet] = report.added;
    expect(pdf.title, 'Clair De Lune');
    expect(pdf.composer, 'Debussy');
    expect(pdf.pages, 2);
    expect(pdf.tags, ['New']);
    expect(pdf.era, 'Impressionist');
    expect(images.title, 'Song');
    expect(images.pages, 2);
    expect(sheet.title, 'Amazing Grace');
    expect(
      library.setlistById(setlist.id)!.scoreIds,
      containsAll([pdf.id, images.id, sheet.id]),
    );

    final marks = ScoreMarks.of(pdf.id);
    expect([for (final b in marks.bookmarks) b.title], ['First', 'Second']);
    expect(marks.crops.keys, [0, 1]);
    final crop = marks.crops[0]!;
    expect(crop.width, lessThan(0.6));
    expect(crop.height, lessThan(0.3));

    // The same PDF again is skipped, unless asked to add it again; its
    // saved title is used when asked for.
    final again = await ImportJob([
      ImportUnit(ImportKind.pdf, [_file('copy.pdf', book)]),
    ], const ImportOptions()).run();
    expect(again.problems.single.problem, ImportProblem.duplicate);
    final added = await ImportJob(
      [
        ImportUnit(ImportKind.pdf, [_file('copy.pdf', book)]),
      ],
      const ImportOptions(duplicates: DuplicateRule.addAgain, pdfTitle: true),
    ).run();
    expect(added.added.single.title, 'Saved Title');
  });
}
