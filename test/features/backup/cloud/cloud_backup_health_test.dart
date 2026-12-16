import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/core/storage/auto_backup.dart';
import 'package:encore_sheets/core/storage/secret_store.dart';
import 'package:encore_sheets/features/backup/cloud/cloud_backup.dart';
import 'package:encore_sheets/features/import/cloud/cloud_accounts.dart';
import 'package:encore_sheets/features/import/cloud/cloud_service.dart';
import 'package:encore_sheets/features/sync/cloud/sync_drive.dart';
import 'package:flutter_test/flutter_test.dart';

import 'memory_drive.dart';

/// What a cloud backup says about itself when all isn't well: an empty
/// library, backups that are late, files that couldn't be read.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tmp;
  late MemoryDrive drive;
  late CloudAccount account;
  late CloudBackup backup;
  var mobile = false;

  CloudBackup fresh() =>
      CloudBackup(open: (_) async => drive, metered: () async => mobile);

  setUp(() async {
    mobile = false;
    tmp = await Directory.systemTemp.createTemp('encore_cloud_health');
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
    backup = fresh()..use(account);
  });

  tearDown(() async {
    await CloudAccounts.shared.remove(account);
    await Library.close();
    AppStorage.reset();
    SecretStore.fake = null;
    await tmp.delete(recursive: true);
  });

  File settings() => File('${tmp.path}/cloud-backup.json');
  Map<String, Object?> saved() =>
      (jsonDecode(settings().readAsStringSync()) as Map).cast();

  /// The app started again, [change] made to what it had saved.
  CloudBackup restarted([Map<String, Object?> change = const {}]) {
    settings().writeAsStringSync(
      jsonEncode({...saved(), ...change}..removeWhere((_, v) => v == null)),
    );
    return fresh()..load();
  }

  String ago(int days) =>
      DateTime.now().subtract(Duration(days: days)).toIso8601String();

  Future<void> empty() =>
      Library.replaceWith(Library.fromJson({'scores': <Object?>[]}));

  group('an empty library', () {
    test('never replaces the good copies', () async {
      final count = Library.shared.scores.length;
      await backup.run();
      final last = backup.last;
      await empty();
      for (var i = 0; i < 4; i++) {
        await backup.run();
      }
      expect(backup.problem, isNull);
      expect(backup.last, last);
      final kept = await (await backup.openFolder(account)).list();
      expect([for (final b in kept) b.scores], [count]);
    });

    test('is nothing to warn about, unless the account needs signing in '
        'to', () async {
      await empty();
      final b = restarted({'last': ago(60), 'problem': 'full'});
      expect(b.failing, isTrue);
      await b.runIfDue();
      expect(b.failing, isFalse);
      expect(b.late, isFalse);

      drive.error = const DriveError(DriveProblem.auth);
      await Library.replaceWith(Library.sample());
      await b.run();
      await empty();
      await b.run();
      expect(b.failing, isTrue);
      CloudAccounts.shared.setSignedOut(account.id, false);
      await b.run();
      expect(b.failing, isFalse);
    });
  });

  group('a late backup', () {
    test('warns with no problem recorded, once it was tried', () async {
      final b = restarted({'last': ago(60)});
      // Just opened: not well, but it's about to be made.
      expect(b.late, isTrue);
      expect(b.failing, isFalse);
      // Stopped part way, which is no problem of its own.
      b.addListener(() {
        if (b.running) b.stop();
      });
      await b.runIfDue();
      expect(b.problem, isNull);
      expect(b.failing, isTrue);
      expect(b.daysWithout, 60);
    });

    test('is made, without a warning, after a long time unused', () async {
      final b = restarted({'last': ago(200)});
      final warned = <bool>[];
      b.addListener(() => warned.add(b.failing));
      await b.runIfDue();
      expect(warned, isNotEmpty);
      expect(warned, everyElement(isFalse));
      expect(b.late, isFalse);
    });

    test('warns while waiting for Wi-Fi, from three days past due', () async {
      mobile = true;
      final soon = restarted({'last': ago(3)});
      await soon.runIfDue();
      expect(soon.problem, CloudBackupProblem.needsWifi);
      expect(soon.failing, isFalse);
      final late = restarted({'last': ago(5)});
      await late.runIfDue();
      expect(late.failing, isTrue);
      final weekly = restarted({'last': ago(8), 'every': 'week'});
      await weekly.runIfDue();
      expect(weekly.failing, isFalse);
    });

    test('warns when none was ever made, from when it was set up', () async {
      drive.error = const DriveError(DriveProblem.unreachable);
      final since = DateTime.parse(saved()['since']! as String);
      expect(DateTime.now().difference(since).inMinutes, 0);
      await backup.run();
      expect(backup.failing, isFalse);
      final b = restarted({'since': ago(9)});
      expect(b.last, isNull);
      expect(b.failing, isFalse);
      await b.runIfDue();
      expect(b.problem, CloudBackupProblem.offline);
      expect(b.failing, isTrue);
      expect(b.daysWithout, 9);
    });

    test('set up before the date was saved: counts from now on', () async {
      mobile = true;
      final b = restarted({'since': null});
      final since = saved()['since'];
      expect(since, isNotNull);
      await b.runIfDue();
      expect(b.failing, isFalse);
      // Kept, not begun again at each start.
      restarted();
      expect(saved()['since'], since);
    });

    test('warns while paused', () async {
      final b = restarted({'last': ago(9)});
      b.addListener(b.pause);
      await b.runIfDue();
      expect(b.paused, isTrue);
      await b.runIfDue();
      expect(b.failing, isTrue);
    });

    test('is no matter with automatic backup off', () async {
      mobile = true;
      final b = restarted({'last': ago(60), 'on': false});
      await b.run();
      expect(b.problem, CloudBackupProblem.needsWifi);
      expect(b.late, isFalse);
      expect(b.failing, isFalse);
    });
  });

  group('files that can’t be read', () {
    Future<File> put(String path, String text) async {
      final f = AppStorage.file(path);
      await f.parent.create(recursive: true);
      return f.writeAsString(text);
    }

    test('are counted, also after a restart, until they can be', () async {
      await put('scores/1.pdf', 'one');
      await put('scores/2.pdf', 'two');
      await put('audio/1/take_1.m4a', 'sound');
      await put('thumbs/x.png', 'picture');
      backup.audio = false;
      // Gone between being listed (in another isolate) and being read.
      await IOOverrides.runZoned(
        () => backup.run(),
        createFile: (p) =>
            Zone.root.run(() => File(p.endsWith('2.pdf') ? '$p.gone' : p)),
      );
      expect(backup.problem, isNull);
      expect(backup.lastSkipped, 1);
      expect(restarted().lastSkipped, 1);
      final b = (await (await backup.openFolder(account)).list()).single;
      final paths = [for (final f in b.files) f.path];
      expect(paths, contains('scores/1.pdf'));
      expect(paths, isNot(contains('scores/2.pdf')));

      await backup.run();
      expect(backup.lastSkipped, 0);
      expect(restarted().lastSkipped, 0);
    });

    test(
      'don’t keep the rest from being backed up',
      () async {
        await put('scores/1.pdf', 'one');
        final two = await put('scores/2.pdf', 'two');
        final held = await two.open(mode: FileMode.append);
        await held.lock(FileLock.exclusive, 0, 100);
        await backup.run();
        await held.close();
        expect(backup.problem, isNull);
        expect(backup.last, isNotNull);
        expect(backup.lastSkipped, 1);
      },
      // Elsewhere a lock doesn't keep others from reading.
      skip: !Platform.isWindows,
    );
  });
}
