import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/core/storage/backup.dart';
import 'package:encore_sheets/features/sync/backup/backup_peer.dart';
import 'package:encore_sheets/features/sync/model/sync_options.dart';
import 'package:encore_sheets/features/sync/run/sync_session.dart';
import 'package:encore_sheets/features/sync/ui/sync_prefs.dart';
import 'package:flutter_test/flutter_test.dart';

import 'devices.dart';
import 'sync_session_test.dart' show Prompter;

/// Merging a backup into the library it's from.
void main() {
  late Devices d;
  setUp(() => d = Devices());
  tearDown(() => d.close());

  Map<String, Object?> ink(int page) => {
    '$page': [
      {
        'k': 'pen',
        'l': 0,
        'c': 4278190080,
        'w': 2.0,
        'p': [0.1, 0.1, 0.2, 0.2],
      },
    ],
  };

  /// The page the bookmark of score [id] is on.
  Object? codaOf(int id) =>
      ((AppStorage.read('marks/$id')!['bookmarks']! as List).single
          as Map)['start'];
  Map<String, Object?> marks(int page) => {
    'bookmarks': [
      {'title': 'Coda', 'start': page},
    ],
  };

  test('with the options never changed, a merge undoes nothing', () async {
    await d.on('a');
    final s = await d.import();
    AppStorage.write('marks/${s.id}', marks(0));
    await d.sync();
    await d.on('b');
    await d.sync();
    await d.import(200);
    final before = File('${d.tmp.path}/backup.zip');
    await Backups.writeFull(before);

    await d.on('a');
    AppStorage.write('marks/${s.id}', marks(2));
    d.lib.update(d.lib.byId(s.id).copyWith(title: 'Renamed'));
    await d.import(100);
    final options = SyncRules.effective(
      SyncPrefs.load().options(SyncMode.backup),
      SyncMode.backup,
    );
    await d.merge(before, options: options);

    expect(
      {for (final s in d.lib.scores) s.title},
      {'Renamed', 'Piece 100', 'Piece 200'},
    );
    expect(codaOf(s.id), 2);
  });

  test('the oldest snapshot can be merged when there are as many as are '
      'kept, and stays', () async {
    await d.on('a');
    final s = await d.import();
    final oldest = await d.snapshot();
    // It holds the PDF this device lacks by then, so it's read as it runs.
    final withPdf = File('${d.tmp.path}/backup.zip');
    await Backups.writeFull(withPdf);
    withPdf.copySync(oldest.path);
    for (var i = 1; i < Backups.keepSnapshots; i++) {
      await d.snapshot();
    }
    final all = [for (final s in await Backups.snapshots()) s.file.path];
    expect(all, hasLength(Backups.keepSnapshots));
    await d.repage(s, Devices.music(200));

    await d.merge(oldest);
    expect(d.pdfOf(d.score).readAsBytesSync(), Devices.music(251));
    expect(oldest.existsSync(), isTrue);
    final now = [for (final s in await Backups.snapshots()) s.file.path];
    expect(now, containsAll(all));
    expect(now, hasLength(Backups.keepSnapshots + 1));

    // It takes its turn once it isn't used.
    await d.snapshot();
    expect(oldest.existsSync(), isFalse);
    expect(await Backups.snapshots(), hasLength(Backups.keepSnapshots));
  });

  test('a snapshot that can’t be deleted holds up no new one', () async {
    await d.on('a');
    await d.import();
    final oldest = await d.snapshot();
    for (var i = 1; i < Backups.keepSnapshots; i++) {
      await d.snapshot();
    }
    final open = oldest.openSync();
    try {
      await d.snapshot();
    } finally {
      open.closeSync();
    }
    await d.snapshot();
    expect(await Backups.snapshots(), hasLength(Backups.keepSnapshots));
  });

  test('a backup damaged since it was made is not merged', () async {
    await d.on('a');
    final s = await d.import();
    // A document kept in a file of its own.
    AppStorage.write('stamps', {
      'custom': [
        {'id': 1, 'name': 'Star'},
      ],
    });
    final file = File('${d.tmp.path}/backup.zip');
    await Backups.writeFull(file);
    final good = file.readAsBytesSync();
    for (final name in [s.file!, 'stamps.json']) {
      // One bit of its content changes, after its name and extra field.
      final at = latin1.decode(good).indexOf(name);
      expect(at, isNot(-1), reason: name);
      final extra = good[at - 2] + good[at - 1] * 256;
      final bytes = Uint8List.fromList(good);
      bytes[at + name.length + extra + 9] ^= 1;
      file.writeAsBytesSync(bytes);

      final merge = SyncSession(
        BackupPeer(file, label: 'Backup'),
        Devices.asBackup,
      );
      addTearDown(merge.dispose);
      await merge.prepare();
      await merge.run(Prompter());
      expect(
        merge.failure,
        isA<BackupError>().having(
          (e) => e.problem,
          'problem',
          BackupProblem.damaged,
        ),
        reason: name,
      );
      expect(d.pdfOf(d.score).readAsBytesSync(), Devices.music(251));
    }
  });

  test('a snapshot from before pages were moved, which has no PDFs, leaves '
      'the marks and pieces on the pages they are on', () async {
    await d.on('a');
    final s = await d.import();
    final piece = d.lib.addItem(s, title: 'Piece', from: 0, to: 0);
    AppStorage.write('marks/${s.id}', marks(0));
    AppStorage.write('ink/${s.id}', ink(0));
    AppStorage.write('ink/${piece.id}', ink(0));
    d.lib.update(d.lib.byId(s.id).copyWith(composer: 'Bach'));
    final before = await d.snapshot();

    // As many pages, in another order.
    await d.repage(d.lib.byId(s.id), Devices.music(200));
    AppStorage.write('marks/${s.id}', marks(2));
    AppStorage.write('ink/${s.id}', ink(2));
    AppStorage.write('ink/${piece.id}', {...ink(0), ...ink(1)});
    d.lib.updateAll([
      d.lib.byId(s.id).copyWith(composer: 'Handel'),
      d.lib.byId(piece.id).copyWith(from: 1, to: 2, pages: 2),
    ]);
    await d.merge(before);

    expect(d.pdfOf(d.lib.byId(s.id)).readAsBytesSync(), Devices.music(200));
    expect(codaOf(s.id), 2);
    expect(AppStorage.read('ink/${s.id}')!.keys, ['2']);
    expect(AppStorage.read('ink/${piece.id}')!.keys, ['0', '1']);
    expect(d.lib.byId(piece.id).from, 1);
    expect(d.lib.byId(s.id).composer, 'Bach');
  });

  test('a backup from before the pages were moved brings them back, also when '
      'the PDF is as large', () async {
    await d.on('a');
    final s = await d.import();
    AppStorage.write('marks/${s.id}', marks(0));
    AppStorage.write('ink/${s.id}', ink(0));
    // Its files are known by a sync.
    await d.sync();
    final before = File('${d.tmp.path}/backup.zip');
    await Backups.writeFull(before);

    await d.repage(d.lib.byId(s.id), Devices.music(200));
    AppStorage.write('marks/${s.id}', marks(2));
    AppStorage.write('ink/${s.id}', ink(2));
    await d.sync();
    await d.merge(before);

    expect(d.pdfOf(d.lib.byId(s.id)).readAsBytesSync(), Devices.music(251));
    expect(codaOf(s.id), 0);
    expect(AppStorage.read('ink/${s.id}')!.keys, ['0']);
  });

  test('a piece whose book can not come back does not either', () async {
    await d.on('a');
    final s = await d.import();
    // Before its book by title.
    d.lib.addItem(s, title: 'A piece', from: 0, to: 0);
    final before = await d.snapshot();
    d.lib
      ..trashScores([s.id])
      ..emptyTrash();
    await d.merge(before);
    expect(d.lib.scores, isEmpty);
  });

  test('a snapshot from after they were moved is merged whole', () async {
    await d.on('a');
    final s = await d.import();
    await d.repage(d.lib.byId(s.id), Devices.music(200));
    AppStorage.write('marks/${s.id}', marks(2));
    AppStorage.write('ink/${s.id}', ink(2));
    final before = await d.snapshot();
    AppStorage.write('marks/${s.id}', marks(1));
    AppStorage.write('ink/${s.id}', ink(1));
    await d.merge(before);
    expect(codaOf(s.id), 2);
    expect(AppStorage.read('ink/${s.id}')!.keys, ['2']);
  });

  test('a piece erased since does not come back on the pages its book has '
      'now', () async {
    await d.on('a');
    final s = await d.import();
    final piece = d.lib.addItem(s, title: 'Aria', from: 2, to: 2);
    final before = await d.snapshot();
    d.lib
      ..trashScores([piece.id])
      ..eraseFromTrash(piece.id);
    await d.repage(d.lib.byId(s.id), Devices.music(200), order: [null]);
    d.lib.trashScores([s.id]);
    await d.merge(before);
    expect(d.score.uid, s.uid);
    expect(d.score.pages, 1);
  });
}
