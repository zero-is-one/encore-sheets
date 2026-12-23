import 'dart:io';

import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/models/score.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/core/storage/secret_store.dart';
import 'package:encore_sheets/features/backup/places/backup_folder.dart';
import 'package:encore_sheets/features/backup/places/backup_places.dart';
import 'package:encore_sheets/features/backup/places/library_restore.dart';
import 'package:encore_sheets/features/backup/places/restore_swap.dart';
import 'package:encore_sheets/features/import/cloud/cloud_accounts.dart';
import 'package:encore_sheets/features/import/cloud/cloud_service.dart';
import 'package:flutter_test/flutter_test.dart';

import 'memory_drive.dart';

/// The copy from before the library was replaced: it stays for a while, so
/// that can be undone.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tmp;
  late MemoryDrive drive;
  late BackupWhere cloud;
  late CloudAccount account;
  late BackupPlaces backup;
  late LibraryRestore restore;
  late String id;

  BackupPlaces fresh() => BackupPlaces(
    open: (w) async => w.kind == PlaceKind.device ? MemoryDrive() : drive,
    metered: () async => false,
  );

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('encore_undo_copy');
    SecretStore.fake = {};
    await AppStorage.init(dir: tmp);
    await Library.load();
    await Library.replaceWith(Library.fromJson({'scores': <Object?>[]}));
    drive = MemoryDrive();
    account = await CloudAccounts.shared.add(
      service: CloudService.webDav,
      name: 'me',
    );
    cloud = (kind: PlaceKind.cloud, ref: account.id);
    backup = fresh();
    id = backup.add(cloud).id;
    backup.stop();
    restore = LibraryRestore(places: backup);
  });

  tearDown(() async {
    backup.stop();
    await backup.settled();
    restore.reset();
    await CloudAccounts.shared.remove(account);
    await Library.close();
    AppStorage.reset();
    SecretStore.fake = null;
    await tmp.delete(recursive: true);
  });

  void addScore(int id) =>
      Library.shared.add(Score(id: id, title: 'Score $id', composer: ''));

  Future<void> save() async => expect(await backup.save(id), isTrue);

  Future<List<BackupCopy>> copies() async =>
      (await backup.openFolder(cloud)).list();

  /// How many scores each copy the user didn't keep has, newest first.
  Future<List<int>> counts() async => [
    for (final c in await copies())
      if (!c.kept) c.scores,
  ];

  test('stays when a second restore fails, or puts yet another library '
      'in place', () async {
    addScore(1);
    await save();
    await backup.keepCopy(ids: [id]);
    final wrong = (await copies()).firstWhere((c) => c.kept);
    for (var i = 2; i <= 5; i++) {
      addScore(i);
    }
    await save();
    expect(await counts(), [5]);

    await restore.start(cloud, wrong);
    addScore(20);
    await save();
    expect(await counts(), [2, 5]);

    // Offline part way.
    final lost = BackupCopy(
      deviceId: wrong.deviceId,
      deviceName: wrong.deviceName,
      made: wrong.made,
      scores: 1,
      setlists: 0,
      files: [(path: 'library.db.gz', hash: '0' * 40, size: 1)],
    );
    await expectLater(restore.start(cloud, lost), throwsA(anything));
    addScore(21);
    await save();
    expect(await counts(), [3, 5]);

    await restore.start(cloud, wrong);
    for (var i = 30; i < 33; i++) {
      addScore(i);
      await save();
    }
    // Before each of the two.
    expect(await counts(), [4, 3, 5]);
  });

  test('stays when the app is closed right after the library was swapped; '
      'an account connected since the backup too', () async {
    addScore(1);
    await save();
    await backup.keepCopy(ids: [id]);
    final wrong = (await copies()).firstWhere((c) => c.kept);
    addScore(2);
    final since = await CloudAccounts.shared.add(
      service: CloudService.dropbox,
      name: 'since',
    );
    addTearDown(() => CloudAccounts.shared.remove(since));
    await save();
    // What's on the disk then.
    final closed = Directory('${tmp.path}/closed');
    addTearDown(RestoreSwap.resetDelete);
    await AppStorage.file('scores/9.pdf').create(recursive: true);
    RestoreSwap.delete = (f) {
      if (closed.existsSync()) return f.deleteSync();
      for (final e in tmp.listSync(recursive: true)) {
        if (e is! File || e.path.startsWith(closed.path)) continue;
        if (e.path.contains('library-backup-')) continue;
        final to = File('${closed.path}${e.path.substring(tmp.path.length)}');
        to.parent.createSync(recursive: true);
        e.copySync(to.path);
      }
      f.deleteSync();
    };
    await restore.start(cloud, wrong);
    backup.stop();
    await backup.settled();
    restore.reset();
    await Library.close();
    AppStorage.reset();

    // The next launch.
    await AppStorage.init(dir: closed);
    await Library.load();
    backup = fresh()..load();
    restore = LibraryRestore(places: backup)..load();
    expect(CloudAccounts.load().byId(since.id), isNotNull);
    expect(backup.byId(id)!.changed, isTrue);
    for (var i = 20; i < 23; i++) {
      addScore(i);
      await save();
    }
    expect(await counts(), [4, 2]);
  });

  test('is known by its name, whatever the clock said', () async {
    BackupCopy copy(DateTime made, int scores) => BackupCopy(
      deviceId: 'a',
      deviceName: 'a',
      made: made,
      scores: scores,
      setlists: 0,
      files: const [],
    );
    final folder = BackupFolder(drive);
    await folder.open();
    // The clock was two hours ahead for the last one.
    final now = DateTime(2026, 12, 16, 12);
    final older = copy(DateTime(2026, 12, 16, 9), 1);
    final last = copy(DateTime(2026, 12, 16, 14), 5);
    final after = copy(now.add(const Duration(days: 1)), 2);
    for (final c in [older, last, after]) {
      await folder.add(c);
    }
    Future<void> prune(DateTime at) => folder.prune(
      'a',
      every: null,
      keep: 0,
      current: after,
      undo: {now: BackupFolder.pathOf(last)},
      now: at,
    );
    await prune(now.add(const Duration(days: 29)));
    expect([for (final c in await folder.list()) c.scores], [2, 5]);
    await prune(now.add(const Duration(days: 31)));
    expect([for (final c in await folder.list()) c.scores], [2]);
  });

  test('the date an older version of the app kept still counts', () {
    final at = DateTime(2026, 12, 16, 12);
    final place = BackupPlace.fromJson({
      'id': 'p',
      'where': whereToJson(cloud),
      'replaced': at.toIso8601String(),
    });
    expect(place.undo, {at.toUtc(): null});
    expect(BackupPlace.fromJson(place.toJson()).undo, place.undo);
  });
}
