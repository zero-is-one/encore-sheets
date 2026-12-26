import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/models/score.dart';
import 'package:encore_sheets/core/models/score_section.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/features/sync/cloud/cloud_folder.dart';
import 'package:encore_sheets/features/sync/cloud/cloud_peer.dart';
import 'package:encore_sheets/features/sync/cloud/sync_drive.dart';
import 'package:encore_sheets/features/sync/local/fingerprints.dart';
import 'package:encore_sheets/features/sync/model/snapshot.dart';
import 'package:encore_sheets/features/sync/model/sync_event.dart';
import 'package:encore_sheets/features/sync/model/sync_options.dart';
import 'package:encore_sheets/features/sync/model/sync_plan.dart';
import 'package:encore_sheets/features/sync/run/sync_peer.dart';
import 'package:flutter_test/flutter_test.dart';

/// What a drive says of its files' revs.
enum Revs {
  /// A new one with each write.
  kept,

  /// A new one when a file moves, too.
  moved,

  /// Files other than the library have none.
  none,
}

/// A folder in memory; revs count up with each write.
class FakeDrive extends SyncDrive {
  FakeDrive({this.ignoresCase = false, this.revs = Revs.kept});

  @override
  final bool ignoresCase;

  final Revs revs;

  final files = <String, ({Uint8List bytes, String rev})>{};
  int _rev = 0;

  /// Happens once a file is on its way, before it's read.
  Future<void> Function()? uploading;

  /// Writes and moves that still work; then the connection is gone.
  int? left;

  /// Happens before the drive is asked something the [meanwhileAt]th time.
  Future<void> Function()? meanwhile;
  int meanwhileAt = 0;

  Future<void> _asked() async {
    if (meanwhile case final f? when meanwhileAt-- == 0) {
      meanwhile = null;
      await f();
    }
  }

  void _use() {
    if (left case final n?) {
      if (n == 0) throw const DriveError(DriveProblem.unreachable);
      left = n - 1;
    }
  }

  @override
  Future<bool> prepare() async => false;

  @override
  Future<List<DriveItem>> listAll() async => [
    for (final e in files.entries)
      DriveItem(path: e.key, size: e.value.bytes.length, rev: e.value.rev),
  ];

  @override
  Future<DriveItem?> stat(String path) async {
    await _asked();
    return files[path] == null
        ? null
        : DriveItem(
            path: path,
            size: files[path]!.bytes.length,
            rev: revs == Revs.none && path != CloudFolder.library
                ? ''
                : files[path]!.rev,
          );
  }

  @override
  Future<({Uint8List bytes, String rev})?> read(String path) async {
    await _asked();
    return files[path];
  }

  @override
  Future<void> download(String path, File dest) =>
      dest.writeAsBytes(files[path]!.bytes);

  @override
  Future<String> write(String path, Uint8List bytes, {String? ifRev}) async {
    _use();
    final now = files[path];
    if (ifRev != null && (now?.rev ?? '') != ifRev) throw DriveConflict(path);
    final rev = 'r${++_rev}';
    files[path] = (bytes: bytes, rev: rev);
    return rev;
  }

  @override
  Future<String> upload(String path, File source) async {
    if (uploading case final f?) {
      uploading = null;
      await f();
    }
    final rev = await write(path, await source.readAsBytes());
    return revs == Revs.none ? '' : rev;
  }

  @override
  Future<void> delete(String path) async {
    _use();
    files.remove(path);
  }

  @override
  Future<void> move(String from, String to) async {
    _use();
    final file = files.remove(from);
    if (file == null) throw const DriveError(DriveProblem.status, status: 404);
    files[to] = revs == Revs.moved
        ? (bytes: file.bytes, rev: 'r${++_rev}')
        : file;
  }
}

/// How many files in [d] haven't got their name yet.
int pdfsWaiting(FakeDrive d) => d.files.keys.where(CloudFolder.isBeside).length;

