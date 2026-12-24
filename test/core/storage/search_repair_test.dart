import 'dart:io';
import 'dart:typed_data';

import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/models/score.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/core/storage/backup.dart';
import 'package:encore_sheets/core/storage/db/search_db.dart';
import 'package:encore_sheets/core/storage/library_check.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

/// Damage in the search indexes alone, which hold nothing of their own.
void main() {
  late Directory tmp;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('encore_search_repair');
    await AppStorage.init(dir: tmp);
    await Library.load();
  });

  tearDown(() async {
    await Library.close();
    AppStorage.reset();
    await tmp.delete(recursive: true);
  });

  /// Fills page [number] of the database [db] with nonsense.
  void damage(File db, int number) {
    final bytes = db.readAsBytesSync();
    final size = ByteData.sublistView(bytes, 16, 18).getUint16(0);
    bytes.fillRange((number - 1) * size, number * size, 0xA5);
    db.writeAsBytesSync(bytes);
  }

  for (final table in ['page_text_data', 'score_search_content']) {
    test('a damaged $table is made anew, so backups go on', () async {
      final lib = Library.shared;
      lib.batch(() {
        for (var i = 1; i <= 300; i++) {
          lib.add(Score(id: i, title: 'Study $i for the left hand'));
        }
      });
      await AppStorage.flush();
      for (var i = 1; i <= 40; i++) {
        await Library.database!.putPageText(i, 'd', [
          for (var p = 0; p < 4; p++)
            [for (var w = 0; w < 60; w++) 'word${i * p * w}'].join(' '),
        ]);
      }
      await Library.database!.customStatement(
        'PRAGMA wal_checkpoint(TRUNCATE)',
      );
      await Library.close();
      AppStorage.closeDatabase();
      final db = AppStorage.file('library.db');
      final open = sqlite3.open(db.path);
      final pages = [
        for (final r in open.select(
          'SELECT pageno, pagetype FROM dbstat WHERE name = ?',
          [table],
        ))
          if (r['pagetype'] == 'leaf') r['pageno']! as int,
      ];
      open.close();
      damage(db, pages[pages.length ~/ 2]);
      expect(await LibraryCheck.problemIn(db), isNull);

      AppStorage.openDatabase();
      await Library.load();
      final zip = File('${tmp.path}/backup.zip');
      await Backups.writeFull(zip);
      await Backups.restoreFile(zip);
      expect(Library.shared.scores, hasLength(300));

      final base = Library.database!;
      expect(await base.searchScores('Study 123 for'), [123]);
      expect(await base.pageTextState(), isEmpty);
      final checked = await base.customSelect('PRAGMA integrity_check').get();
      expect(checked.single.data.values.single, 'ok');
    });
  }
}
