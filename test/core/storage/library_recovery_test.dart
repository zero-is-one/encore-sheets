import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:encore_sheets/core/device_id.dart';
import 'package:encore_sheets/core/device_name.dart';
import 'package:encore_sheets/core/known_problem.dart';
import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/models/score.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/core/storage/backup.dart';
import 'package:encore_sheets/core/storage/daily_snapshot.dart';
import 'package:encore_sheets/core/storage/db/library_db.dart' show LibraryDb;
import 'package:encore_sheets/core/storage/library_arrival.dart';
import 'package:encore_sheets/core/storage/library_check.dart';
import 'package:encore_sheets/core/storage/library_recovery.dart';
import 'package:encore_sheets/features/backup/places/backup_places.dart';
import 'package:encore_sheets/features/backup/places/copy_zip.dart';
import 'package:encore_sheets/features/backup/places/place_drives.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

String _name(int id) => 'Recovered score $id';

void main() {
  late Directory tmp;
  late File db;

  /// A library of [count] scores, each with a PDF.
  Future<void> fill(int count) async {
    final lib = Library.shared;
    lib.batch(() {
      for (var i = 0; i < count; i++) {
        final id = lib.nextScoreId;
        lib.add(
          Score(
            id: id,
            title: 'Study $id',
            composer: 'Anna',
            pages: 2,
            file: 'scores/$id.pdf',
          ),
        );
        AppStorage.file('scores/$id.pdf')
          ..createSync(recursive: true)
          ..writeAsStringSync('pdf $id');
      }
    });
    await AppStorage.flush();
  }

  /// Closes the library, as when the app quits (all in one file).
  Future<void> quit() async {
    await AppStorage.flush();
    await Library.database!.customStatement('PRAGMA wal_checkpoint(TRUNCATE)');
    await Library.close();
    AppStorage.closeDatabase();
  }

  void wreck() => db.writeAsStringSync('not a database at all' * 500);

  List<File> aside(String name) => [
    for (final e in Directory('${tmp.path}/damaged').listSync(recursive: true))
      if (e is File && e.uri.pathSegments.last == name) e,
  ];

  /// What's on disk now, as the app being closed would leave it.
  Directory freeze() {
    final to = Directory('${tmp.path}/frozen');
    for (final e in tmp.listSync(recursive: true)) {
      if (e is! File) continue;
      File('${to.path}${e.path.substring(tmp.path.length)}')
        ..createSync(recursive: true)
        ..writeAsBytesSync(e.readAsBytesSync());
    }
    return to;
  }

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('encore_recovery');
    expect(await LibraryRecovery.open(dir: tmp), isNull);
    db = AppStorage.file('library.db');
  });

  tearDown(() async {
    await Library.close();
    AppStorage.reset();
    await tmp.delete(recursive: true);
  });

  test('a damaged library goes back to a snapshot; scores added since '
      'come back from their PDFs, and the damaged file is kept', () async {
    await fill(2);
    AppStorage.write('marks/1', {'key': 'kept'});
    AppStorage.write('searches', {'recent': 'old'});
    await AppStorage.flush();
    await Backups.snapshot(Backups.daily);
    await fill(1);
    AppStorage.write('searches', {'recent': 'now'});
    await quit();
    wreck();

    final failure = await LibraryRecovery.open(dir: tmp);
    expect(failure?.trouble, LibraryTrouble.damaged);
    expect(failure?.canOpenAnyway, isFalse);
    final copy = (await LibraryRecovery.copies()).single;
    expect((copy.kind, copy.scores), (RecoveryKind.daily, 2));

    final done = await LibraryRecovery.restore(
      await copy.open(),
      nameFor: _name,
    );
    expect(done, (scores: 3, fromPdfs: 1));
    expect(Library.shared.byId(1).title, 'Study 1');
    expect(Library.shared.byId(3).title, 'Recovered score 3');
    expect(AppStorage.read('marks/1')?['key'], 'kept');
    // This device's settings stay as they were.
    expect(AppStorage.read('searches')?['recent'], 'now');
    expect(AppStorage.file('scores/3.pdf').readAsStringSync(), 'pdf 3');
    // The next import takes a new id, so it can't write over a PDF.
    expect(Library.shared.nextScoreId, 4);
    expect(
      aside('library.db').single.readAsStringSync(),
      startsWith('not a database'),
    );

    // All of it was saved: the next launch opens it.
    await quit();
    expect(await LibraryRecovery.open(dir: tmp), isNull);
    expect(Library.shared.scores, hasLength(3));
  });

  test('a score in the Trash of an old snapshot keeps its PDF', () async {
    await fill(2);
    final day = DateTime.now().subtract(const Duration(days: 40));
    await Library.replaceWith(
      Library.fromJson({
        'scores': [Library.shared.byId(1).toJson()],
        'trash': [
          {
            'score': Library.shared.byId(2).toJson(),
            'deletedAt': day.toIso8601String(),
          },
        ],
      }),
    );
    await Backups.snapshot(Backups.daily);
    await quit();
    wreck();
    expect(await LibraryRecovery.open(dir: tmp), isNotNull);
    final copy = (await LibraryRecovery.copies()).single;
    await LibraryRecovery.restore(await copy.open(), nameFor: _name);
    await quit();
    expect(await LibraryRecovery.open(dir: tmp), isNull);
    expect(Library.shared.trash.single.score.title, 'Study 2');
    expect(AppStorage.file('scores/2.pdf').readAsStringSync(), 'pdf 2');
  });

  test('a full backup never writes over a PDF that changed since', () async {
    await fill(2);
    final zip = File('${tmp.path}/b.zip');
    await Backups.writeFull(zip);
    AppStorage.file('scores/2.pdf').writeAsStringSync('cropped');
    AppStorage.file('scores/1.pdf').deleteSync();
    await quit();
    wreck();
    expect(await LibraryRecovery.open(dir: tmp), isNotNull);
    await LibraryRecovery.restore(zip, nameFor: _name);
    expect(AppStorage.file('scores/1.pdf').readAsStringSync(), 'pdf 1');
    expect(AppStorage.file('scores/2.pdf').readAsStringSync(), 'pdf 2');
    expect(aside('2.pdf').single.readAsStringSync(), 'cropped');
  });

  test('closed in the middle of a recovery, the next launch still adds the '
      'scores of the PDFs', () async {
    await fill(3);
    await quit();
    wreck();
    expect(await LibraryRecovery.open(dir: tmp), isNotNull);
    // The new library is in place, the PDFs aren't in it yet.
    Directory? frozen;
    void closed() => frozen ??= freeze();
    Library.replaced.addListener(closed);
    addTearDown(() => Library.replaced.removeListener(closed));
    await LibraryRecovery.rebuildFromPdfs(nameFor: _name);
    Library.replaced.removeListener(closed);
    await quit();

    // The background backup finds nothing to save meanwhile, and leaves
    // the library alone.
    AppStorage.readOnly = true;
    await AppStorage.init(dir: frozen);
    await Library.load();
    expect(Library.shared.scores, isEmpty);
    await Library.close();
    AppStorage.reset();

    expect(await LibraryRecovery.open(dir: frozen), isNull);
    expect(
      {for (final s in Library.shared.scores) s.id: s.title},
      {for (var i = 1; i <= 3; i++) i: 'Recovered score $i'},
    );
    expect(LibraryArrival.isHere, isFalse);
  });

  test('a PDF named after a piece of the copy becomes a score', () async {
    await fill(1);
    final book = Library.shared.byId(1);
    Library.shared.add(
      Score(id: 2, title: 'Piece', parent: book.uid, from: 1, to: 1),
    );
    await AppStorage.flush();
    final zip = File('${tmp.path}/b.zip');
    await Backups.writeFull(zip);
    // This device's own library, which can't be read.
    AppStorage.file('scores/2.pdf').writeAsStringSync('mine');
    await quit();
    wreck();
    expect(await LibraryRecovery.open(dir: tmp), isNotNull);

    final done = await LibraryRecovery.restore(zip, nameFor: _name);
    expect(done, (scores: 3, fromPdfs: 1));
    expect(Library.shared.byId(2).parent, book.uid);
    final found = Library.shared.byId(3);
    expect(File(Library.pathOf(found)!).readAsStringSync(), 'mine');
  });

  test('a second try still names the scores as the damaged library did, and '
      'so does the next launch', () async {
    await fill(2);
    await quit();
    Library.documentChanged = (_) => throw const FileSystemException('full');
    addTearDown(() => Library.documentChanged = null);
    await expectLater(
      LibraryRecovery.rebuildFromPdfs(nameFor: _name),
      throwsA(isA<FileSystemException>()),
    );
    Library.documentChanged = null;
    final frozen = freeze();
    const named = {1: 'Study 1', 2: 'Study 2'};
    Map<int, String> titles() => {
      for (final s in Library.shared.scores) s.id: s.title,
    };
    await LibraryRecovery.rebuildFromPdfs(nameFor: _name);
    expect(titles(), named);
    await quit();
    expect(await LibraryRecovery.open(dir: frozen), isNull);
    expect(titles(), named);
  });

  test('what a recovery replaced stays while it cannot be put away, however '
      'often it is tried again', () async {
    await fill(2);
    final zip = File('${tmp.path}/b.zip');
    await Backups.writeFull(zip);
    // Another library since, with the same ids.
    await Library.replaceWith(
      Library.fromJson({
        'scores': [
          for (var i = 1; i <= 2; i++)
            Score(id: i, title: 'Theirs $i', composer: '').toJson(),
        ],
      }),
    );
    for (var i = 1; i <= 2; i++) {
      AppStorage.file('scores/$i.pdf').writeAsStringSync('their $i');
    }
    await quit();
    final damaged = File('${tmp.path}/damaged')..writeAsStringSync('');
    Library.documentChanged = (_) => throw const FileSystemException('full');
    addTearDown(() => Library.documentChanged = null);
    for (var i = 0; i < 2; i++) {
      await expectLater(
        LibraryRecovery.restore(zip, nameFor: _name),
        throwsA(isA<FileSystemException>()),
      );
    }
    Library.documentChanged = null;
    final old = File('${AppStorage.root!.path}.replaced/library.db');
    expect(old.existsSync(), isTrue);

    // The app opens with all of it, and restores nothing over it either.
    expect(await LibraryRecovery.open(dir: tmp), isNull);
    Map<String, String> music() => {
      for (final s in Library.shared.scores)
        s.title: File(Library.pathOf(s)!).readAsStringSync(),
    };
    final all = {
      for (var i = 1; i <= 2; i++) ...{
        'Study $i': 'pdf $i',
        'Theirs $i': 'their $i',
      },
    };
    expect(music(), all);
    await expectLater(
      Backups.restoreFile(zip),
      throwsA(isA<FileSystemException>()),
    );
    expect(old.existsSync(), isTrue);
    expect(music(), all);

    await quit();
    damaged.deleteSync();
    expect(await LibraryRecovery.open(dir: tmp), isNull);
    expect(music(), all);
    expect(old.existsSync(), isFalse);
    expect(aside('library.db'), hasLength(1));
  });

  test('a background backup makes no library where it is missing', () async {
    await fill(1);
    await quit();
    db.deleteSync();
    AppStorage.readOnly = true;
    await AppStorage.init(dir: tmp);
    await Library.load();
    expect(Library.shared.scores, isEmpty);
    await Library.close();
    AppStorage.reset();
    expect(db.existsSync(), isFalse);
    final failure = await LibraryRecovery.open(dir: tmp);
    expect(failure?.trouble, LibraryTrouble.missing);
  });

  test('a recovery that fails part way leaves the PDFs as they were', () async {
    await fill(2);
    final zip = File('${tmp.path}/b.zip');
    await Backups.writeFull(zip);
    AppStorage.file('scores/1.pdf').writeAsStringSync('cropped');
    await quit();
    // Stands for a disk that's full by the second one.
    AppStorage.file('scores/2.pdf').deleteSync();
    Directory(AppStorage.file('scores/2.pdf').path).createSync();
    wreck();
    expect(await LibraryRecovery.open(dir: tmp), isNotNull);
    final before = db.readAsBytesSync();
    await expectLater(
      LibraryRecovery.restore(zip, nameFor: _name),
      throwsA(isA<FileSystemException>()),
    );
    expect(AppStorage.file('scores/1.pdf').readAsStringSync(), 'cropped');
    expect(db.readAsBytesSync(), before);
    expect(Directory('${tmp.path}/damaged').existsSync(), isFalse);
  });

  test('a copy of another library never takes this one’s PDFs, with or '
      'without its own', () async {
    Map<String, String?> music() => {
      for (final s in Library.shared.scores)
        s.title: switch (Library.pathOf(s)) {
          final path? => File(path).readAsStringSync(),
          _ => null,
        },
    };
    await fill(2);
    final zip = File('${tmp.path}/b.zip');
    await Backups.writeFull(zip);
    await Backups.snapshot(Backups.beforeRestore);
    // Another library since, with the same ids.
    await Library.replaceWith(
      Library.fromJson({
        'scores': [
          for (var i = 1; i <= 3; i++)
            Score(
              id: i,
              title: 'Theirs $i',
              composer: '',
              file: 'scores/$i.pdf',
            ).toJson(),
        ],
      }),
    );
    for (var i = 1; i <= 3; i++) {
      AppStorage.file('scores/$i.pdf').writeAsStringSync('their $i');
    }
    await quit();
    final theirs = {for (var i = 1; i <= 3; i++) 'Theirs $i': 'their $i'};
    final other = freeze();
    for (final (copy, dir, mine) in [
      ((await Backups.snapshots()).single.file, tmp, null),
      (zip, other, 'pdf'),
    ]) {
      await AppStorage.locate(dir: dir);
      final done = await LibraryRecovery.restore(copy, nameFor: _name);
      expect(done, (scores: 5, fromPdfs: 3));
      expect(music(), {
        for (var i = 1; i <= 2; i++) 'Study $i': mine == null ? null : 'pdf $i',
        ...theirs,
      });
      await quit();
    }
  });

  group('nothing can be read of the damaged library:', () {
    Map<String, String?> music() => {
      for (final s in Library.shared.scores)
        s.title: switch (Library.pathOf(s)) {
          final path? => File(path).readAsStringSync(),
          _ => null,
        },
    };
    Future<Recovered> back(RecoveryKind kind) async {
      final copy = (await LibraryRecovery.copies()).firstWhere(
        (c) => c.kind == kind,
      );
      return LibraryRecovery.restore(
        await copy.open(),
        nameFor: _name,
        of: copy,
      );
    }

    /// Another library is put here, with the same ids.
    Future<void> theirs() async {
      final zip = File('${tmp.path}/other.zip');
      final mine = Library.shared.scores;
      await Library.replaceWith(
        Library.fromJson({
          'scores': [
            for (var i = 1; i <= 2; i++)
              Score(
                id: i,
                title: 'Theirs $i',
                composer: '',
                file: 'scores/$i.pdf',
              ).toJson(),
          ],
        }),
      );
      await Backups.writeFull(zip);
      await Library.replaceWith(
        Library.fromJson({
          'scores': [for (final s in mine) s.toJson()],
        }),
      );
      await Backups.restoreFile(zip);
      for (var i = 1; i <= 2; i++) {
        AppStorage.file('scores/$i.pdf').writeAsStringSync('their $i');
      }
      await AppStorage.flush();
    }

    const apart = {
      'Study 1': null,
      'Study 2': null,
      'Recovered score 3': 'their 1',
      'Recovered score 4': 'their 2',
    };

    test('a copy from before another one came gets none of its PDFs, also on '
        'a second try', () async {
      await fill(2);
      await Backups.snapshot(Backups.daily);
      await theirs();
      await quit();
      wreck();
      final frozen = freeze();
      Library.documentChanged = (_) => throw const FileSystemException('full');
      addTearDown(() => Library.documentChanged = null);
      await expectLater(
        back(RecoveryKind.daily),
        throwsA(isA<FileSystemException>()),
      );
      Library.documentChanged = null;
      await back(RecoveryKind.daily);
      expect(music(), apart);
      await quit();

      // Without the date, as after a month, the snapshot's reason tells.
      File('${frozen.path}/library-replaced.json').deleteSync();

      await AppStorage.locate(dir: frozen);
      await back(RecoveryKind.beforeRestore);
      expect(music(), apart);
    });

    test('the copy a recovery went back to is of this library, also when it '
        'was of another one before', () async {
      const mine = {'Study 1': 'pdf 1', 'Study 2': 'pdf 2'};
      await fill(2);
      await Backups.snapshot(Backups.daily);
      for (var i = 0; i < 2; i++) {
        await quit();
        wreck();
        await back(RecoveryKind.daily);
        expect(music(), mine, reason: '$i');
      }
      await theirs();
      for (var i = 0; i < 2; i++) {
        await quit();
        wreck();
        await back(RecoveryKind.beforeRestore);
        expect(music(), apart, reason: '$i');
      }
    });

    test('a copy of the library itself keeps them, also after starting '
        'again from the PDFs failed', () async {
      await fill(1);
      await theirs();
      await Backups.snapshot(Backups.daily);
      await quit();
      wreck();
      Library.documentChanged = (_) => throw const FileSystemException('full');
      addTearDown(() => Library.documentChanged = null);
      await expectLater(
        LibraryRecovery.rebuildFromPdfs(nameFor: _name),
        throwsA(isA<FileSystemException>()),
      );
      Library.documentChanged = null;
      await back(RecoveryKind.daily);
      expect(music(), {'Theirs 1': 'their 1', 'Theirs 2': 'their 2'});
    });
  });

  test('a copy that is damaged, or no backup, changes nothing', () async {
    await fill(1);
    await quit();
    wreck();
    await LibraryRecovery.open(dir: tmp);
    final before = db.readAsBytesSync();
    final junk = File('${tmp.path}/junk.zip')..writeAsStringSync('junk');
    await expectLater(
      LibraryRecovery.restore(junk, nameFor: _name),
      throwsA(anything),
    );
    expect(db.readAsBytesSync(), before);
    expect(Directory('${tmp.path}/damaged').existsSync(), isFalse);
    expect(File('${tmp.path}/library-recovered.db').existsSync(), isFalse);
  });

  test('a lost database is not taken for a first launch', () async {
    await fill(2);
    await quit();
    db.deleteSync();
    final failure = await LibraryRecovery.open(dir: tmp);
    expect(failure?.trouble, LibraryTrouble.missing);
    expect(db.existsSync(), isFalse);

    final done = await LibraryRecovery.rebuildFromPdfs(nameFor: _name);
    expect(done, (scores: 2, fromPdfs: 2));
  });

  test('damage inside the file is found by the daily check, kept out of '
      'the snapshots, and asked about at the next launch', () async {
    await fill(400);
    await DailySnapshot.runIfDue();
    expect(LibraryCheck.suspect, isFalse);
    expect(await Backups.snapshots(), hasLength(1));
    await quit();

    // Wipe a page of the scores table that isn't its first.
    final bytes = db.readAsBytesSync();
    final pageSize = ByteData.sublistView(bytes, 16, 18).getUint16(0);
    final at = String.fromCharCodes(bytes).indexOf('Study 200Anna');
    expect(at, isPositive);
    final page = at ~/ pageSize * pageSize;
    final random = Random(1);
    for (var i = page; i < page + pageSize; i++) {
      bytes[i] = random.nextInt(256);
    }
    db.writeAsBytesSync(bytes);

    expect(await LibraryCheck.problemIn(db), isNotNull);
    LibraryCheck.suspect = true;
    final failure = await LibraryRecovery.open(dir: tmp);
    expect(failure?.trouble, LibraryTrouble.damaged);
    expect(failure?.canOpenAnyway, isTrue);

    // The titles that can still be read are used.
    final done = await LibraryRecovery.rebuildFromPdfs(nameFor: _name);
    expect(done.scores, 400);
    expect(Library.shared.byId(1).title, 'Study 1');
    expect(Library.shared.byId(400).title, 'Study 400');
    expect(Library.shared.byId(200).title, 'Recovered score 200');
    expect(LibraryCheck.suspect, isFalse);
  });

  test(
    'a copy of a damaged library that fails leaves nothing behind',
    () async {
      await fill(400);
      await quit();
      final bytes = db.readAsBytesSync();
      final pageSize = ByteData.sublistView(bytes, 16, 18).getUint16(0);
      final at = String.fromCharCodes(bytes).indexOf('Study 200Anna');
      final page = at ~/ pageSize * pageSize;
      bytes.fillRange(page, page + pageSize, 255);
      db.writeAsBytesSync(bytes);
      // Opened, not looked through.
      AppStorage.openDatabase();
      try {
        await Library.load();
      } on Object {
        // It can't be read whole, but it's open.
      }

      await expectLater(Backups.snapshot(Backups.beforeSync), throwsException);
      expect([
        for (final e in tmp.listSync())
          if (e.uri.pathSegments.last.startsWith('library-backup-')) e.path,
      ], isEmpty);
    },
  );

  test('one daily snapshot a day; neither kind pushes out the other', () async {
    await DailySnapshot.runIfDue();
    expect(await Backups.snapshots(), isEmpty, reason: 'no scores yet');
    await fill(1);
    await DailySnapshot.runIfDue();
    await DailySnapshot.runIfDue();
    expect(await Backups.snapshots(), hasLength(1));
    await DailySnapshot.runIfDue(
      now: DateTime.now().add(const Duration(days: 1)),
    );
    expect(await Backups.snapshots(), hasLength(2));
    for (var i = 0; i < Backups.keepSnapshots + 1; i++) {
      await Backups.snapshot(Backups.beforeSync);
    }
    final kept = await Backups.snapshots();
    expect(kept.where((s) => s.reason == Backups.daily), hasLength(2));
    expect(
      kept.where((s) => s.reason == Backups.beforeSync),
      hasLength(Backups.keepSnapshots),
    );
  });

  test('snapshots from while the clock was ahead hold up no new one, nor '
      'push it out', () async {
    await fill(1);
    final ahead = DateTime.now().add(const Duration(days: 40));
    for (final reason in [Backups.daily, Backups.beforeRestore]) {
      for (var i = 0; i < Backups.keepSnapshots; i++) {
        final at = ahead.add(Duration(days: i)).millisecondsSinceEpoch;
        File('${tmp.path}/snapshots/${at}_1_$reason.zip')
          ..createSync(recursive: true)
          ..writeAsStringSync('x');
      }
    }
    await DailySnapshot.runIfDue();
    await Backups.snapshot(Backups.beforeRestore);
    final all = await Backups.snapshots();
    List<Snapshot> of(String reason) => [
      for (final s in all)
        if (s.reason == reason) s,
    ];
    for (final (reason, keep) in [
      (Backups.daily, Backups.keepDaily),
      (Backups.beforeRestore, Backups.keepSnapshots),
    ]) {
      expect(of(reason), hasLength(keep));
      expect(of(reason).last.taken.isBefore(ahead), isTrue);
    }
  });

  test('a library that won’t open comes back from the backup on this '
      'device, with its PDFs', () async {
    await fill(2);
    PlaceDrives.debugDeviceFolder = Directory('${tmp.path}/backups');
    LibraryRecovery.backups = recoveryCopies;
    addTearDown(() {
      PlaceDrives.debugDeviceFolder = null;
      LibraryRecovery.backups = null;
      BackupPlaces.shared = BackupPlaces();
    });
    expect(await BackupPlaces.shared.save('device'), isTrue);
    AppStorage.file('scores/1.pdf').deleteSync();
    await quit();
    wreck();
    expect(await LibraryRecovery.open(dir: tmp), isNotNull);
    final copy = (await LibraryRecovery.copies()).single;
    expect((copy.kind, copy.scores), (RecoveryKind.automatic, 2));
    final done = await LibraryRecovery.restore(
      await copy.open(),
      nameFor: _name,
    );
    expect(done, (scores: 2, fromPdfs: 0));
    expect(AppStorage.file('scores/1.pdf').readAsStringSync(), 'pdf 1');
  });

  test('the backup from before a recovery outlives the backups after '
      'it', () async {
    PlaceDrives.debugDeviceFolder = Directory('${tmp.path}/backups');
    addTearDown(() {
      PlaceDrives.debugDeviceFolder = null;
      BackupPlaces.shared = BackupPlaces();
    });
    await fill(2);
    AppStorage.write('marks/1', {'key': 'kept'});
    expect(await BackupPlaces.shared.save('device'), isTrue);
    await quit();
    wreck();
    expect(await LibraryRecovery.open(dir: tmp), isNotNull);
    await LibraryRecovery.rebuildFromPdfs(nameFor: _name);
    // The app goes on from there.
    BackupPlaces.shared = BackupPlaces()..load();
    expect(BackupPlaces.shared.byId('device')!.changed, isTrue);
    for (var i = 0; i < 3; i++) {
      await fill(1);
      expect(await BackupPlaces.shared.save('device'), isTrue);
    }
    final folder = await BackupPlaces.shared.openFolder(
      BackupPlaces.shared.byId('device')!.where,
    );
    expect([for (final c in await folder.list()) c.scores], [5, 2]);
  });

  test('another device’s backups come after this one’s, and say so', () async {
    PlaceDrives.debugDeviceFolder = Directory('${tmp.path}/backups');
    addTearDown(() {
      PlaceDrives.debugDeviceFolder = null;
      BackupPlaces.shared = BackupPlaces();
      LibraryRecovery.backups = null;
      DeviceId.forget();
    });
    LibraryRecovery.backups = recoveryCopies;
    // Another device saves to the same folder, later.
    for (final (device, more) in [('mine', 2), ('other', 1)]) {
      AppStorage.write('device', {'id': device});
      DeviceId.forget();
      await fill(more);
      expect(await BackupPlaces.shared.save('device'), isTrue);
    }
    AppStorage.write('device', {'id': 'mine'});
    DeviceId.forget();
    expect(
      [for (final c in await LibraryRecovery.copies()) (c.scores, c.device)],
      [(2, null), (3, DeviceName.current)],
    );
  });

  test('a library or a copy from a newer version is refused, not changed '
      'nor called damaged', () async {
    await fill(1);
    Future<void> version(File f, int v) async => sqlite3.open(f.path)
      ..execute('PRAGMA user_version = $v')
      ..close();
    int versionOf(File f) {
      final d = sqlite3.open(f.path);
      final v = d.userVersion;
      d.close();
      return v;
    }

    const newer = LibraryDb.version + 1;
    final copy = File('${tmp.path}/copy.db');
    await Library.copySavedTo(copy);
    await version(copy, newer);
    final zip = File('${tmp.path}/copy.zip');
    await Backups.pack(
      zip,
      {LibraryDb.fileName: copy.path},
      settings: false,
      bindings: false,
    );
    await quit();
    await expectLater(
      LibraryRecovery.restore(zip, nameFor: _name),
      throwsA(isA<BackupTooNew>()),
    );

    await version(db, newer);
    final failure = await LibraryRecovery.open(dir: tmp);
    expect(failure?.trouble, LibraryTrouble.unreachable);
    expect(failure?.error, isA<BackupTooNew>());
    expect(versionOf(db), newer);
    // Also on the way in without that look first (a score window).
    await expectLater(Library.load(), throwsA(anything));
    await Library.close();
    expect(versionOf(db), newer);

    await version(db, LibraryDb.version);
    expect(await LibraryRecovery.open(dir: tmp), isNull);
    expect(Library.shared.scores, hasLength(1));
  });
}
