import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:clock/clock.dart';
import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/models/score.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/core/storage/library_check.dart';
import 'package:encore_sheets/core/storage/pending_files.dart';
import 'package:encore_sheets/core/storage/secret_store.dart';
import 'package:encore_sheets/features/backup/places/backup_folder.dart';
import 'package:encore_sheets/features/backup/places/backup_lock.dart';
import 'package:encore_sheets/features/backup/places/backup_places.dart';
import 'package:encore_sheets/features/backup/places/backup_upload.dart';
import 'package:encore_sheets/features/backup/places/save_timing.dart';
import 'package:encore_sheets/features/import/cloud/cloud_accounts.dart';
import 'package:encore_sheets/features/import/cloud/cloud_service.dart';
import 'package:encore_sheets/features/sync/cloud/sync_drive.dart';
import 'package:encore_sheets/features/sync/local/fingerprints.dart';
import 'package:flutter_test/flutter_test.dart';

import 'memory_drive.dart';

BackupPlace _place(
  PlaceKind kind, {
  int? days = 0,
  int since = 0,
  PlaceProblem? problem,
  bool changed = true,
}) {
  DateTime ago(int d) => DateTime.now().subtract(Duration(days: d));
  return BackupPlace(id: 'p', where: (kind: kind, ref: 'x'), since: ago(since))
    ..last = days == null ? null : ago(days)
    ..problem = problem
    ..changed = changed;
}

