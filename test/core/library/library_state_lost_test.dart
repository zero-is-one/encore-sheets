import 'dart:io';

import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/models/score.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/core/storage/backup.dart';
import 'package:encore_sheets/core/storage/library_recovery.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

/// A library whose scores are there, but not the row that says it's saved.
void main() {
  late Directory tmp;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('encore_state_lost');
    expect(await LibraryRecovery.open(dir: tmp), isNull);
    Library.shared.add(
      const Score(id: 1, title: 'Waltz', file: 'scores/1.pdf'),
    );
    AppStorage.file('scores/1.pdf')
      ..createSync(recursive: true)
      ..writeAsStringSync('pdf');
    await AppStorage.flush();
  });

  tearDown(() async {
    await Library.close();
    AppStorage.reset();
    await tmp.delete(recursive: true);
  });

  void loseState() => sqlite3.open(AppStorage.file('library.db').path)
    ..execute("DELETE FROM library_state WHERE key = 'state'")
    ..close();

  Future<void> quit() async {
    await AppStorage.flush();
    await Library.close();
    AppStorage.closeDatabase();
  }

  int saved() {
    final db = sqlite3.open(AppStorage.file('library.db').path);
    final n = db.select('SELECT count(*) AS n FROM scores').single['n'] as int;
    db.close();
    return n;
  }

  test('it is damaged, not new', () async {
    await quit();
    loseState();
    final failure = await LibraryRecovery.open(dir: tmp);
    expect(failure?.trouble, LibraryTrouble.damaged);
    expect(saved(), 1);
  });

  test('a copy like that is refused by a recovery', () async {
    loseState();
    final zip = File('${tmp.path}/backup.zip');
    await Backups.writeFull(zip);
    await quit();
    await expectLater(
      LibraryRecovery.restore(zip, nameFor: (id) => '$id'),
      throwsA(isA<DamagedCopy>()),
    );
    expect(saved(), 1);
    expect(File('${tmp.path}/library-recovered.db').existsSync(), isFalse);
  });
}
