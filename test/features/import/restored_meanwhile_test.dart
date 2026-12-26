import 'dart:io';
import 'dart:typed_data';

import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/library/library_import.dart';
import 'package:encore_sheets/core/models/setlist.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/core/storage/backup.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_model.dart';
import 'package:encore_sheets/features/reader/marks/score_marks.dart';
import 'package:encore_sheets/features/share/score_package.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../helpers/slow_disk.dart';
import 'msb_fixture.dart';

/// Imports a link left running, with another library restored meanwhile. Its
/// scores have the ids the import gave its own.
void main() {
  late Directory tmp;

  setUpAll(pdfrxInitialize);

  setUp(() async {
    tmp = Directory.systemTemp.createTempSync('encore-restored-');
    await AppStorage.init(dir: tmp);
    await Library.load();
  });

  tearDown(() async {
    await AppStorage.flush();
    await Library.close();
    AppStorage.reset();
    ScoreInk.clearCache();
    ScoreMarks.clearCache();
    tmp.deleteSync(recursive: true);
  });

  /// A backup of a library with [count] scores; an empty one is open after.
  Future<Uint8List> backupOf(int count) async {
    final empty = await Backups.create(full: true);
    for (var i = 1; i <= count; i++) {
      await Library.shared.importPdf(
        await fixturePdf(2, label: 'Kept $i'),
        fileName: 'Kept $i.pdf',
        pages: 2,
      );
    }
    final zip = await Backups.create(full: true);
    await Backups.restore(empty);
    ScoreInk.clearCache();
    ScoreMarks.clearCache();
    expect(Library.shared.scores, isEmpty);
    return zip;
  }

  /// The PDFs in the library folder, by name.
  Map<String, List<int>> pdfs() => {
    for (final f in Directory(AppStorage.file('scores').path).listSync())
      if (f is File) f.uri.pathSegments.last: f.readAsBytesSync(),
  };

  test('a setlist file that stops leaves the restored scores alone', () async {
    final zip = await backupOf(3);
    final lib = Library.shared;
    final ids = [
      for (final name in ['A', 'B'])
        (await lib.importPdf(
          await fixturePdf(1, label: name),
          fileName: '$name.pdf',
          pages: 1,
        )).id,
    ];
    final package = await setlistPackage(
      Setlist(id: 'x', name: 'S', meta: '', scoreIds: ids),
    );
    lib.trashScores(ids);
    ids.forEach(lib.eraseFromTrash);
    // As when the library was new: its ids are the restored scores' own.
    await AppStorage.flush();
    AppStorage.remove('score_ids');
    await AppStorage.flush();
    await Library.load();

    Future<void>? restoring;
    final now = Library.shared;
    await expectLater(
      importPackage(
        package,
        cancelled: () {
          // One of the two is in.
          if (now.scores.isNotEmpty) {
            restoring ??= Backups.restore(zip);
          }
          return false;
        },
      ),
      throwsA(isA<LibraryGone>()),
    );
    await restoring;

    expect(
      {for (final s in Library.shared.scores) s.title},
      {'Kept 1', 'Kept 2', 'Kept 3'},
    );
    expect(Library.shared.trash, isEmpty);
    expect(Library.shared.setlists, isEmpty);
    expect(pdfs(), hasLength(3));
  });

  for (final open in [false, true]) {
    test(
      'a PDF put in place as a restore begins is replaced by the '
      "restored one${open ? ', also when the old one is open' : ''}",
      () async {
        final zip = await backupOf(1);
        final lib = Library.shared;
        final s = await lib.importPdf(
          await fixturePdf(1, label: 'Here'),
          fileName: 'Here.pdf',
          pages: 1,
        );
        final edited = await fixturePdf(3, label: 'Edited');
        final disk = SlowDisk('${s.id}.pdf', open: open);
        final writing = disk.run(
          () => lib.replacePdf(s, edited, pageIds: ['a', 'b', 'c']),
        );
        await disk.reached;

        final restoring = Backups.restore(zip);
        // Time to finish, if it doesn't wait.
        await restoring.timeout(const Duration(seconds: 2), onTimeout: () {});
        disk.go();
        await writing.then<void>((_) {}, onError: (_) {});
        await restoring;
        await AppStorage.flush();

        final kept = Library.shared.scores.single;
        expect(kept.title, 'Kept 1');
        expect(kept.id, s.id);
        final doc = await PdfDocument.openData(
          File(Library.pathOf(kept)!).readAsBytesSync(),
        );
        expect(doc.pages, hasLength(2));
        await doc.dispose();
        expect(AppStorage.read('pages/${s.id}'), isNull);
      },
    );
  }
}
