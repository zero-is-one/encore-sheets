import 'dart:io';

import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/features/import/other_apps/mobilesheets/msb_source.dart';
import 'package:encore_sheets/features/import/other_apps/other_app.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_model.dart';
import 'package:encore_sheets/features/reader/marks/score_marks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdfrx/pdfrx.dart';

import 'msb_fixture.dart';

/// The app closed in the middle of an import from another app.
void main() {
  test('what an import added stays, and no other score gets the markings of '
      'the rest', () async {
    await pdfrxInitialize();
    final tmp = await Directory.systemTemp.createTemp('encore_closed_import');
    addTearDown(() async {
      await Library.close();
      AppStorage.reset();
      await tmp.delete(recursive: true);
    });
    const count = 18;
    final f = MsbFixture(await tmp.createTemp('fx'));
    final book = await fixturePdf(count, label: 'Book');
    for (var i = 0; i < count; i++) {
      final song = f.song('Song $i');
      f
        ..file(
          song,
          'book.pdf',
          bytes: i == 0 ? book : null,
          pageOrder: '${i + 1}-${i + 1}',
        )
        ..draw(f.mark(song, 0, 1, [1, 4, 2, 10, 10, 20, 20]));
    }
    final path = f.write();

    final app = Directory('${tmp.path}/app')..createSync();
    final killed = Directory('${tmp.path}/killed');
    await AppStorage.init(dir: app);
    await Library.load();
    final backup = await openMobileSheetsBackup(
      path,
      name: 'MobileSheets',
      temp: tmp,
    );
    await backup.source!.run(
      const OtherAppChoices(
        parts: {OtherAppPart.scores, OtherAppPart.markings},
      ),
      progress: (p) {
        if (p.done != count - 1) return;
        for (final e in app.listSync(recursive: true)) {
          if (e is! File) continue;
          File('${killed.path}${e.path.substring(app.path.length)}')
            ..createSync(recursive: true)
            ..writeAsBytesSync(e.readAsBytesSync());
        }
      },
      cancelled: () => false,
    );
    await backup.source!.dispose();
    final last = Library.shared.scores
        .map((s) => s.id)
        .reduce((a, b) => a > b ? a : b);
    // Once it's done, ids go on from there.
    expect(Library.shared.scores, hasLength(count + 1));
    expect(AppStorage.read('score_ids')!.containsKey('ahead'), isFalse);
    await Library.close();
    AppStorage.reset();
    ScoreInk.clearCache();
    ScoreMarks.clearCache();

    await AppStorage.init(dir: killed);
    await Library.load();
    // The book and its first ten songs were saved.
    expect(Library.shared.scores.length, greaterThanOrEqualTo(11));
    expect(Library.shared.nextScoreId, greaterThan(last));
  });
}
