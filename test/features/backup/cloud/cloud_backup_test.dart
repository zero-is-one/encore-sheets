import 'dart:io';

import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/core/storage/auto_backup.dart';
import 'package:encore_sheets/core/storage/pending_files.dart';
import 'package:encore_sheets/core/storage/secret_store.dart';
import 'package:encore_sheets/features/backup/cloud/cloud_backup.dart';
import 'package:encore_sheets/features/backup/cloud/cloud_backup_folder.dart';
import 'package:encore_sheets/features/backup/cloud/cloud_restore.dart';
import 'package:encore_sheets/features/import/cloud/cloud_accounts.dart';
import 'package:encore_sheets/features/import/cloud/cloud_service.dart';
import 'package:encore_sheets/features/reader/settings/general_settings.dart';
import 'package:encore_sheets/features/reader/settings/prefs_store.dart';
import 'package:encore_sheets/features/sync/cloud/sync_drive.dart';
import 'package:flutter_test/flutter_test.dart';

import 'memory_drive.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tmp;
  late MemoryDrive drive;
  late CloudAccount account;
  late CloudBackup backup;
  late CloudRestore restore;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('encore_cloud_backup');
    SecretStore.fake = {};
    await AppStorage.init(dir: tmp);
    await Library.load();
    await Library.replaceWith(Library.sample());
    AutoBackup.shared.reset();
    drive = MemoryDrive();
    account = await CloudAccounts.shared.add(
      service: CloudService.webDav,
      name: 'me',
    );
    backup = CloudBackup(open: (_) async => drive, metered: () async => false)
      ..use(account);
    restore = CloudRestore(backup: backup);
  });

  tearDown(() async {
    restore.reset();
    await CloudAccounts.shared.remove(account);
    await Library.close();
    AppStorage.reset();
    SecretStore.fake = null;
    await tmp.delete(recursive: true);
  });

  Future<void> put(String path, String text) async {
    final f = AppStorage.file(path);
    await f.parent.create(recursive: true);
    await f.writeAsString(text);
  }

  Future<CloudBackupInfo> newest() async =>
      (await (await backup.openFolder(account)).list()).first;

  Future<void> downloaded() async {
    for (var i = 0; i < 200 && restore.active; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
  }

  test('uploads each file once, then only what changed', () async {
    await put('scores/1.pdf', 'one');
    await put('scores/2.pdf', 'two');
    await put('thumbs/x.png', 'picture');
    await backup.run();
    expect(backup.problem, isNull);
    expect(backup.last, isNotNull);
    expect(backup.lastScores, Library.shared.scores.length);
    final info = await newest();
    final paths = [for (final f in info.files) f.path];
    expect(paths, containsAll(['scores/1.pdf', 'scores/2.pdf', 'library.db']));
    expect(paths, isNot(contains('thumbs/x.png')));

    await put('scores/3.pdf', 'three');
    drive.uploads.clear();
    await backup.run();
    final three = (await newest()).files.firstWhere(
      (f) => f.path == 'scores/3.pdf',
    );
    expect(drive.uploads, contains(CloudBackupFolder.fileAt(three.hash)));
    for (final f in info.files.where((f) => f.path.endsWith('.pdf'))) {
      expect(drive.uploads, isNot(contains(CloudBackupFolder.fileAt(f.hash))));
    }
  });

  test('a failed upload leaves no backup behind, and the next one goes '
      'on from it', () async {
    await put('scores/1.pdf', 'one');
    await put('scores/2.pdf', 'two');
    drive.failAfter = 1;
    await backup.run();
    expect(backup.problem, CloudBackupProblem.full);
    expect(backup.failing, isTrue);
    expect(drive.files.keys.where((p) => p.startsWith('backups/')), isEmpty);
    expect(drive.files, hasLength(1));
    drive.failAfter = null;
    await backup.run();
    expect(backup.problem, isNull);
    expect(await newest(), isNotNull);
  });

  test('keeps three backups, and clears old files nothing names', () async {
    await put('scores/1.pdf', 'first');
    await backup.run();
    final gone = CloudBackupFolder.fileAt(
      (await newest()).files.firstWhere((f) => f.path == 'scores/1.pdf').hash,
    );
    // Another device's unfinished upload, and one long abandoned.
    drive
      ..put('files/fresh', 'x', DateTime.now())
      ..put('files/old', 'x', DateTime(2020));
    await put('scores/1.pdf', 'second edition');
    for (var i = 0; i < 3; i++) {
      await backup.run();
      expect(backup.problem, isNull);
    }
    expect(
      drive.files.keys.where((p) => p.startsWith('backups/')),
      hasLength(3),
    );
    expect(drive.files, contains('files/fresh'));
    expect(drive.files, isNot(contains('files/old')));
    // Unused, but newer than the grace period.
    expect(drive.files, contains(gone));
  });

  test('an unreadable backup keeps every file: they may be its own', () async {
    drive
      ..put('backups/other/2020.json', 'broken', DateTime(2020))
      ..put('files/old', 'x', DateTime(2020));
    for (var i = 0; i < 4; i++) {
      await backup.run();
    }
    expect(drive.files, contains('files/old'));
    expect(drive.files, contains('backups/other/2020.json'));
  });

  test('waits for Wi-Fi unless mobile data is allowed', () async {
    final mobile = CloudBackup(
      open: (_) async => drive,
      metered: () async => true,
    )..use(account);
    await mobile.run();
    expect(mobile.problem, CloudBackupProblem.needsWifi);
    expect(mobile.failing, isFalse);
    expect(drive.files, isEmpty);
    mobile.cellular = true;
    await mobile.run();
    expect(mobile.problem, isNull);
    expect(mobile.last, isNotNull);
  });

  test('leaves recordings out when asked', () async {
    await put('audio/1/take_1.m4a', 'sound');
    backup.audio = false;
    await backup.run();
    final info = await newest();
    expect(info.audio, isFalse);
    expect(
      info.files.map((f) => f.path),
      isNot(contains('audio/1/take_1.m4a')),
    );
  });

  test('settings survive a restart, and are due again after a day', () async {
    backup
      ..every = BackupEvery.week
      ..cellular = true;
    await backup.run();
    final again = CloudBackup(
      open: (_) async => drive,
      metered: () async => false,
    )..load();
    expect(again.account?.id, account.id);
    expect(again.every, BackupEvery.week);
    expect(again.cellular, isTrue);
    expect(again.last, backup.last);
    final last = again.last!;
    expect(again.nextDue, DateTime(last.year, last.month, last.day + 7));
    expect(again.prompted, isTrue);
  });

  test('restores over another library: its PDFs never show under the '
      'restored titles', () async {
    final count = Library.shared.scores.length;
    await put('scores/1.pdf', 'one');
    await put('scores/2.pdf', 'two');
    final flip = GeneralSettings.shared.flip;
    addTearDown(() => GeneralSettings.shared.flip = flip);
    GeneralSettings.shared.flip = FlipScores.library;
    PrefsStore.save();
    await backup.run();
    final info = await newest();

    await Library.replaceWith(Library.fromJson({'scores': <Object?>[]}));
    await put('scores/1.pdf', 'different music');
    await put('scores/9.pdf', 'not in the backup');
    drive.hold = true;
    await AppStorage.flush();
    GeneralSettings.shared.flip = FlipScores.off;
    await restore.start(account, info);
    // The backup's settings are the ones in use, not saved over.
    expect(GeneralSettings.shared.flip, FlipScores.library);

    // The library is back while its PDFs are still on their way.
    expect(Library.shared.scores, hasLength(count));
    expect(AppStorage.file('scores/1.pdf').existsSync(), isFalse);
    expect(AppStorage.file('scores/9.pdf').existsSync(), isFalse);
    // Unchanged: not downloaded again.
    expect(AppStorage.file('scores/2.pdf').readAsStringSync(), 'two');
    expect(PendingFiles.shared.contains('scores/1.pdf'), isTrue);
    expect(restore.totalFiles, 2);
    expect(restore.doneFiles, 1);

    // No backup meanwhile: it would lack them.
    final backups = drive.files.length;
    await backup.run();
    expect(drive.files, hasLength(backups));

    drive.release();
    await downloaded();
    expect(AppStorage.file('scores/1.pdf').readAsStringSync(), 'one');
    expect(PendingFiles.shared.isEmpty, isTrue);
    expect(backup.setUp, isTrue);
  });

  test('goes on downloading after a restart', () async {
    await put('scores/1.pdf', 'one');
    await backup.run();
    final info = await newest();
    AppStorage.file('scores/1.pdf').deleteSync();
    drive.hold = true;
    await restore.start(account, info);
    restore.reset();
    expect(PendingFiles.shared.isEmpty, isTrue);

    drive.release();
    restore.load();
    expect(restore.active, isTrue);
    await restore.resume();
    await downloaded();
    expect(AppStorage.file('scores/1.pdf').readAsStringSync(), 'one');
    expect(File('${tmp.path}/cloud-restore.json').existsSync(), isFalse);
  });

  test('a file lost from the cloud is skipped, and one that is not what '
      'the backup says is never used', () async {
    await put('scores/1.pdf', 'one');
    await put('scores/2.pdf', 'two');
    await backup.run();
    final info = await newest();
    String at(String p) => CloudBackupFolder.fileAt(
      info.files.firstWhere((f) => f.path == p).hash,
    );
    drive.files.remove(at('scores/1.pdf'));
    drive.put(at('scores/2.pdf'), 'bad', DateTime.now());
    AppStorage.file('scores/1.pdf').deleteSync();
    AppStorage.file('scores/2.pdf').deleteSync();
    await restore.start(account, info);
    await downloaded();
    expect(restore.lost, 2);
    expect(AppStorage.file('scores/1.pdf').existsSync(), isFalse);
    expect(AppStorage.file('scores/2.pdf').existsSync(), isFalse);
  });

  test('a failed start changes nothing here', () async {
    await put('scores/1.pdf', 'one');
    await backup.run();
    final info = await newest();
    await put('scores/1.pdf', 'kept');
    drive.files.remove(
      CloudBackupFolder.fileAt(
        info.files.firstWhere((f) => f.path == 'library.db').hash,
      ),
    );
    await expectLater(
      restore.start(account, info),
      throwsA(isA<BackupFileLost>()),
    );
    expect(AppStorage.file('scores/1.pdf').readAsStringSync(), 'kept');
    expect(restore.active, isFalse);
  });

  test(
    'a newer app version\'s backup is refused; signing out is noted',
    () async {
      await backup.run();
      final i = await newest();
      final newer = CloudBackupInfo(
        deviceId: i.deviceId,
        deviceName: i.deviceName,
        made: i.made,
        scores: i.scores,
        setlists: i.setlists,
        files: i.files,
        schema: 9999,
      );
      await expectLater(
        restore.start(account, newer),
        throwsA(isA<BackupTooNew>()),
      );
      drive.error = const DriveError(DriveProblem.auth);
      await backup.run();
      expect(backup.problem, CloudBackupProblem.signedOut);
      expect(CloudAccounts.shared.byId(account.id)!.signedOut, isTrue);
    },
  );

  test('the background engine, which saves nothing in the library, can make '
      'one; settings changed meanwhile stay', () async {
    await put('scores/1.pdf', 'one');
    AppStorage.write('prefs', {'theme': 'mine'});
    await AppStorage.flush();
    await Library.close();
    AppStorage.reset();
    AppStorage.readOnly = true;
    await AppStorage.init(dir: tmp);
    await Library.load();
    final background = CloudBackup(
      open: (_) async {
        // The app, meanwhile.
        backup.every = BackupEvery.week;
        return drive;
      },
      metered: () async => false,
    )..load();
    await background.runIfDue();
    expect(background.problem, isNull);
    expect((await newest()).scores, Library.shared.scores.length);
    backup.load();
    expect(backup.last, isNotNull);
    expect(backup.every, BackupEvery.week);
  });
}
