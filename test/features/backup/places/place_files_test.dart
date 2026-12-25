import 'dart:io';

import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/core/storage/secret_store.dart';
import 'package:encore_sheets/features/backup/places/backup_folder.dart';
import 'package:encore_sheets/features/backup/places/backup_places.dart';
import 'package:encore_sheets/features/import/cloud/cloud_accounts.dart';
import 'package:encore_sheets/features/import/cloud/cloud_service.dart';
import 'package:flutter_test/flutter_test.dart';

import 'memory_drive.dart';

/// Which files stay in a place, and which are cleared.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tmp;
  late MemoryDrive drive;
  late CloudAccount account;
  late BackupPlaces backup;
  late String id;

  /// As it is now: a save reads the places again.
  BackupPlace place() => backup.byId(id)!;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('encore_backup_health');
    SecretStore.fake = {};
    await AppStorage.init(dir: tmp);
    await Library.load();
    await Library.replaceWith(Library.sample());
    drive = MemoryDrive();
    account = await CloudAccounts.shared.add(
      service: CloudService.webDav,
      name: 'me',
    );
    backup = BackupPlaces(open: (_) async => drive, metered: () async => false);
    id = backup.add((kind: PlaceKind.cloud, ref: account.id)).id;
    backup
      ..remove('device')
      ..stop();
  });

  tearDown(() async {
    backup.stop();
    await backup.settled();
    await CloudAccounts.shared.remove(account);
    await Library.close();
    AppStorage.reset();
    SecretStore.fake = null;
    await tmp.delete(recursive: true);
  });

  Future<File> put(String path, String text) async {
    final f = AppStorage.file(path);
    await f.parent.create(recursive: true);
    return f.writeAsString(text);
  }

  test('a file another app holds stays as the place has it', () async {
    for (final path in ['scores/1.pdf', 'audio/1/take.m4a']) {
      final f = await put(path, 'as it was');
      await backup.save(id);
      Future<BackupFile?> kept() async => (await (await backup.openFolder(
        place().where,
      )).list()).first.files.where((f) => f.path == path).firstOrNull;
      final before = await kept();
      expect(before, isNotNull);

      // Its fingerprint has to be taken again.
      await f.setLastModified(DateTime(2026));
      await put('scores/2.pdf', 'new with $path');
      final held = await f.open(mode: FileMode.append);
      await held.lock(FileLock.exclusive, 0, 100);
      await backup.save(id);
      await held.close();
      expect(place().skipped, 1);
      expect(await kept(), before);
      expect(drive.files, contains(BackupFolder.fileAt(before!.hash)));
      await backup.save(id);
      expect(place().skipped, 0);
    }
  }, skip: !Platform.isWindows);

  test('a backup goes to a place filled by files of one that never got '
      'done, once they have waited', () async {
    await put('scores/1.pdf', 'one');
    expect(await backup.save(id), isTrue);
    final good = drive.files.keys.toSet();
    final big = await put('scores/2.pdf', 'big' * 1000);
    // No room left for the library that names it.
    drive.onWritten = (path) {
      if (drive.files[path]!.bytes.length != 3000) return;
      drive
        ..onWritten = null
        ..capacity = drive.files.values.fold<int>(
          0,
          (n, f) => n + f.bytes.length,
        );
    };
    expect(await backup.save(id), isFalse);
    expect(place().problem, PlaceProblem.full);
    final left = drive.files.keys
        .where((p) => drive.files[p]!.bytes.length == 3000)
        .single;
    big.deleteSync();
    // Something to save.
    await put('scores/1.pdf', 'another');

    // Another device may still be on its way to naming it.
    expect(await backup.save(id), isFalse);
    expect(drive.files.keys, containsAll({left, ...good}));

    drive.files[left] = (
      bytes: drive.files[left]!.bytes,
      at: DateTime.now().subtract(BackupFolder.grace * 2),
    );
    expect(await backup.save(id), isTrue);
    expect(place().problem, isNull);
    expect(drive.files, isNot(contains(left)));
    final now = (await (await backup.openFolder(place().where)).list()).first;
    for (final f in now.files) {
      expect(drive.files, contains(BackupFolder.fileAt(f.hash)));
    }
  });
}
