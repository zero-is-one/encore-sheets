import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:encore_sheets/core/known_problem.dart';
import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/models/score.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/core/storage/db/search_db.dart';
import 'package:encore_sheets/core/storage/library_check.dart';
import 'package:encore_sheets/core/storage/library_replaced.dart';
import 'package:encore_sheets/core/storage/pending_files.dart';
import 'package:encore_sheets/core/storage/secret_store.dart';
import 'package:encore_sheets/features/backup/places/backup_folder.dart';
import 'package:encore_sheets/features/backup/places/backup_lock.dart';
import 'package:encore_sheets/features/backup/places/backup_places.dart';
import 'package:encore_sheets/features/backup/places/backup_upload.dart';
import 'package:encore_sheets/features/backup/places/checkpoints.dart';
import 'package:encore_sheets/features/backup/places/copy_zip.dart';
import 'package:encore_sheets/features/backup/places/library_pack.dart';
import 'package:encore_sheets/features/backup/places/library_restore.dart';
import 'package:encore_sheets/features/import/cloud/cloud_accounts.dart';
import 'package:encore_sheets/features/import/cloud/cloud_service.dart';
import 'package:encore_sheets/features/reader/reader_models.dart';
import 'package:encore_sheets/features/reader/settings/general_settings.dart';
import 'package:encore_sheets/features/reader/settings/prefs_store.dart';
import 'package:encore_sheets/features/sync/cloud/sync_drive.dart';
import 'package:encore_sheets/features/sync/local/fingerprints.dart';
import 'package:flutter_test/flutter_test.dart';