/// What a place says about itself when all isn't well, and when changes
/// go to it.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('a place', () {
    test('whose problem passes on its own warns after three days', () {
      for (final (problem, state) in [
        (PlaceProblem.needsWifi, PlaceState.wifi),
        (PlaceProblem.offline, PlaceState.offline),
      ]) {
        PlaceState at(int days) =>
            _place(PlaceKind.cloud, days: days, problem: problem).state;
        expect(at(1), state);
        expect(at(5), PlaceState.failing);
      }
    });

    test('that needs the user warns at once', () {
      for (final problem in [
        PlaceProblem.full,
        PlaceProblem.signedOut,
        PlaceProblem.failed,
      ]) {
        final p = _place(PlaceKind.cloud, problem: problem);
        expect(p.state, PlaceState.failing);
      }
    });

    test('never reached warns from when it was added', () {
      final p = _place(
        PlaceKind.cloud,
        days: null,
        since: 9,
        problem: PlaceProblem.offline,
      );
      expect(p.state, PlaceState.failing);
      expect(p.daysWithout, 9);
    });

    test('that is a drive kept in a drawer never warns', () {
      final p = _place(
        PlaceKind.folder,
        days: 60,
        problem: PlaceProblem.offline,
      );
      expect(p.state, PlaceState.offline);
    });

    test('with nothing new to save is up to date, reached or not', () {
      final p = _place(
        PlaceKind.cloud,
        days: 60,
        problem: PlaceProblem.offline,
        changed: false,
      );
      expect(p.state, PlaceState.ok);
    });
  });

  group('a change is saved', () {
    test('to a place not tried yet, once things are quiet', () {
      final t = SaveTiming();
      expect(t.look(3), isTrue);
      expect(t.look(3), isFalse);
      final p = _place(PlaceKind.device);
      expect(t.due(p), isFalse);
      // Put away: there may be no later.
      expect(t.due(p, away: true), isTrue);
    });

    test('not again right after the last one', () {
      final t = SaveTiming()..tried('p');
      final p = _place(PlaceKind.device);
      expect(t.due(p), isFalse);
      expect(t.due(p, away: true), isFalse);
    });

    test('also after the clock was set back', () {
      final p = _place(PlaceKind.cloud);
      final t = SaveTiming()..look(3);
      withClock(
        Clock.fixed(DateTime.now().subtract(const Duration(days: 1))),
        () {
          expect(t.due(p), isTrue);
        },
      );
    });

    test('and what the save itself wrote is no change', () {
      final t = SaveTiming()
        ..look(3)
        ..read(5);
      expect(t.look(5), isFalse);
      expect(t.look(6), isTrue);
    });
  });

  group('the library', () {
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
      backup = BackupPlaces(
        open: (_) async => drive,
        metered: () async => false,
      );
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

    test('without scores never replaces the good copy', () async {
      final count = Library.shared.scores.length;
      await backup.save(id);
      final last = place().last;
      await Library.replaceWith(Library.fromJson({'scores': <Object?>[]}));
      expect(await backup.save(id), isFalse);
      expect(place().problem, isNull);
      expect(place().last, last);
      final kept = await (await backup.openFolder(place().where)).list();
      expect([for (final b in kept) b.scores], [count]);
    });

    Future<int> copies() async =>
        (await (await backup.openFolder(place().where)).list()).length;

    test('found damaged isn’t backed up until it’s looked at at the next '
        'launch', () async {
      expect(await backup.save(id), isTrue);
      Library.shared.add(const Score(id: 900, title: 'New', composer: ''));
      drive.uploads.clear();
      LibraryCheck.suspect = true;
      expect(await backup.save(id), isFalse);
      expect(drive.uploads, isEmpty);
      expect(place().problem, isNotNull);
      expect(BackupPlaces.stateOf(place()), PlaceState.failing);
      backup.load();
      expect(place().problem, isNotNull);

      LibraryCheck.suspect = false;
      backup.load();
      expect(place().problem, isNull);
      expect(await backup.save(id), isTrue);
      expect(BackupPlaces.stateOf(place()), PlaceState.ok);
    });

    test('damaged since never replaces the good copy', () async {
      Library.shared.batch(() {
        for (var i = 1000; i < 1400; i++) {
          Library.shared.add(Score(id: i, title: 'Study $i', composer: 'Anna'));
        }
      });
      expect(await backup.save(id), isTrue);
      await AppStorage.flush();
      await Library.database!.customStatement(
        'PRAGMA wal_checkpoint(TRUNCATE)',
      );
      // A page of the scores in the middle.
      final db = AppStorage.file('library.db');
      final bytes = db.readAsBytesSync();
      final size = ByteData.sublistView(bytes, 16, 18).getUint16(0);
      final at = String.fromCharCodes(bytes).indexOf('Study 1200Anna');
      expect(at, isPositive);
      final random = Random(1);
      final open = db.openSync(mode: FileMode.append)
        ..setPositionSync(at ~/ size * size)
        ..writeFromSync([for (var i = 0; i < size; i++) random.nextInt(256)]);
      open.closeSync();
      drive.uploads.clear();
      expect(await backup.save(id), isFalse);
      expect(drive.uploads, isEmpty);
      expect(await copies(), 1);
      expect(LibraryCheck.suspect, isTrue);
      expect(place().problem, PlaceProblem.damaged);
      LibraryCheck.suspect = false;
    });

    test('goes to a full place once older copies the settings no longer '
        'keep are cleared', () async {
      // The one on this device: what's cleared goes at once.
      backup.remove(id);
      id = backup.add((kind: PlaceKind.device, ref: '')).id;
      backup
        ..stop()
        ..change(id, (p) => p.manual = true);
      for (var i = 0; i < 4; i++) {
        await put('scores/1.pdf', 'edition $i' * 1000);
        expect(await backup.save(id), isTrue);
      }
      expect(await copies(), 4);
      int used() => drive.files.values.fold(0, (n, f) => n + f.bytes.length);
      drive.capacity = used() + 1000;

      // Every one of them is to stay.
      await put('scores/1.pdf', 'edition 5' * 1000);
      expect(await backup.save(id), isFalse);
      expect(place().problem, PlaceProblem.full);
      expect(await copies(), 4);

      backup.change(id, (p) => p.keep = 1);
      expect(await copies(), 4);
      expect(await backup.save(id), isTrue);
      expect(place().problem, isNull);
      final left = await (await backup.openFolder(place().where)).list();
      expect(left, hasLength(2));
      // Whole, the new one and the one before.
      for (final f in [for (final c in left) ...c.files]) {
        expect(drive.files, contains(BackupFolder.fileAt(f.hash)));
      }
    });

    test('goes to a place with no room left but for its files, too', () async {
      backup.remove(id);
      id = backup.add((kind: PlaceKind.device, ref: '')).id;
      backup
        ..stop()
        ..change(id, (p) => p.manual = true);
      Future<List<BackupCopy>> saved() async =>
          (await backup.openFolder(place().where)).list();

      // Full after the files, then after the copy naming them, when one to
      // keep is still to come.
      for (final (at, keep) in [
        ('files/', null),
        ('backups/', DateTime(2026, 2)),
      ]) {
        drive.capacity = null;
        backup.change(id, (p) => p.keep = 5);
        for (var i = 0; i < 4; i++) {
          await put('scores/1.pdf', '$at edition $i' * 1000);
          expect(await backup.save(id), isTrue);
        }
        backup.change(id, (p) => p.keep = 1);
        await put('scores/1.pdf', '$at the last' * 1000);
        drive.onWritten = (path) {
          if (!path.startsWith(at)) return;
          drive
            ..onWritten = null
            ..capacity =
                drive.files.values.fold<int>(0, (n, f) => n + f.bytes.length) +
                10;
        };
        expect(await backup.save(id, keep: keep), isTrue);
        expect(drive.capacity, isNotNull);
        expect(place().problem, isNull);
        final left = await saved();
        expect(left.where((c) => c.kept), hasLength(keep == null ? 0 : 1));
        expect(left.where((c) => !c.kept), hasLength(2));
        for (final f in [for (final c in left) ...c.files]) {
          expect(drive.files, contains(BackupFolder.fileAt(f.hash)));
        }
      }
    });

    test('a full place never loses its only whole copy', () async {
      await put('scores/1.pdf', 'one' * 1000);
      expect(await backup.save(id), isTrue);
      backup.change(id, (p) => p.older = false);
      drive.capacity = 0;
      await put('scores/1.pdf', 'two' * 1000);
      final files = {...drive.files.keys};
      expect(await backup.save(id), isFalse);
      expect(drive.files.keys, files);
    });

    test('stopped part way is paused until resumed', () async {
      await put('scores/1.pdf', 'one');
      void pause() {
        // Once: pausing notifies too, and would call this again and again.
        if (backup.running != null && !place().paused) backup.pause(id);
      }

      backup.addListener(pause);
      expect(await backup.save(id), isFalse);
      backup.removeListener(pause);
      expect(BackupPlaces.stateOf(place()), PlaceState.paused);
      expect(await backup.resume(id), isTrue);
      expect(BackupPlaces.stateOf(place()), PlaceState.ok);
    });

    test('waits for Wi-Fi when that goes while it’s saved', () async {
      await put('scores/1.pdf', 'one');
      await put('scores/2.pdf', 'two');
      var mobile = false;
      final backup = BackupPlaces(
        open: (_) async => drive,
        metered: () async => mobile,
      )..load();
      drive.onWritten = (_) => mobile = true;
      expect(await backup.save(id), isFalse);
      expect(drive.uploads, hasLength(1));
      expect(backup.byId(id)!.problem, PlaceProblem.needsWifi);

      // Allowed this once.
      expect(await backup.save(id, cellular: true), isTrue);
      expect(backup.byId(id)!.problem, isNull);
    });

    test('nor is the list of its files sent without Wi-Fi', () async {
      var mobile = false;
      final backup = BackupPlaces(
        open: (_) async => drive,
        metered: () async => mobile,
      )..load();
      expect(await backup.save(id), isTrue);
      Library.shared.add(const Score(id: 900, title: 'New', composer: ''));
      drive.uploads.clear();
      // The library, the only file that changed, is in.
      drive.onWritten = (_) => mobile = true;
      expect(await backup.save(id), isFalse);
      expect(drive.uploads.single, startsWith('files/'));
      expect(backup.byId(id)!.problem, PlaceProblem.needsWifi);
    });

    test('signed out of its account says so until signed in again', () async {
      drive.error = const DriveError(DriveProblem.auth);
      await backup.save(id);
      expect(CloudAccounts.shared.byId(account.id)!.signedOut, isTrue);
      expect(BackupPlaces.stateOf(place()), PlaceState.failing);
      drive.error = null;
      CloudAccounts.shared.setSignedOut(account.id, false);
      expect(await backup.resume(id), isTrue);
      expect(BackupPlaces.stateOf(place()), PlaceState.ok);
    });

    test('counts files that can’t be read, until they can be', () async {
      await put('scores/1.pdf', 'one');
      await put('scores/2.pdf', 'two');
      await put('thumbs/x.png', 'picture');
      // Gone between being listed (in another isolate) and being read.
      await IOOverrides.runZoned(
        () => backup.save(id),
        createFile: (p) =>
            Zone.root.run(() => File(p.endsWith('2.pdf') ? '$p.gone' : p)),
      );
      expect(place().problem, isNull);
      expect(place().skipped, 1);
      final b = (await (await backup.openFolder(place().where)).list()).single;
      final paths = [for (final f in b.files) f.path];
      expect(paths, contains('scores/1.pdf'));
      expect(paths, isNot(contains('scores/2.pdf')));

      await backup.save(id);
      expect(place().skipped, 0);
    });

    test('tried again when nothing can be saved, its problem stays', () async {
      drive.error = const DriveError(DriveProblem.full);
      await backup.save(id);
      drive.error = null;
      PendingFiles.shared.replace(['scores/1.pdf']);
      addTearDown(() => PendingFiles.shared.replace(const []));
      expect(await backup.resume(id), isFalse);
      expect(BackupPlaces.stateOf(place()), PlaceState.failing);
      PendingFiles.shared.replace(const []);
      expect(await backup.resume(id), isTrue);
      expect(BackupPlaces.stateOf(place()), PlaceState.ok);
    });

    test('starts again when a PDF changes or goes while it’s saved', () async {
      await put('scores/1.pdf', 'one');
      final two = await put('scores/2.pdf', 'two');
      final three = await put('scores/3.pdf', 'three');
      var edited = false;
      void edit() {
        // The first file is in: the others still have to go up.
        if (edited || backup.doneBytes == 0) return;
        edited = true;
        two.writeAsStringSync('two, rearranged');
        three.deleteSync();
      }

      backup.addListener(edit);
      expect(await backup.save(id), isTrue);
      backup.removeListener(edit);
      expect(edited, isTrue);
      expect(place().problem, isNull);
      final b = (await (await backup.openFolder(place().where)).list()).single;
      final sizes = {for (final f in b.files) f.path: f.size};
      expect(sizes['scores/2.pdf'], 'two, rearranged'.length);
      expect(sizes, isNot(contains('scores/3.pdf')));
    });

    test('a PDF changed on its way leaves the place as another device '
        'has it', () async {
      final one = await put('scores/1.pdf', 'one');
      final at = BackupFolder.fileAt(hashBytes(utf8.encode('one')));
      drive.uploading = (path) {
        if (path != at) return;
        // Another device's backup has it too, by now.
        drive.put(at, 'one', DateTime.now());
        one.writeAsStringSync('two');
      };
      expect(await backup.save(id), isTrue);
      expect(utf8.decode(drive.files[at]!.bytes), 'one');
    });

    test('a hash remembered from other content doesn’t stop it', () async {
      final one = await put('scores/1.pdf', 'one');
      final prints = Fingerprints.load();
      await prints.of('scores/1.pdf');
      await prints.save();
      final at = one.lastModifiedSync();
      one
        ..writeAsStringSync('two')
        ..setLastModifiedSync(at);
      expect(await backup.save(id), isTrue);
      expect(
        drive.files,
        contains(BackupFolder.fileAt(hashBytes(utf8.encode('two')))),
      );
    });

    test('starts again when a PDF changes after its marks were read', () async {
      final one = await put('scores/1.pdf', 'one');
      await put('scores/2.pdf', 'two');
      final lock = BackupLock.take()!;
      addTearDown(lock.release);
      var asked = 0;
      await expectLater(
        uploadBackup(
          folder: await backup.openFolder(place().where),
          lock: lock,
          place: place(),
          // Asked before each file is looked at.
          stopped: () {
            if (asked++ == 0) one.writeAsStringSync('one, rearranged');
            return false;
          },
          onProgress: (_, _) {},
          onRead: () {},
        ),
        throwsA(isA<LibraryChanged>()),
      );
      expect(drive.uploads, isEmpty);
    });

    test(
      'is backed up without a file another app holds',
      () async {
        await put('scores/1.pdf', 'one');
        final two = await put('scores/2.pdf', 'two');
        final held = await two.open(mode: FileMode.append);
        await held.lock(FileLock.exclusive, 0, 100);
        await backup.save(id);
        await held.close();
        expect(place().problem, isNull);
        expect(place().last, isNotNull);
        expect(place().skipped, 1);
      },
      // Elsewhere a lock doesn't keep others from reading.
      skip: !Platform.isWindows,
    );
  });
}
