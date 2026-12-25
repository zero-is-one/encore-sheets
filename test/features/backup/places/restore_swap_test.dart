import 'dart:convert';
import 'dart:io';

import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/models/score.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/core/storage/backup.dart';
import 'package:encore_sheets/core/storage/library_recovery.dart';
import 'package:encore_sheets/core/storage/pending_files.dart';
import 'package:encore_sheets/core/storage/secret_store.dart';
import 'package:encore_sheets/features/backup/places/backup_folder.dart';
import 'package:encore_sheets/features/backup/places/backup_places.dart';
import 'package:encore_sheets/features/backup/places/library_restore.dart';
import 'package:encore_sheets/features/backup/places/restore_swap.dart';
import 'package:encore_sheets/features/import/cloud/cloud_accounts.dart';
import 'package:encore_sheets/features/import/cloud/cloud_service.dart';
import 'package:flutter_test/flutter_test.dart';

import 'memory_drive.dart';

/// A restore the app is closed in the middle of, or that finds a PDF of the
/// replaced library open.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tmp;
  late BackupWhere cloud;
  late CloudAccount account;
  late BackupPlaces backup;
  late LibraryRestore restore;
  late BackupCopy copy;
  late MemoryDrive drive;

  File pdf(String path) => AppStorage.file(path);
  File list() => File('${tmp.path}/backup-restore.json');

  Future<void> put(String path, String text) async {
    await pdf(path).parent.create(recursive: true);
    await pdf(path).writeAsString(text);
  }

  /// Scores 1 and 2, backed up; then 1's PDF is another, and there's a 9.
  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('encore_restore_swap');
    SecretStore.fake = {};
    await AppStorage.init(dir: tmp);
    await Library.load();
    await Library.replaceWith(Library.fromJson({'scores': <Object?>[]}));
    for (final (id, music) in [(1, 'one'), (2, 'two')]) {
      Library.shared.add(
        Score(id: id, title: music, composer: '', file: 'scores/$id.pdf'),
      );
      await put('scores/$id.pdf', music);
    }
    account = await CloudAccounts.shared.add(
      service: CloudService.webDav,
      name: 'me',
    );
    cloud = (kind: PlaceKind.cloud, ref: account.id);
    drive = MemoryDrive();
    backup = BackupPlaces(
      open: (w) async => w.kind == PlaceKind.device ? MemoryDrive() : drive,
      metered: () async => false,
    );
    final id = backup.add(cloud).id;
    backup.stop();
    expect(await backup.save(id), isTrue);
    copy = (await (await backup.openFolder(cloud)).list()).first;
    Library.shared.add(
      const Score(id: 9, title: 'new', composer: '', file: 'scores/9.pdf'),
    );
    await put('scores/1.pdf', 'other music');
    await put('scores/9.pdf', 'not in the backup');
    restore = LibraryRestore(places: backup);
  });

  tearDown(() async {
    RestoreSwap.resetDelete();
    backup.stop();
    await backup.settled();
    restore.reset();
    await CloudAccounts.shared.remove(account);
    await Library.close();
    AppStorage.reset();
    SecretStore.fake = null;
    await tmp.delete(recursive: true);
  });

  Future<void> done(LibraryRestore r) async {
    for (var i = 0; i < 300 && (r.active || r.downloading); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    expect(r.active, isFalse);
  }

  /// The app is closed and opened again.
  Future<LibraryRestore> again() async {
    restore.reset();
    await AppStorage.flush();
    await Library.close();
    AppStorage.reset();
    await AppStorage.init(dir: tmp);
    await Library.load();
    return restore = LibraryRestore(places: backup)..load();
  }

  String musicOf(int id) =>
      File(Library.pathOf(Library.shared.byId(id))!).readAsStringSync();

  test('recovering another library ends a restore still downloading; the '
      'same one goes on', () async {
    await Library.replaceWith(
      Library.fromJson({
        'scores': [const Score(id: 1, title: 'mine', composer: '').toJson()],
      }),
    );
    for (final same in [false, true]) {
      await Backups.snapshot(Backups.beforeRestore);
      await put('scores/1.pdf', 'other music');
      // Closed with both PDFs still to come.
      drive.hold = true;
      await restore.start(cloud, copy);
      restore.reset();
      drive.release();
      if (same) await Backups.snapshot(Backups.beforeSync);
      await AppStorage.flush();
      expect(list().existsSync(), isTrue);
      final zip = (await Backups.snapshots())
          .firstWhere(
            (s) =>
                s.reason == (same ? Backups.beforeSync : Backups.beforeRestore),
          )
          .file;
      await LibraryRecovery.restore(zip, nameFor: (id) => 'Recovered $id');
      expect(list().existsSync(), same);
      final r = restore = LibraryRestore(places: backup)..load();
      expect(r.active, same);
      if (same) {
        await r.resume();
        await done(r);
        expect(musicOf(1), 'one');
        expect(musicOf(2), 'two');
      }
    }
  });

  test('a recovery keeps only what a restore still has to do for the scores '
      'that are the same, and their shared audio', () async {
    void audio(List<String> ids) => AppStorage.write('audio/library', {
      'items': [
        for (final id in ids)
          {
            'id': id,
            'file': 'audio/library/$id.m4a',
            'scores': [1],
          },
      ],
    });
    audio(['shared']);
    await Backups.snapshot(Backups.beforeSync);
    // As left by a restore that found PDFs open. The snapshot's score 9 isn't
    // the one that waits for a file of that number.
    List<Map<String, Object?>> files(List<String> paths) => [
      for (final p in paths) {'p': p, 'h': 'h', 's': 1, 'm': 1},
    ];
    audio(['shared', 'since']);
    final library = Library.shared;
    final added = {for (final s in library.scores) s.id: s};
    await Library.replaceWith(
      Library.fromJson({
        'scores': [
          added[1]!.toJson(),
          added[2]!.copyWith(file: 'scores/2-x.pdf').toJson(),
          const Score(
            id: 12,
            uid: 'other',
            title: 'other',
            composer: '',
            file: 'scores/9-x.pdf',
          ).toJson(),
        ],
      }),
    );
    list().writeAsStringSync(
      jsonEncode({
        'from': whereToJson(cloud),
        'files': 9,
        'bytes': 9,
        'left': files([
          'scores/1.pdf',
          'scores/2-x.pdf',
          'scores/9-x.pdf',
          'papers/a.pdf',
          'audio/1/a.m4a',
          'audio/12/a.m4a',
          'audio/library/shared.m4a',
          'audio/library/since.m4a',
        ]),
        'stale': files(['scores/2.pdf', 'scores/9.pdf', 'scores/7.pdf']),
        'renamed': {
          'scores/2.pdf': 'scores/2-x.pdf',
          'scores/9.pdf': 'scores/9-x.pdf',
        },
      }),
    );
    pdf('scores/1.pdf').deleteSync();
    await AppStorage.flush();
    final zip = (await Backups.snapshots())
        .firstWhere((s) => s.reason == Backups.beforeSync)
        .file;
    await LibraryRecovery.restore(zip, nameFor: (id) => 'Recovered $id');
    final j = jsonDecode(list().readAsStringSync()) as Map;
    Object paths(String key) => [
      for (final f in j[key] as List) (f as Map)['p'],
    ];
    expect(paths('left'), [
      'scores/1.pdf',
      'scores/2-x.pdf',
      'audio/1/a.m4a',
      'audio/library/shared.m4a',
    ]);
    expect(paths('stale'), ['scores/2.pdf']);
    expect(j['renamed'], {'scores/2.pdf': 'scores/2-x.pdf'});
  });

  for (final readable in [true, false]) {
    test('closed right after a restore swapped the library, then recovered: '
        'only its own music comes, the damaged one '
        '${readable ? 'readable' : 'not'}', () async {
      RestoreSwap.delete = (_) => throw StateError('closed');
      await expectLater(restore.start(cloud, copy), throwsStateError);
      RestoreSwap.resetDelete();
      restore.reset();
      await AppStorage.flush();
      await Backups.snapshot(Backups.beforeSync);
      final zip = (await Backups.snapshots()).first.file;
      if (!readable) {
        await Library.database!.customStatement(
          'PRAGMA wal_checkpoint(TRUNCATE)',
        );
        await Library.close();
        AppStorage.closeDatabase();
        pdf('library.db').writeAsStringSync('no database' * 500);
      }
      await LibraryRecovery.restore(zip, nameFor: (id) => 'Recovered $id');
      expect(pdf(RestoreSwap.marker).existsSync(), isFalse);
      final r = restore = LibraryRestore(places: backup)..load();
      await r.resume();
      await done(r);
      expect(musicOf(1), 'one');
      expect(musicOf(2), 'two');
      // Not deleted: it's a score of the recovered library now.
      expect(musicOf(9), 'not in the backup');
    });
  }

  test('PDFs open in the reader: the restore goes through, no score shows '
      'the wrong music, and they go once closed', () async {
    final open = {'1.pdf', '9.pdf'};
    RestoreSwap.delete = (f) {
      if (open.contains(f.uri.pathSegments.last)) {
        throw FileSystemException('open', f.path);
      }
      f.deleteSync();
    };
    await restore.start(cloud, copy);
    expect(Library.shared.scores, hasLength(2));
    expect(Library.shared.byId(1).file, isNot('scores/1.pdf'));
    await done(restore);
    expect(musicOf(1), 'one');
    expect(musicOf(2), 'two');
    expect(pdf('scores/1.pdf').readAsStringSync(), 'other music');

    // Restarted with one closed, and the other name in use again.
    open.remove('1.pdf');
    await put('scores/9.pdf', 'imported since');
    final r = await again();
    expect(pdf('scores/1.pdf').existsSync(), isFalse);
    expect(pdf('scores/9.pdf').readAsStringSync(), 'imported since');
    expect(musicOf(1), 'one');
    expect(r.active, isFalse);
    expect(list().existsSync(), isFalse);
  });

  test('closed right after the library was swapped: the next launch '
      'finishes', () async {
    RestoreSwap.delete = (_) => throw StateError('closed');
    await expectLater(restore.start(cloud, copy), throwsStateError);
    // Nothing is backed up in between.
    expect(PendingFiles.shared.isNotEmpty, isTrue);
    RestoreSwap.resetDelete();
    final r = await again();
    expect(Library.shared.scores, hasLength(2));
    expect(pdf('scores/1.pdf').existsSync(), isFalse);
    expect(pdf('scores/9.pdf').existsSync(), isFalse);
    expect(musicOf(2), 'two');
    expect(r.active, isTrue);
    expect(pdf(RestoreSwap.marker).existsSync(), isFalse);
    await r.resume();
    await done(r);
    expect(musicOf(1), 'one');
    expect(list().existsSync(), isFalse);
  });

  Future<void> imported({required bool updated}) async {
    RestoreSwap.delete = (_) => throw StateError('closed');
    await expectLater(restore.start(cloud, copy), throwsStateError);
    RestoreSwap.resetDelete();
    if (updated) {
      final j = jsonDecode(list().readAsStringSync()) as Map;
      list().writeAsStringSync(jsonEncode(j..remove('going')));
    }
    // The second takes the name of one of the replaced library's.
    for (final id in [3, 9]) {
      await put('scores/$id.pdf', 'imported as $id');
      Library.shared.add(
        Score(id: id, title: '$id', composer: '', file: 'scores/$id.pdf'),
      );
    }
    final r = await again();
    expect(musicOf(3), 'imported as 3');
    expect(musicOf(9), 'imported as 9');
    expect(pdf('scores/1.pdf').existsSync(), isFalse);
    await r.resume();
    await done(r);
    expect(musicOf(1), 'one');
    expect(musicOf(2), 'two');
  }

  test(
    'finished only at the next launch, PDFs imported since stay',
    () => imported(updated: false),
  );

  test(
    'so they do when an older version of the app began it',
    () => imported(updated: true),
  );

  group('a PDF the backup couldn’t read', () {
    late BackupCopy lacking;

    setUp(() {
      lacking = BackupCopy(
        deviceId: copy.deviceId,
        deviceName: copy.deviceName,
        made: copy.made,
        scores: copy.scores,
        setlists: copy.setlists,
        schema: copy.schema,
        files: [
          for (final f in copy.files)
            if (f.path != 'scores/2.pdf') f,
        ],
      );
    });

    test('stays here, with the same score', () async {
      await restore.start(cloud, lacking);
      await done(restore);
      expect(restore.spared, 1);
      expect((musicOf(1), musicOf(2)), ('one', 'two'));
      expect(pdf('scores/9.pdf').existsSync(), isFalse);
    });

    test('stays when a sync gave the score another uid since', () async {
      final s = Library.shared.byId(2);
      final at = DateTime(2026, 5, 4, 3, 2, 1, 7);
      await Library.replaceWith(
        Library.fromJson({
          'scores': [s.copyWith(addedAt: at).toJson()],
        }),
      );
      await AppStorage.flush();
      final id = backup.places.first.id;
      expect(await backup.save(id), isTrue);
      final made = (await (await backup.openFolder(cloud)).list()).first;
      lacking = BackupCopy(
        deviceId: made.deviceId,
        deviceName: made.deviceName,
        made: made.made,
        scores: made.scores,
        setlists: made.setlists,
        schema: made.schema,
        files: [
          for (final f in made.files)
            if (f.path != 'scores/2.pdf') f,
        ],
      );
      Library.shared.renameScoreUid(
        Library.shared.byId(2).uid,
        'from-the-folder',
      );
      await AppStorage.flush();
      expect(Library.shared.byId(2).uid, 'from-the-folder');
      await restore.start(cloud, lacking);
      await done(restore);
      expect(Library.shared.byId(2).uid, isNot('from-the-folder'));
      expect(restore.spared, 1);
      expect(musicOf(2), 'two');
    });

    test('goes when it’s another score’s by now', () async {
      Library.shared
        ..trashScores([2])
        ..eraseFromTrash(2)
        ..add(
          const Score(
            id: 2,
            uid: 'another',
            title: 'another',
            composer: '',
            file: 'scores/2.pdf',
          ),
        );
      await put('scores/2.pdf', 'another’s music');
      await restore.start(cloud, lacking);
      await done(restore);
      expect(restore.spared, 0);
      expect(pdf('scores/2.pdf').existsSync(), isFalse);
    });
  });

  Map<String, Object?> swapping(String token) => {
    'from': whereToJson(cloud),
    'files': 2,
    'bytes': 6,
    'left': [
      for (final f in copy.files)
        if (f.path == 'scores/1.pdf') {'p': f.path, 'h': f.hash, 's': f.size},
    ],
    'swapping': token,
    'keep': ['scores/2.pdf'],
  };

  test('closed before the swap: the library here is untouched, with the '
      'files it still had to get', () async {
    list().writeAsStringSync(
      jsonEncode({
        ...swapping('t1'),
        'was': {
          'from': whereToJson(cloud),
          'files': 5,
          'bytes': 9,
          'left': [
            {'p': 'scores/7.pdf', 'h': 'x', 's': 3},
          ],
        },
      }),
    );
    final r = await again();
    expect(Library.shared.scores, hasLength(3));
    expect(musicOf(1), 'other music');
    expect(musicOf(9), 'not in the backup');
    expect(r.totalFiles, 5);
    expect(PendingFiles.shared.contains('scores/7.pdf'), isTrue);
    expect(PendingFiles.shared.contains('scores/1.pdf'), isFalse);
  });

  test('closed with only the database moved in: the rest follows', () async {
    list().writeAsStringSync(jsonEncode(swapping('t2')));
    final staging = Directory('${AppStorage.root!.path}.restoring')
      ..createSync();
    File('${staging.path}/${RestoreSwap.marker}').writeAsStringSync('t2');
    File('${staging.path}/stamps.json').writeAsStringSync('{}');
    final r = await again();
    expect(staging.existsSync(), isFalse);
    expect(pdf('stamps.json').existsSync(), isTrue);
    expect(pdf('scores/1.pdf').existsSync(), isFalse);
    expect(pdf('scores/2.pdf').existsSync(), isTrue);
    expect(r.active, isTrue);
  });

  test('the database not moved in yet: not swapped', () async {
    final staging = Directory('${AppStorage.root!.path}.restoring')
      ..createSync();
    File('${staging.path}/${RestoreSwap.marker}').writeAsStringSync('t3');
    File('${staging.path}/library.db').writeAsStringSync('x');
    expect(RestoreSwap.done('t3'), isFalse);
  });
}