import 'memory_drive.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tmp;
  late MemoryDrive drive;
  late MemoryDrive here;
  late BackupWhere cloud;
  late String id;
  late CloudAccount account;
  late BackupPlaces backup;
  late LibraryRestore restore;

  BackupPlaces fresh({bool mobile = false}) => BackupPlaces(
    open: (where) async => where.kind == PlaceKind.device ? here : drive,
    metered: () async => mobile,
  );

  /// As it is now: a save reads the places again.
  BackupPlace place() => backup.byId(id)!;

  Future<bool> save() => backup.save(id);

  Future<BackupPlace> again() async => (fresh()..load()).byId(id)!;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('encore_cloud_backup');
    SecretStore.fake = {};
    await AppStorage.init(dir: tmp);
    await Library.load();
    await Library.replaceWith(Library.sample());
    drive = MemoryDrive();
    here = MemoryDrive();
    account = await CloudAccounts.shared.add(
      service: CloudService.webDav,
      name: 'me',
    );
    cloud = (kind: PlaceKind.cloud, ref: account.id);
    backup = fresh();
    id = backup.add(cloud).id;
    // Nothing yet: the tests ask for each save.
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

  test('another library in place drops the files still to come', () async {
    final left = File('${tmp.path}/backup-restore.json')
      ..writeAsStringSync(
        jsonEncode({
          'from': whereToJson(cloud),
          'files': 1,
          'bytes': 3,
          'left': [
            {'p': 'scores/900.pdf', 'h': 'x', 's': 3},
          ],
        }),
      );
    addTearDown(() {
      if (left.existsSync()) left.deleteSync();
    });
    restore.load();
    expect(restore.active, isTrue);
    drive.error = const DriveError(DriveProblem.unreachable);
    await expectLater(
      restore.replacedBy(() async => throw StateError('bad file')),
      throwsStateError,
    );
    expect(restore.active, isTrue);
    await restore.replacedBy(() async {});
    expect(restore.active, isFalse);
    expect(left.existsSync(), isFalse);
  });

  /// Writes a file of the library; "scores/1.pdf" is score 1's.
  Future<void> put(String path, String text) async {
    final f = AppStorage.file(path);
    await f.parent.create(recursive: true);
    await f.writeAsString(text);
    for (final s in Library.shared.scores) {
      if (path != 'scores/${s.id}.pdf' || s.file == path) continue;
      Library.shared.update(s.copyWith(file: path));
      break;
    }
  }

  Future<BackupCopy> newest() async =>
      (await (await backup.openFolder(cloud)).list()).first;

  Future<void> downloaded() async {
    for (var i = 0; i < 200 && restore.active; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
  }

  test('uploads each file once, then only what changed', () async {
    await put('scores/1.pdf', 'one');
    await put('scores/2.pdf', 'two');
    await put('thumbs/x.png', 'picture');
    await save();
    expect(place().problem, isNull);
    expect(place().last, isNotNull);
    final info = await newest();
    expect(info.scores, Library.shared.scores.length);
    final paths = [for (final f in info.files) f.path];
    expect(
      paths,
      containsAll(['scores/1.pdf', 'scores/2.pdf', 'library.db.gz']),
    );
    expect(paths, isNot(contains('thumbs/x.png')));

    await put('scores/3.pdf', 'three');
    drive.uploads.clear();
    await save();
    final three = (await newest()).files.firstWhere(
      (f) => f.path == 'scores/3.pdf',
    );
    expect(drive.uploads, contains(BackupFolder.fileAt(three.hash)));
    for (final f in info.files.where((f) => f.path.endsWith('.pdf'))) {
      expect(drive.uploads, isNot(contains(BackupFolder.fileAt(f.hash))));
    }
  });

  test('a failed upload leaves no backup behind, and the next one goes '
      'on from it', () async {
    await put('scores/1.pdf', 'one');
    await put('scores/2.pdf', 'two');
    drive.failAfter = 1;
    await save();
    expect(place().problem, PlaceProblem.full);
    expect(BackupPlaces.stateOf(place()), PlaceState.failing);
    expect(drive.files.keys.where((p) => p.startsWith('backups/')), isEmpty);
    expect(drive.files, hasLength(1));
    drive.failAfter = null;
    await save();
    expect(place().problem, isNull);
    expect(await newest(), isNotNull);
  });

  test('a PDF gone from here stays in the backup, and counts as '
      'missing', () async {
    Library.shared.add(
      const Score(id: 900, title: 'A', composer: '', file: 'scores/900.pdf'),
    );
    await put('scores/900.pdf', 'music');
    await save();
    expect(place().skipped, 0);
    BackupFile? pdf(BackupCopy c) =>
        c.files.where((f) => f.path == 'scores/900.pdf').firstOrNull;
    final file = pdf(await newest());

    AppStorage.file('scores/900.pdf').deleteSync();
    for (final title in ['B', 'C']) {
      Library.shared.update(Library.shared.byId(900).copyWith(title: title));
      expect(await save(), isTrue);
      expect(place().skipped, 1);
      expect(pdf(await newest()), file);
      expect(drive.files, contains(BackupFolder.fileAt(file!.hash)));
    }

    // The one in the place is another library's once this one is replaced.
    LibraryReplaced.add(tmp.path, DateTime.now());
    addTearDown(() => File('${tmp.path}/library-replaced.json').deleteSync());
    Library.shared.update(Library.shared.byId(900).copyWith(title: 'D'));
    expect(await save(), isTrue);
    expect(place().skipped, 1);
    expect(pdf(await newest()), isNull);
  });

  test('one copy is kept current, and what only the last one had goes: '
      'its library at once, the rest after a week', () async {
    await put('scores/1.pdf', 'first');
    await save();
    final first = await newest();
    String at(BackupCopy c, String p) =>
        BackupFolder.fileAt(c.files.firstWhere((f) => f.path == p).hash);
    // Another device's unfinished upload, and one long abandoned.
    final fresh = BackupFolder.fileAt('f' * 40);
    final old = BackupFolder.fileAt('0' * 40);
    drive
      ..put(fresh, 'x', DateTime.now())
      ..put(old, 'x', DateTime(2020))
      // The user's own, in a folder of theirs.
      ..put('files/taxes.pdf', 'x', DateTime(2020));
    await put('scores/1.pdf', 'second edition');
    Library.shared.add(const Score(id: 900, title: 'New', composer: ''));
    expect(await save(), isTrue);
    expect(
      drive.files.keys.where((p) => p.startsWith('backups/')),
      hasLength(1),
    );
    expect((await newest()).scores, first.scores + 1);
    expect(drive.files, contains(fresh));
    expect(drive.files, isNot(contains(old)));
    expect(drive.files, contains('files/taxes.pdf'));
    // Unused, but newer than the grace period.
    expect(drive.files, contains(at(first, 'scores/1.pdf')));
    expect(drive.files, isNot(contains(at(first, 'library.db.gz'))));
  });

  test('pausing a place that waits its turn stops its first backup', () async {
    final first = save();
    backup.pause(id);
    expect(await first, isFalse);
    expect(place().last, isNull);
    expect(drive.uploads, isEmpty);
    expect(await backup.resume(id), isTrue);
  });

  test('what goes in, changed while a backup is made, is in the next '
      'one', () async {
    await put('scores/1.pdf', 'one');
    expect(await save(), isTrue);
    expect(place().changed, isFalse);
    var asked = false;
    backup = BackupPlaces(
      open: (_) async {
        if (!asked) backup.change(id, (p) => p.audio = !p.audio);
        asked = true;
        return drive;
      },
      metered: () async => false,
    )..load();
    expect(await save(), isTrue);
    expect(place().changed, isTrue);
    expect(await save(), isTrue);
    expect(place().changed, isFalse);
  });

  test('nothing is written when nothing changed', () async {
    await put('scores/1.pdf', 'one');
    await save();
    expect(place().changed, isFalse);
    drive.uploads.clear();
    expect(await save(), isTrue);
    expect(drive.uploads, isEmpty);
  });

  test('a manual place is saved to only when asked, and keeps the backups '
      'just before', () async {
    await save();
    backup.change(id, (p) => p.manual = true, contents: false);
    expect(BackupPlaces.stateOf(place()), PlaceState.ok);
    backup.change(id, (p) => p.keep = 2, contents: false);
    expect(place().changed, isFalse);

    Library.shared.add(const Score(id: 900, title: 'New', composer: ''));
    backup.change(id, (p) => p.audio = false);
    expect(BackupPlaces.stateOf(place()), PlaceState.manual);
    drive.uploads.clear();
    await backup.saveChanged();
    expect(drive.uploads, isEmpty);

    // All on one day: each is a copy of its own.
    for (var i = 0; i < 4; i++) {
      await put('scores/1.pdf', 'edition $i');
      expect(await backup.resume(id), isTrue);
    }
    expect(BackupPlaces.stateOf(place()), PlaceState.ok);
    final all = await (await backup.openFolder(cloud)).list();
    expect(all, hasLength(3));
    expect((await again()).manual, isTrue);
  });

  test('a manual place that can’t be reached waits for the user, however '
      'long', () async {
    await save();
    backup.change(id, (p) {
      p
        ..manual = true
        ..last = DateTime.now().subtract(const Duration(days: 30))
        ..problem = PlaceProblem.offline;
    });
    expect(BackupPlaces.stateOf(place()), PlaceState.manual);
    place().problem = PlaceProblem.full;
    expect(BackupPlaces.stateOf(place()), PlaceState.failing);
  });

  test('a copy that was asked for stays, in every place', () async {
    await save();
    await backup.save('device');
    expect(await backup.keepCopy(), 2);
    expect(backup.lastKept, isNotNull);
    backup.change(id, (p) => p.older = false);
    await put('scores/1.pdf', 'one');
    await save();
    final all = await (await backup.openFolder(cloud)).list();
    expect([for (final c in all) c.kept], [false, true]);
    expect(all.last.files.map((f) => f.path), isNot(contains('scores/1.pdf')));
    final device = await (await backup.openFolder((
      kind: PlaceKind.device,
      ref: '',
    ))).list();
    // Of the same moment, so it's one copy to the user.
    expect(device.where((c) => c.kept).single.made, all.last.made);
  });

  test('a copy counts the scores it holds, not one deleted while it’s '
      'made', () async {
    await put('scores/1.pdf', 'one');
    final scores = Library.shared.scores.length;
    void delete() {
      if (backup.doneBytes == 0 || Library.shared.scores.length < scores) {
        return;
      }
      Library.shared.trashScores([Library.shared.scores.last.id]);
    }

    backup.addListener(delete);
    await save();
    backup.removeListener(delete);
    expect(Library.shared.scores, hasLength(scores - 1));
    expect((await newest()).scores, scores);
  });

  test('the library goes up packed, without the text of its PDFs, which '
      'is read again after a restore', () async {
    final score = Library.shared.scores.first;
    final db = Library.database!;
    await db.putPageText(score.id, 'now', ['Lacrimosa dies illa']);
    AppStorage.write('ink/${score.id}', {
      '0': [
        {'k': 'text', 't': 'breathe'},
      ],
    });
    await save();
    // What's here is as it was.
    expect(await db.searchPages('lacrimosa'), hasLength(1));
    final info = await newest();
    final f = info.files.firstWhere((f) => f.path == LibraryPack.path);
    expect(info.files.map((f) => f.path), isNot(contains('library.db')));
    final raw = gzip.decode(drive.files[BackupFolder.fileAt(f.hash)]!.bytes);
    expect(f.size, lessThan(raw.length ~/ 2));
    expect(String.fromCharCodes(raw), isNot(contains('Lacrimosa')));
    // More text read is no change to back up.
    await db.putPageText(score.id, 'later', ['Dona eis requiem']);
    drive.uploads.clear();
    await save();
    expect(drive.uploads, isEmpty);

    final count = Library.shared.scores.length;
    await Library.replaceWith(Library.fromJson({'scores': <Object?>[]}));
    await restore.start(cloud, info);
    expect(Library.shared.scores, hasLength(count));
    expect('${AppStorage.read('ink/${score.id}')}', contains('breathe'));
    final restored = Library.database!;
    expect(await restored.pageTextState(), isEmpty);
    expect(await restored.searchPages('lacrimosa'), isEmpty);
    await restored.putPageText(score.id, 'now', ['Lacrimosa dies illa']);
    expect(await restored.searchPages('lacrimosa'), hasLength(1));
  });

  test('a backup from before the library was packed still restores, and '
      'one file of either holds the library itself', () async {
    await save();
    final count = Library.shared.scores.length;
    final info = await newest();
    final f = info.files.firstWhere((f) => f.path == LibraryPack.path);
    final raw = gzip.decode(drive.files[BackupFolder.fileAt(f.hash)]!.bytes);
    final hash = hashBytes(raw);
    await drive.write(BackupFolder.fileAt(hash), Uint8List.fromList(raw));
    final json = jsonDecode(utf8.decode(info.encode())) as Map;
    json['format'] = 'encore-backup';
    for (final e in (json['files'] as List).cast<Map<Object?, Object?>>()) {
      if (e['p'] != LibraryPack.path) continue;
      e
        ..['p'] = 'library.db'
        ..['h'] = hash
        ..['s'] = raw.length;
    }
    final old = BackupCopy.decode(utf8.encode(jsonEncode(json)));

    final folder = await backup.openFolder(cloud);
    for (final c in [info, old]) {
      final out = File('${tmp.path}/one.zip');
      await zipCopy(folder, c, out);
      final zip = ZipDecoder().decodeBytes(out.readAsBytesSync());
      expect(zip.findFile('library.db')!.content, raw);
      expect(zip.findFile(LibraryPack.path), isNull);
    }

    await Library.replaceWith(Library.fromJson({'scores': <Object?>[]}));
    await restore.start(cloud, old);
    expect(Library.shared.scores, hasLength(count));
  });

  test('a problem in one place leaves the others alone', () async {
    drive.error = const DriveError(DriveProblem.full);
    final (bad, good) = await (save(), backup.save('device')).wait;
    expect((bad, good), (false, true));
    expect(BackupPlaces.stateOf(place()), PlaceState.failing);
    expect(BackupPlaces.stateOf(backup.byId('device')!), PlaceState.ok);
  });

  test('removing a place keeps what is there', () async {
    await save();
    final files = drive.files.length;
    backup.remove(id);
    expect(backup.places.map((p) => p.id), ['device']);
    expect(drive.files, hasLength(files));
    // Added again, it goes on from it.
    id = backup.add(cloud).id;
    drive.uploads.clear();
    await save();
    expect(place().last, isNotNull);
    expect(drive.files, hasLength(files));
  });

  test('moved to another account, it starts anew there', () async {
    await save();
    final other = MemoryDrive();
    final old = drive;
    drive = other;
    backup.move(id, (kind: PlaceKind.cloud, ref: 'other'));
    expect(place().last, isNull);
    await save();
    expect(other.files, isNotEmpty);
    expect(old.files, isNotEmpty);
  });

  test('an unreadable backup keeps every file: they may be its own', () async {
    drive
      ..put('backups/other/2020.json', 'broken', DateTime(2020))
      ..put(BackupFolder.fileAt('0' * 40), 'x', DateTime(2020));
    for (var i = 0; i < 4; i++) {
      await save();
    }
    expect(drive.files, contains(BackupFolder.fileAt('0' * 40)));
    expect(drive.files, contains('backups/other/2020.json'));
  });

  test('waits for Wi-Fi unless mobile data is allowed', () async {
    backup = fresh(mobile: true)..load();
    await save();
    expect(place().problem, PlaceProblem.needsWifi);
    expect(BackupPlaces.stateOf(place()), PlaceState.wifi);
    expect(drive.files, isEmpty);
    // This once.
    expect(await backup.resume(id, cellular: true), isTrue);
    await put('scores/1.pdf', 'one');
    expect(await save(), isFalse);
    backup.change(id, (p) => p.cellular = true);
    expect(await save(), isTrue);
    expect(place().problem, isNull);
  });

  test('leaves recordings out when asked', () async {
    await put('audio/1/take_1.m4a', 'sound');
    backup.change(id, (p) => p.audio = false);

    await save();
    final info = await newest();
    expect(info.audio, isFalse);
    expect(
      info.files.map((f) => f.path),
      isNot(contains('audio/1/take_1.m4a')),
    );
  });

  test('each place keeps settings of its own after a restart', () async {
    backup
      ..change(id, (p) {
        p
          ..every = CheckpointEvery.month
          ..keep = 3
          ..cellular = true;
      })
      ..change('device', (p) => p.older = false);
    await save();
    final p = await again();
    expect(p.where, cloud);
    expect((p.every, p.keep, p.cellular), (CheckpointEvery.month, 3, true));
    expect(p.last, place().last);
    final device = (fresh()..load()).byId('device')!;
    expect((device.older, device.every), (false, CheckpointEvery.week));
    expect((fresh()..load()).prompted, isTrue);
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
    await save();
    final info = await newest();

    await Library.replaceWith(Library.fromJson({'scores': <Object?>[]}));
    await put('scores/1.pdf', 'different music');
    await put('scores/9.pdf', 'not in the backup');
    drive.hold = true;
    await AppStorage.flush();
    GeneralSettings.shared.flip = FlipScores.off;
    await restore.start(cloud, info);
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
    await save();
    expect(drive.files, hasLength(backups));

    drive.release();
    await downloaded();
    expect(AppStorage.file('scores/1.pdf').readAsStringSync(), 'one');
    expect(PendingFiles.shared.isEmpty, isTrue);
    expect(place().last, isNotNull);
  });

  test('the copy from just before a restore stays, so it can be '
      'undone', () async {
    await save();
    await backup.keepCopy(ids: [id]);
    final old = await newest();
    expect(old.kept, isTrue);
    Library.shared.add(const Score(id: 900, title: 'New', composer: ''));
    await save();
    final count = Library.shared.scores.length;
    await restore.start(cloud, old);
    await downloaded();
    for (var i = 0; i < 3; i++) {
      await put('scores/$i.pdf', 'edit $i');
      expect(await save(), isTrue);
    }
    final all = await (await backup.openFolder(cloud)).list();
    expect(
      [
        for (final c in all)
          if (!c.kept) c.scores,
      ],
      [count - 1, count],
    );
  });

  test(
    'restore verifies local bytes even when size and timestamp match',
    () async {
      await put('scores/1.pdf', 'one');
      final f = AppStorage.file('scores/1.pdf');
      final stamp = f.lastModifiedSync();
      await save();
      final info = await newest();
      f.writeAsStringSync('two');
      f.setLastModifiedSync(stamp);
      await restore.start(cloud, info);
      await downloaded();
      expect(f.readAsStringSync(), 'one');
    },
  );

  test('goes on downloading after a restart', () async {
    await put('scores/1.pdf', 'one');
    await save();
    final info = await newest();
    AppStorage.file('scores/1.pdf').deleteSync();
    drive.hold = true;
    await restore.start(cloud, info);
    restore.reset();
    expect(PendingFiles.shared.isEmpty, isTrue);

    drive.release();
    restore.load();
    expect(restore.active, isTrue);
    await restore.resume();
    await downloaded();
    expect(AppStorage.file('scores/1.pdf').readAsStringSync(), 'one');
    expect(File('${tmp.path}/backup-restore.json').existsSync(), isFalse);
  });

  test('a file lost from the cloud is skipped, and one that is not what '
      'the backup says is never used', () async {
    await put('scores/1.pdf', 'one');
    await put('scores/2.pdf', 'two');
    await save();
    final info = await newest();
    String at(String p) =>
        BackupFolder.fileAt(info.files.firstWhere((f) => f.path == p).hash);
    drive.files.remove(at('scores/1.pdf'));
    drive.put(at('scores/2.pdf'), 'bad', DateTime.now());
    AppStorage.file('scores/1.pdf').deleteSync();
    AppStorage.file('scores/2.pdf').deleteSync();
    await restore.start(cloud, info);
    await downloaded();
    expect(restore.lost, 2);
    expect(restore.incomplete, isTrue);
    expect(restore.doneFiles, 0);
    expect(restore.progress, 0);
    expect(PendingFiles.shared.isEmpty, isTrue);
    expect(AppStorage.file('scores/1.pdf').existsSync(), isFalse);
    expect(AppStorage.file('scores/2.pdf').existsSync(), isFalse);
    drive.put(at('scores/1.pdf'), 'one', DateTime.now());
    await restore.retryMissing();
    expect(restore.doneFiles, 1);
    expect(restore.progress, 0.5);
    expect(restore.firstMissing, 'scores/2.pdf');
    restore.reset();
    restore.load();
    expect(restore.active, isTrue);
    drive.put(at('scores/2.pdf'), 'two', DateTime.now());
    await restore.resume();
    expect(restore.progress, 1);
    expect(restore.incomplete, isFalse);
    expect(AppStorage.file('scores/2.pdf').readAsStringSync(), 'two');
  });

  test('a failed start changes nothing here', () async {
    await put('scores/1.pdf', 'one');
    await save();
    final info = await newest();
    await put('scores/1.pdf', 'kept');
    drive.files.remove(
      BackupFolder.fileAt(
        info.files.firstWhere((f) => f.path == 'library.db.gz').hash,
      ),
    );
    await expectLater(
      restore.start(cloud, info),
      throwsA(isA<BackupFileLost>()),
    );
    expect(AppStorage.file('scores/1.pdf').readAsStringSync(), 'kept');
    expect(restore.active, isFalse);
  });

  test(
    'a newer app version\'s backup is refused; signing out is noted',
    () async {
      await save();
      final i = await newest();
      final newer = BackupCopy(
        deviceId: i.deviceId,
        deviceName: i.deviceName,
        made: i.made,
        scores: i.scores,
        setlists: i.setlists,
        files: i.files,
        schema: 9999,
      );
      await expectLater(
        restore.start(cloud, newer),
        throwsA(isA<BackupTooNew>()),
      );
      drive.error = const DriveError(DriveProblem.auth);
      await save();
      expect(place().problem, PlaceProblem.signedOut);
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
    var asked = false;
    final background = BackupPlaces(
      open: (where) async {
        if (where.kind == PlaceKind.device) return here;
        // The app, meanwhile.
        if (!asked) backup.change(id, (p) => p.keep = 9);
        asked = true;
        return drive;
      },
      metered: () async => false,
    );
    await background.saveChanged();
    expect((await newest()).scores, Library.shared.scores.length);
    backup.load();
    final p = place();
    expect(p.last, isNotNull);
    expect(p.keep, 9);
    // It may not have what was changed in the app since.
    expect(p.changed, isTrue);
  });

  test('an edit backed up to one place is still to come for the others, '
      'whether that works or not', () async {
    await save();
    await backup.save('device');
    // Nothing looked for changes since the last ones were noted.
    await save();
    await backup.save('device');
    expect(place().changed, isFalse);
    expect(backup.byId('device')!.changed, isFalse);

    Library.shared.add(const Score(id: 900, title: 'New', composer: ''));
    expect(await backup.save('device'), isTrue);
    expect(backup.byId('device')!.changed, isFalse);
    expect(place().changed, isTrue);
    expect(await save(), isTrue);
    expect(place().changed, isFalse);

    // The one asked for can't be reached: the edit isn't taken for seen.
    Library.shared.add(const Score(id: 901, title: 'Newer', composer: ''));
    drive.error = const DriveError(DriveProblem.unreachable);
    expect(await save(), isFalse);
    drive.error = null;
    expect(await backup.save('device'), isTrue);
    expect(place().changed, isTrue);
  });

  test(
    'a sound copy restored over a damaged library is backed up again',
    () async {
      await put('scores/1.pdf', 'one');
      await save();
      LibraryCheck.suspect = true;
      expect(await save(), isFalse);
      expect(place().problem, PlaceProblem.damaged);

      await restore.start(cloud, await newest());
      expect(LibraryCheck.suspect, isFalse);
      expect(place().problem, isNull);
      await downloaded();
      expect(await save(), isTrue);
    },
  );

  test('the preferences each backup saves are no change for the others, '
      'unless they did', () async {
    // As once the app has loaded them.
    AppStorage.beforeFlush.add(PrefsStore.save);
    addTearDown(() => AppStorage.beforeFlush.remove(PrefsStore.save));
    await save();
    await backup.save('device');
    await save();
    await backup.save('device');
    expect(place().changed, isFalse);
    expect(backup.byId('device')!.changed, isFalse);

    final pages = ReaderMemory.lastPage;
    addTearDown(() => ReaderMemory.lastPage = pages);
    ReaderMemory.lastPage = {1: 4};
    await backup.save('device');
    expect(place().changed, isTrue);
    PrefsStore.load();
    expect(ReaderMemory.lastPage, {1: 4});
  });

  test('a PDF that goes as the backup is made stays in it, as one gone '
      'before', () async {
    Library.shared.add(
      const Score(id: 900, title: 'A', composer: '', file: 'scores/900.pdf'),
    );
    await put('scores/900.pdf', 'music');
    await save();
    BackupFile? pdf(BackupCopy c) =>
        c.files.where((f) => f.path == 'scores/900.pdf').firstOrNull;
    final file = pdf(await newest());
    expect(file, isNotNull);
    final lock = BackupLock.take()!;
    addTearDown(lock.release);
    final made = await uploadBackup(
      folder: await backup.openFolder(cloud),
      lock: lock,
      place: place(),
      // Asked once what goes in is listed.
      stopped: () {
        final f = AppStorage.file('scores/900.pdf');
        if (f.existsSync()) f.deleteSync();
        return false;
      },
      onRead: () {},
      onProgress: (_, _) {},
    );
    expect(made!.skipped, 1);
    expect(pdf(made.copy), file);
  });
}
