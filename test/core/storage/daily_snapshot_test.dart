import 'dart:async';
import 'dart:io';

import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/models/score.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/core/storage/backup.dart';
import 'package:encore_sheets/core/storage/daily_snapshot.dart';
import 'package:encore_sheets/core/storage/library_lock.dart';
import 'package:flutter_test/flutter_test.dart';

/// The daily snapshot while the library is closed for a restore.
void main() {
  late Directory tmp;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('encore_daily');
    await AppStorage.init(dir: tmp);
    await Library.load();
    Library.shared.add(const Score(id: 1, title: 'Waltz'));
    await AppStorage.flush();
  });

  tearDown(() async {
    await Library.close();
    AppStorage.reset();
    await tmp.delete(recursive: true);
  });

  test('waits for the restore, and holds the library', () async {
    final done = Completer<void>();
    final restore = LibraryLock.run(() async {
      await Library.close();
      await done.future;
      await Library.load();
    });
    final daily = DailySnapshot.runIfDue();
    await Future<void>.delayed(const Duration(milliseconds: 500));
    expect(await Backups.snapshots(), isEmpty);
    done.complete();
    await restore;
    await daily;
    final taken = (await Backups.snapshots()).single;
    await Backups.restoreFile(taken.file);
    expect(Library.shared.scores.single.title, 'Waltz');
  });

  test('a snapshot without the library is not kept', () async {
    await Library.close();
    await expectLater(Backups.snapshot(Backups.daily), throwsStateError);
    expect(await Backups.snapshots(), isEmpty);
    await Library.load();
  });
}