void main() {
  late Directory tmp;
  late File pdfFile;
  late String hash;

  setUp(() async {
    tmp = Directory.systemTemp.createTempSync('encore-cloud-');
    pdfFile = File('${tmp.path}/a.pdf')..writeAsBytesSync([1, 2, 3, 4, 5]);
    hash = await hashFile(pdfFile);
    await Library.load();
  });

  tearDown(() => tmp.deleteSync(recursive: true));

  SidePlan addPlan([String? pdf, String title = 'Clair de Lune']) =>
      SidePlan()
        ..ops.add(
          PutScore(
            SideScore(
              uid: '3f2a91c0-aaaa-bbbb-cccc-000000000000',
              title: title,
              sections: {
                ScoreSection.document: SectionValue(
                  at: DateTime.utc(2026),
                  data: {
                    'pages': 1,
                    'pdf': FileRef(hash: pdf ?? hash, size: 5).toJson(),
                  },
                ),
              },
            ),
            isNew: true,
          ),
        );

  void noLog(SyncEvent _) {}

  test('a new folder gets the library and the named files', () async {
    final drive = FakeDrive();
    final peer = CloudPeer(drive, id: 'f', name: 'Folder');
    final snap = await peer.snapshot(noLog, (_, _) {});
    expect(snap.isEmpty, isTrue);
    expect(peer.isNew, isTrue);
    await peer.apply(
      addPlan(),
      (h) => h == hash ? pdfFile : null,
      noLog,
      (_, _) {},
    );
    expect(drive.files.keys, contains('scores/Clair de Lune (3f2a91c0).pdf'));
    expect(drive.files.keys, contains(CloudFolder.library));

    // Another device reads it back and can fetch the file.
    final other = CloudPeer(drive, id: 'f', name: 'Folder');
    final back = await other.snapshot(noLog, (_, _) {});
    expect(back.scores.values.single.title, 'Clair de Lune');
    final dest = File('${tmp.path}/got.pdf');
    await other.fetch(FileRef(hash: hash, size: 5), dest);
    expect(dest.readAsBytesSync(), [1, 2, 3, 4, 5]);
  });

  test('a folder another device wrote meanwhile is a conflict', () async {
    final drive = FakeDrive();
    final a = CloudPeer(drive, id: 'f', name: 'Folder');
    await a.snapshot(noLog, (_, _) {});
    final b = CloudPeer(drive, id: 'f', name: 'Folder');
    await b.snapshot(noLog, (_, _) {});
    await b.apply(SidePlan(), (_) => null, noLog, (_, _) {});
    expect(
      a.apply(addPlan(), (h) => pdfFile, noLog, (_, _) {}),
      throwsA(isA<SyncConflict>()),
    );
  });

  test('a folder with other files is refused', () async {
    final drive = FakeDrive()
      ..files['holiday.jpg'] = (bytes: Uint8List(3), rev: 'x');
    expect(
      CloudPeer(drive, id: 'f', name: 'F').snapshot(noLog, (_, _) {}),
      throwsA(isA<FolderError>()),
    );
  });

  test('a first sync that stopped halfway can be tried again', () async {
    for (var steps = 0; steps < 6; steps++) {
      final drive = FakeDrive();
      Future<void> sync() async {
        final peer = CloudPeer(drive, id: 'f', name: 'Folder');
        await peer.snapshot(noLog, (_, _) {});
        await peer.apply(addPlan(), (_) => pdfFile, noLog, (_, _) {});
      }

      drive.left = steps;
      try {
        await sync();
      } on DriveError {
        // Stopped there.
      }
      drive.left = null;
      await sync();
      expect(drive.files.keys.where((f) => f.endsWith('.pdf')), [
        'scores/Clair de Lune (3f2a91c0).pdf',
      ], reason: 'after $steps steps');
    }
  });

  test('names are cut to what a server takes, on a whole character', () {
    const uid = 'abcdef12-0000';
    for (final (title, kept) in [
      ('A' * 100, 'A' * 80),
      ('月' * 100, '月' * 75),
      ('🎵' * 100, '🎵' * 40),
      ('A${'🎵' * 100}', 'A${'🎵' * 39}'),
      ('ที่' * 100, 'ที่' * 25),
    ]) {
      final path = CloudFolder.pathFor('scores', title, uid, 'pdf');
      expect(path, 'scores/$kept (abcdef12).pdf');
      expect(CloudFolder.isNamed(path), isTrue);
      final waiting = CloudFolder.beside(path, hash);
      expect(CloudFolder.isBeside(waiting), isTrue);
      expect(
        utf8.encode(waiting.split('/').last).length,
        lessThanOrEqualTo(250),
      );
    }
  });

  test('a file under a longer name from before gets its new one', () async {
    final drive = FakeDrive();
    final long = 'scores/${'月' * 77} (3f2a91c0).pdf';
    final peer = CloudPeer(drive, id: 'f', name: 'Folder');
    await peer.snapshot(noLog, (_, _) {});
    await peer.apply(addPlan(null, '月' * 77), (_) => pdfFile, noLog, (_, _) {});
    final short = drive.files.keys.singleWhere((f) => f.endsWith('.pdf'));
    expect(short, isNot(long));
    // As an earlier version of the app left it.
    drive.files[long] = drive.files.remove(short)!;
    drive.files[CloudFolder.library] = (
      bytes: utf8.encode(
        utf8
            .decode(drive.files[CloudFolder.library]!.bytes)
            .replaceAll(short, long),
      ),
      rev: 'before',
    );

    final next = CloudPeer(drive, id: 'f', name: 'Folder');
    expect((await next.snapshot(noLog, (_, _) {})).scores, hasLength(1));
    await next.apply(SidePlan(), (_) => null, noLog, (_, _) {});
    expect(drive.files.keys.where((f) => f.endsWith('.pdf')), [short]);
  });

  test('names are safe and short', () {
    expect(
      CloudFolder.pathFor('scores', 'A/B: "C"?', 'abcdef12-0000', 'pdf'),
      'scores/A B C (abcdef12).pdf',
    );
  });

  test(
    'a blank paper keeps its PDF in the folder until it is removed',
    () async {
      const uid = '9c1d22e0-aaaa-bbbb-cccc-000000000000';
      final drive = FakeDrive();
      Future<CloudPeer> open() async {
        final peer = CloudPeer(drive, id: 'f', name: 'Folder');
        await peer.snapshot(noLog, (_, _) {});
        return peer;
      }

      Future<void> apply(SyncOp op) async => (await open()).apply(
        SidePlan()..ops.add(op),
        (h) => h == hash ? pdfFile : null,
        noLog,
        (_, _) {},
      );

      await apply(
        PutGroup(
          GroupKind.paper,
          SideGroup(
            uid: uid,
            name: 'Studio',
            at: DateTime.utc(2026),
            data: {
              'name': 'Studio',
              'pdf': FileRef(hash: hash, size: 5).toJson(),
            },
          ),
          isNew: true,
        ),
      );
      const path = 'papers/Studio (9c1d22e0).pdf';
      expect(drive.files.keys, contains(path));

      // Other changes leave it there.
      await (await open()).apply(
        addPlan()..ops.add(const ReUid(from: 'x', to: 'y')),
        (h) => h == hash ? pdfFile : null,
        noLog,
        (_, _) {},
      );
      final back = CloudPeer(drive, id: 'f', name: 'Folder');
      final snap = await back.snapshot(noLog, (_, _) {});
      expect(snap.papers[uid]!.pdf!.hash, hash);
      expect(snap.scores, hasLength(1));
      expect(drive.files.keys.where((f) => f.endsWith('.pdf')), hasLength(1));

      await apply(
        DeleteGroup(
          GroupKind.paper,
          uid: uid,
          name: 'Studio',
          at: DateTime.utc(2026, 2),
        ),
      );
      expect((await (await open()).snapshot(noLog, (_, _) {})).papers, isEmpty);
      // The score still uses the same file.
      expect(drive.files.keys.where((f) => f.endsWith('.pdf')), hasLength(1));
    },
  );

  test('a changed PDF is uploaded over the old one, and stays', () async {
    final drive = FakeDrive();
    Future<void> put(String hash, File file) async {
      final peer = CloudPeer(drive, id: 'f', name: 'Folder');
      await peer.snapshot(noLog, (_, _) {});
      await peer.apply(
        addPlan(hash),
        (h) => h == hash ? file : null,
        noLog,
        (_, _) {},
      );
    }

    await put(hash, pdfFile);
    final changed = File('${tmp.path}/b.pdf')
      ..writeAsBytesSync([9, 8, 7, 6, 5]);
    await put(await hashFile(changed), changed);
    const path = 'scores/Clair de Lune (3f2a91c0).pdf';
    expect(drive.files[path]?.bytes, [9, 8, 7, 6, 5]);
  });

  group('files and their library agree', () {
    const x = '11111111-aaaa-bbbb-cccc-000000000000';
    const y = '22222222-aaaa-bbbb-cccc-000000000000';
    late File edited;
    late String editedHash;
    late FakeDrive drive;

    setUp(() async {
      edited = File('${tmp.path}/b.pdf')..writeAsBytesSync([9, 8, 7]);
      editedHash = await hashFile(edited);
      drive = FakeDrive();
    });

    PutScore put(String uid, String title, String pdf, {bool isNew = false}) =>
        PutScore(
          SideScore(
            uid: uid,
            title: title,
            sections: {
              ScoreSection.document: SectionValue(
                at: DateTime.utc(2026),
                data: {
                  'pages': 1,
                  'pdf': FileRef(hash: pdf, size: pdf == hash ? 5 : 3).toJson(),
                },
              ),
            },
          ),
          isNew: isNew,
        );

    Future<void> sync(List<SyncOp> ops) async {
      final peer = CloudPeer(drive, id: 'f', name: 'Folder');
      await peer.snapshot(noLog, (_, _) {});
      await peer.apply(
        SidePlan()..ops.addAll(ops),
        (h) => h == hash
            ? pdfFile
            : h == editedHash
            ? edited
            : null,
        noLog,
        (_, _) {},
      );
    }

    /// What another device downloads for each score.
    Future<Map<String, List<int>>> seen({bool checkChanged = false}) async {
      final peer = CloudPeer(
        drive,
        id: 'f',
        name: 'Folder',
        options: () => SyncOptions(checkChanged: checkChanged),
      );
      final snap = await peer.snapshot(noLog, (_, _) {});
      final out = <String, List<int>>{};
      for (final s in snap.scores.values) {
        final dest = File('${tmp.path}/got-${s.uid}');
        await peer.fetch(s.pdf!, dest);
        out[s.title] = dest.readAsBytesSync();
      }
      return out;
    }

    Iterable<String> pdfs() =>
        drive.files.keys.where((f) => f.endsWith('.pdf'));

    test('editing one of two scores with the same PDF keeps both', () async {
      await sync([
        put(x, 'X', hash, isNew: true),
        put(y, 'Y', hash, isNew: true),
      ]);
      expect(pdfs(), hasLength(1));
      await sync([put(x, 'X', editedHash)]);
      expect(
        pdfs(),
        unorderedEquals(['scores/X (11111111).pdf', 'scores/Y (22222222).pdf']),
      );
      const right = {
        'X': [9, 8, 7],
        'Y': [1, 2, 3, 4, 5],
      };
      expect(await seen(), right);
      expect(await seen(checkChanged: true), right);
    });

    for (final ignores in [true, false]) {
      test('a title changed only in capitals moves its PDF once '
          '(ignoring case: $ignores)', () async {
        drive = FakeDrive(ignoresCase: ignores);
        await sync([put(x, 'solo', hash, isNew: true)]);
        await sync([put(x, 'Solo', hash)]);
        expect(pdfs(), ['scores/Solo (11111111).pdf']);
        expect(await seen(), {
          'Solo': [1, 2, 3, 4, 5],
        });
      });
    }

    test('a sync stopped anywhere leaves every score its PDF', () async {
      for (var steps = 0; steps < 8; steps++) {
        drive = FakeDrive();
        await sync([
          put(x, 'X', hash, isNew: true),
          put(y, 'Y', hash, isNew: true),
        ]);
        final ops = [put(x, 'New', editedHash)];
        drive.left = steps;
        try {
          await sync(ops);
        } on DriveError {
          // Stopped before the library was written.
        }
        drive.left = null;
        final after = await seen(checkChanged: true);
        expect(after['Y'], [1, 2, 3, 4, 5], reason: 'after $steps steps');
        expect(
          after['New'] ?? after['X'],
          after.containsKey('New') ? [9, 8, 7] : [1, 2, 3, 4, 5],
          reason: 'after $steps steps',
        );
        // The next sync finishes it.
        await sync(ops);
        expect(await seen(), {
          'New': [9, 8, 7],
          'Y': [1, 2, 3, 4, 5],
        });
        expect(pdfs(), hasLength(2), reason: 'after $steps steps');
      }
    });

    for (final revs in Revs.values) {
      test('a sync stopped after replacing a PDF, then one that sends '
          'something else (revs: ${revs.name})', () async {
        for (var steps = 0; steps < 8; steps++) {
          drive = FakeDrive(revs: revs);
          await sync([put(x, 'X', hash, isNew: true)]);
          drive.left = steps;
          try {
            await sync([put(x, 'X', editedHash)]);
          } on DriveError {
            // Stopped there.
          }
          drive.left = null;
          final before = (await seen())['X'];
          await sync([
            PutGroup(
              GroupKind.setlist,
              SideGroup(
                uid: y,
                name: 'Set',
                at: DateTime.utc(2026),
                data: const {'name': 'Set'},
              ),
              isNew: true,
            ),
          ]);
          expect(await seen(), {'X': before}, reason: 'after $steps steps');
        }
      });
    }

    for (final revs in Revs.values) {
      test('another device syncs while this one tidies (revs: '
          '${revs.name})', () async {
        for (var at = 0; at < 12; at++) {
          for (final title in ['X', 'New']) {
            drive = FakeDrive(revs: revs);
            await sync([put(x, 'X', hash, isNew: true)]);
            drive
              ..meanwhileAt = at
              ..meanwhile = () =>
                  sync([put(x, title, title == 'X' ? hash : editedHash)]);
            try {
              await sync([put(x, 'X', editedHash)]);
            } on SyncConflict {
              // It would read the folder again.
            }
            drive.meanwhile = null;
            final reason = 'at $at, $title';

            final now = await seen(checkChanged: true);
            expect(now, hasLength(1), reason: reason);
            expect(
              now.values.single,
              anyOf(equals([1, 2, 3, 4, 5]), equals([9, 8, 7])),
              reason: reason,
            );
            await sync([put(x, 'Last', editedHash)]);
            expect(await seen(), {
              'Last': [9, 8, 7],
            }, reason: reason);
          }
        }
      });
    }

    test('a device that read the folder earlier doesn\'t write over another\'s '
        'file', () async {
      await sync([]);
      final late = CloudPeer(drive, id: 'f', name: 'Folder');
      await late.snapshot(noLog, (_, _) {});
      await sync([put(x, 'X', hash, isNew: true)]);
      await expectLater(
        late.apply(
          SidePlan()..ops.add(put(x, 'X', editedHash, isNew: true)),
          (_) => edited,
          noLog,
          (_, _) {},
        ),
        throwsA(isA<SyncConflict>()),
      );
      expect(await seen(), {
        'X': [1, 2, 3, 4, 5],
      });
    });

    test('a large sync that stopped while naming its files is found '
        'whole', () async {
      final many = <String, File>{};
      final ops = <SyncOp>[];
      for (var i = 0; i < 30; i++) {
        final file = File('${tmp.path}/many-$i')
          ..writeAsBytesSync([i, ...List.filled(i, 0)]);
        final hash = await hashFile(file);
        many[hash] = file;
        ops.add(
          PutScore(
            SideScore(
              uid: '${10000000 + i}-aaaa-bbbb-cccc-000000000000',
              title: 'Piece $i',
              sections: {
                ScoreSection.document: SectionValue(
                  at: DateTime.utc(2026),
                  data: {'pdf': FileRef(hash: hash, size: i + 1).toJson()},
                ),
              },
            ),
            isNew: true,
          ),
        );
      }
      // The manifest twice, the files, the library, then some names.
      drive.left = 33 + 12;
      final peer = CloudPeer(drive, id: 'f', name: 'Folder');
      await peer.snapshot(noLog, (_, _) {});
      await peer.apply(
        SidePlan()..ops.addAll(ops),
        (h) => many[h],
        noLog,
        (_, _) {},
      );
      expect(pdfsWaiting(drive), 18);
      drive.left = null;
      expect(await seen(), hasLength(30));
      await sync([put(x, 'X', hash, isNew: true)]);
      expect(pdfsWaiting(drive), 0);
      expect(await seen(checkChanged: true), hasLength(31));
    });

    test('a file moved by a sync that stopped before is found', () async {
      await sync([put(x, 'Old', hash, isNew: true)]);
      await drive.move(
        'scores/Old (11111111).pdf',
        'scores/New (11111111).pdf',
      );
      await sync([put(x, 'New', hash)]);
      expect(await seen(), {
        'New': [1, 2, 3, 4, 5],
      });
    });

    test('a file waiting beside another is not imported', () {
      final at = CloudFolder.beside('scores/A (1111).pdf', editedHash);
      expect(at, endsWith('.pdf'));
      expect(CloudFolder.isBeside(at), isTrue);
      expect(CloudFolder.isBeside('scores/A (1111).pdf'), isFalse);
    });
  });

  test('a file dropped in the folder is imported once, even when the sync '
      'stops there', () async {
    await AppStorage.init(dir: Directory('${tmp.path}/lib')..createSync());
    await Library.load();
    addTearDown(() async {
      await AppStorage.flush();
      await Library.close();
      AppStorage.reset();
    });
    final drive = FakeDrive();
    final first = CloudPeer(drive, id: 'f', name: 'Folder');
    await first.snapshot(noLog, (_, _) {});
    await first.apply(SidePlan(), (_) => null, noLog, (_, _) {});
    drive.files['scores/Dropped.pdf'] = (
      bytes: Uint8List.fromList([4, 4, 4]),
      rev: 'x',
    );
    var imported = 0;
    Future<String?> importer(Library _, File f, String name) async {
      imported++;
      final lib = Library.shared;
      final id = lib.nextScoreId;
      lib.add(Score(id: id, title: name));
      return lib.byId(id).uid;
    }

    for (var i = 0; i < 2; i++) {
      // Looked at, then left before anything was written.
      final peer = CloudPeer(
        drive,
        id: 'f',
        name: 'Folder',
        options: () => const SyncOptions(searchNew: true),
        importer: importer,
      )..library = Library.shared;
      await peer.snapshot(noLog, (_, _) {});
    }
    expect(imported, 1);
  });

  test('a file a stopped sync left is not imported', () async {
    final drive = FakeDrive();
    final first = CloudPeer(drive, id: 'f', name: 'Folder');
    await first.snapshot(noLog, (_, _) {});
    await first.apply(SidePlan(), (_) => null, noLog, (_, _) {});
    final left = CloudFolder.pathFor(
      'scores',
      'Clair de Lune',
      '3f2a91c0-aaaa-bbbb-cccc-000000000000',
      'pdf',
    );
    for (final path in [left, CloudFolder.beside(left, hash), 'My own.pdf']) {
      drive.files[path] = (
        bytes: Uint8List.fromList(path.codeUnits),
        rev: path,
      );
    }
    final imported = <String>[];
    final peer = CloudPeer(
      drive,
      id: 'f',
      name: 'Folder',
      options: () => const SyncOptions(searchNew: true),
      importer: (_, _, name) async {
        imported.add(name);
        return null;
      },
    )..library = Library.shared;
    await peer.snapshot(noLog, (_, _) {});
    expect(imported, ['My own.pdf']);
  });

  test('a copy of a file the folder has is not another score; one moved by '
      'hand is found', () async {
    final drive = FakeDrive();
    final first = CloudPeer(drive, id: 'f', name: 'Folder');
    await first.snapshot(noLog, (_, _) {});
    await first.apply(addPlan(), (_) => pdfFile, noLog, (_, _) {});
    final at = drive.files.keys.singleWhere((p) => p.startsWith('scores/'));
    drive.files['Copy.pdf'] = drive.files[at]!;
    CloudPeer peer() => CloudPeer(
      drive,
      id: 'f',
      name: 'Folder',
      options: () => const SyncOptions(searchNew: true),
      importer: (_, _, _) async => fail('imported'),
    )..library = Library.shared;
    await peer().snapshot(noLog, (_, _) {});
    drive.files.remove(at);
    final moved = peer();
    await moved.snapshot(noLog, (_, _) {});
    final dest = File('${tmp.path}/out');
    await moved.fetch(FileRef(hash: hash, size: 5), dest);
    expect(dest.lengthSync(), 5);
  });

  for (final same in [true, false]) {
    test('the user\'s own PDF, ${same ? 'touched' : 'replaced'}, stays where '
        'it is', () async {
      final drive = FakeDrive();
      const path = 'Choir/Ave.pdf';
      Future<void> sync(SidePlan plan) async {
        final peer = CloudPeer(
          drive,
          id: 'f',
          name: 'Folder',
          options: () => const SyncOptions(checkChanged: true),
        );
        await peer.snapshot(noLog, (_, _) {});
        await peer.apply(
          plan,
          (h) => h == hash ? pdfFile : null,
          noLog,
          (_, _) {},
        );
      }

      await sync(addPlan());
      // As importing it from the folder leaves the index.
      drive.files.remove('scores/Clair de Lune (3f2a91c0).pdf');
      final entry = IndexEntry(
        path: path,
        size: 5,
        rev: await drive.write(path, pdfFile.readAsBytesSync()),
        source: true,
      );
      const at = CloudFolder.library;
      final j = jsonDecode(utf8.decode(drive.files[at]!.bytes)) as Map;
      (j['index'] as Map)[hash] = entry.toJson();
      await drive.write(at, utf8.encode(jsonEncode(j)));

      await drive.write(
        path,
        same ? pdfFile.readAsBytesSync() : Uint8List.fromList([9, 8, 7]),
      );
      await sync(SidePlan());
      expect(drive.files, contains(path));
      await sync(
        SidePlan()
          ..ops.add(
            TrashScore(
              uid: '3f2a91c0-aaaa-bbbb-cccc-000000000000',
              title: 'Clair de Lune',
              at: DateTime.utc(2026, 2),
            ),
          ),
      );
      await sync(SidePlan());
      expect(drive.files, contains(path));
    });
  }
}
