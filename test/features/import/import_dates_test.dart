import 'dart:io';

import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/models/score_section.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/features/import/import_options.dart';
import 'package:encore_sheets/features/import/job/import_job.dart';
import 'package:encore_sheets/features/import/job/import_units.dart';
import 'package:encore_sheets/features/reader/marks/score_marks.dart';
import 'package:encore_sheets/features/sync/local/section_stamper.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:pdfrx/pdfrx.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('what an import finds and fills in is dated as the import', () async {
    await pdfrxInitialize();
    final dir = Directory.systemTemp.createTempSync('encore-import-dates-');
    await AppStorage.init(dir: dir);
    await Library.load();
    SectionStamper.install();
    addTearDown(() async {
      await Library.close();
      AppStorage.reset();
      ScoreMarks.clearCache();
      dir.deleteSync(recursive: true);
    });
    final doc = pw.Document()
      ..addPage(
        pw.Page(
          build: (_) =>
              pw.Outline(name: 'a', title: 'Verse', child: pw.Text('Verse')),
        ),
      );
    final pdf = await doc.save();
    final job = ImportJob(
      [
        ImportUnit(ImportKind.pdf, [
          XFile.fromData(pdf, name: 'song.pdf', path: 'song.pdf'),
        ]),
      ],
      const ImportOptions(
        groups: ImportGroups(genres: ['Folk'], key: 'G'),
      ),
      library: Library.shared,
    );
    final id = (await job.run()).outcomes.single.scores.single.id;
    await AppStorage.flush();

    final s = Library.shared.byId(id);
    expect(s.era, 'Folk');
    expect(ScoreMarks.of(id).bookmarks, hasLength(1));
    expect(s.editedAt(ScoreSection.details), s.editedAt(ScoreSection.document));
  });
}
