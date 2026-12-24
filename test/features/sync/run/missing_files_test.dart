import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:encore_sheets/core/known_problem.dart';
import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/library/library_import.dart';
import 'package:encore_sheets/core/library/pdf_pages.dart';
import 'package:encore_sheets/core/models/score_section.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/core/storage/backup.dart';
import 'package:encore_sheets/core/storage/backup_parts.dart';
import 'package:encore_sheets/core/storage/db/library_db.dart' show LibraryDb;
import 'package:encore_sheets/core/storage/pending_files.dart';
import 'package:encore_sheets/features/reader/practice/audio_library.dart';
import 'package:encore_sheets/features/sync/backup/backup_peer.dart';
import 'package:encore_sheets/features/sync/cloud/cloud_peer.dart';
import 'package:encore_sheets/features/sync/local/section_stamper.dart';
import 'package:encore_sheets/features/sync/model/sync_event.dart';
import 'package:encore_sheets/features/sync/model/sync_options.dart';
import 'package:encore_sheets/features/sync/run/peer_memory.dart';
import 'package:encore_sheets/features/sync/run/sync_peer.dart';
import 'package:encore_sheets/features/sync/run/sync_session.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdfrx/pdfrx.dart';
import 'package:sqlite3/sqlite3.dart';

import '../cloud/cloud_peer_test.dart' show FakeDrive;
import 'devices.dart' show Devices;
import 'sync_session_test.dart' show Prompter;

/// Syncing while a file is missing on one side, or was replaced by hand.
void main() {
  late Directory tmp;

  setUp(() => tmp = Directory.systemTemp.createTempSync('encore-missing-'));

  tearDown(() async {
    PendingFiles.shared.replace(const []);
    await AppStorage.flush();
    await Library.close();
    AppStorage.reset();
    tmp.deleteSync(recursive: true);
  });

  /// This process becomes device [name].
  Future<void> on(String name) async {
    await AppStorage.flush();
    AppStorage.reset();
    await AppStorage.init(dir: Directory('${tmp.path}/$name')..createSync());
    await Library.load();
    AudioLibrary.reload();
    SectionStamper.install();
  }

  Uint8List music(int seed, [int size = 2000]) =>
      Uint8List.fromList(List.generate(size, (i) => i % seed));

  Future<void> import([int seed = 251]) => Library.shared.importPdf(
    music(seed),
    fileName: 'Piece $seed.pdf',
    pages: 3,
  );

  File pdf() => AppStorage.file(Library.shared.scores.single.file!);

  Iterable<String> inFolder(FakeDrive d, String kind) =>
      d.files.keys.where((k) => k.startsWith('$kind/'));

  Future<SyncSession> sync(SyncPeer peer, SyncOptions options) async {
    final s = SyncSession(peer, options);
    addTearDown(s.dispose);
    await s.prepare();
    expect(s.failure, isNull);
    await s.run(Prompter());
    return s;
  }

  final usual = SyncRules.defaults(SyncMode.cloud);

  Future<SyncSession> cloud(FakeDrive drive, [SyncOptions? options]) => sync(
    CloudPeer(
      drive,
      id: 'folder',
      name: 'Folder',
      options: () => options ?? usual,
    ),
    options ?? usual,
  );

  group('a missing PDF', () {
    test('comes back from the folder, which keeps it', () async {
      final drive = FakeDrive();
      await on('a');
      await import();
      await cloud(drive);
      pdf().deleteSync();
      expect((await cloud(drive)).failure, isNull);
      expect(inFolder(drive, 'scores'), hasLength(1));
      expect(pdf().readAsBytesSync(), music(251));

      // One way to the folder: it stays there, too.
      pdf().deleteSync();
      await cloud(drive, SyncRules.withDirection(usual, SyncDirection.toOther));
      expect(inFolder(drive, 'scores'), hasLength(1));
      await on('b');
      await cloud(drive);
      expect(pdf().readAsBytesSync(), music(251));
    });

    test('of a restored library, whoever has the larger content', () async {
      for (final seed in [251, 250, 249]) {
        final drive = FakeDrive();
        await on('a$seed');
        await import(seed);
        await cloud(drive);
        final light = await Backups.create(full: false);
        await on('c$seed');
        await Backups.restore(light);
        await Library.load();
        expect(PeerMemory.of('folder'), isNull);
        await cloud(drive);
        expect(inFolder(drive, 'scores'), hasLength(1), reason: '$seed');
        expect(pdf().readAsBytesSync(), music(seed), reason: '$seed');
      }
    });

    test('still to come from a backup is left alone, then sent', () async {
      final drive = FakeDrive();
      await on('a');
      await import();
      await cloud(drive);
      // Its pages were changed, and that was backed up.
      await Library.shared.replacePdf(
        Library.shared.scores.single,
        music(200, 2100),
      );
      final file = pdf();
      final bytes = file.readAsBytesSync();
      file.deleteSync();
      PendingFiles.shared.replace([Library.shared.scores.single.file!]);
      await cloud(drive);
      expect(file.existsSync(), isFalse);
      expect(inFolder(drive, 'scores'), hasLength(1));
      file.writeAsBytesSync(bytes);
      PendingFiles.shared.replace(const []);
      await cloud(drive);
      expect(file.readAsBytesSync(), bytes);
      await on('b');
      await cloud(drive);
      expect(pdf().readAsBytesSync(), bytes);
    });

    test('in the folder is sent again; edits still go across', () async {
      final drive = FakeDrive();
      await on('a');
      await import();
      await cloud(drive);
      await on('b');
      await cloud(drive);
      await Library.shared.replacePdf(
        Library.shared.scores.single,
        music(200, 2100),
      );
      await cloud(drive);
      await on('a');
      await cloud(drive);
      expect(pdf().readAsBytesSync(), music(200, 2100));

      drive.files.remove(inFolder(drive, 'scores').single);
      await cloud(drive, usual.copyWith(checkChanged: true));
      expect(inFolder(drive, 'scores'), hasLength(1));
      await on('c');
      expect((await cloud(drive)).failure, isNull);
      expect(pdf().readAsBytesSync(), music(200, 2100));
    });
  });

  test('one replaced in the folder comes with its own page count', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await pdfrxInitialize();
    final drive = FakeDrive();
    await on('a');
    await import();
    final whole = File('assets/test_scores/minuet_in_g.pdf').readAsBytesSync();
    final two = await assemblePdf(
      Library.shared.scores.single,
      [
        for (final p in [1, 2]) (source: 'file', page: p, quarterTurns: 0),
      ],
      files: {'file': whole},
    );
    await cloud(drive);
    final path = inFolder(drive, 'scores').single;
    for (final (bytes, named) in [
      (two, isEmpty),
      // Doesn't open: the last good one stays, and is sent again.
      (music(200, 2100), [path.split('/').last]),
    ]) {
      await drive.write(path, bytes);
      await on('a');
      final s = await cloud(drive, usual.copyWith(checkChanged: true));
      expect(s.failure, isNull);
      expect([
        for (final e in s.log)
          if (e.kind == SyncEventKind.skipped) e.name,
      ], named);
      expect(drive.files[path]!.bytes, two);
      for (final name in ['a', 'b']) {
        await on(name);
        await cloud(drive);
        expect(pdf().readAsBytesSync(), two, reason: name);
        expect(Library.shared.scores.single.pages, 2, reason: name);
      }
    }
  });

  test('files the folder lists but has not got don\'t stop a sync, and are '
      'sent again', () async {
    final drive = FakeDrive();
    await on('a');
    for (final seed in [251, 250, 249, 248]) {
      await import(seed);
    }
    await cloud(drive);
    final all = [...inFolder(drive, 'scores')];
    all.skip(1).forEach(drive.files.remove);
    await on('b');
    expect((await cloud(drive)).failure, isNull);
    await on('a');
    await cloud(drive);
    expect(inFolder(drive, 'scores'), unorderedEquals(all));
    await on('b');
    expect((await cloud(drive)).failure, isNull);
    expect(Library.shared.scores, hasLength(4));
    for (final s in Library.shared.scores) {
      expect(AppStorage.file(s.file!).existsSync(), isTrue, reason: s.title);
    }
  });

  test('a missing track comes back, with cues set meanwhile', () async {
    final options = usual.copyWith(audio: AudioMode.transfer);
    final drive = FakeDrive();
    await on('a');
    await import();
    final id = Library.shared.scores.single.id;
    final track = AppStorage.file('audio/$id/track.m4a');
    track.parent.createSync(recursive: true);
    track.writeAsBytesSync(music(100));
    void cues(List<Object?> cues) => AppStorage.write('practice/$id', {
      'track': {
        'path': 'audio/$id/track.m4a',
        'name': 'Take 1',
        'ms': 9000,
        'cues': cues,
      },
    });
    cues(const []);
    await cloud(drive, options);
    expect(inFolder(drive, 'audio'), hasLength(1));

    track.deleteSync();
    final some = [
      {'ms': 1000, 'page': 2},
    ];
    cues(some);
    await cloud(drive, options);
    expect(inFolder(drive, 'audio'), hasLength(1));
    expect(track.readAsBytesSync(), music(100));
    await on('b');
    await cloud(drive, options);
    final got = AppStorage.read('practice/${Library.shared.scores.single.id}')!;
    final there = (got['track']! as Map).cast<String, Object?>();
    expect(there['cues'], some);
    expect(
      AppStorage.file(there['path']! as String).readAsBytesSync(),
      music(100),
    );
  });

  test('a PDF replaced in the folder reaches every device', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await pdfrxInitialize();
    final other = File('assets/test_scores/minuet_in_g.pdf').readAsBytesSync();
    final checking = usual.copyWith(checkChanged: true);
    final drive = FakeDrive();
    await on('a');
    await import();
    await cloud(drive, checking);
    await drive.write(inFolder(drive, 'scores').single, other);
    await cloud(drive, checking);
    expect(pdf().readAsBytesSync(), other);
    await on('b');
    expect((await cloud(drive)).failure, isNull);
    expect(pdf().readAsBytesSync(), other);
  });

  group('a PDF renamed by hand in the folder is still the same score', () {
    final searching = usual.copyWith(searchNew: true);
    late FakeDrive drive;

    /// Device a's score, in the folder; its PDF is then renamed there.
    setUp(() async {
      TestWidgetsFlutterBinding.ensureInitialized();
      await pdfrxInitialize();
      drive = FakeDrive();
      await on('a');
      await Library.shared.importPdf(
        File('assets/test_scores/minuet_in_g.pdf').readAsBytesSync(),
        fileName: 'Minuet.pdf',
        pages: 3,
      );
      await cloud(drive);
      await drive.move(inFolder(drive, 'scores').single, 'Renamed.pdf');
    });

    void oneScore() {
      expect(Library.shared.scores, hasLength(1));
      expect(pdf().existsSync(), isTrue);
    }

    test('also when replaced files are checked for', () async {
      await cloud(drive, searching.copyWith(checkChanged: true));
      oneScore();
      await on('b');
      await cloud(drive);
      oneScore();
    });

    test('for a device that doesn\'t search', () async {
      await cloud(drive, searching);
      oneScore();
      await on('b');
      await cloud(drive);
      oneScore();
      await on('a');
      await cloud(drive, searching);
      oneScore();
    });

    test('for a device that never had it, once another has said it is '
        'gone', () async {
      await on('b');
      await cloud(drive);
      // Settled: nothing more to say.
      final said = drive.files['library.json']!.bytes;
      await cloud(drive);
      expect(drive.files['library.json']!.bytes, said);
      await on('c');
      await cloud(drive, searching);
      oneScore();
      final title = Library.shared.scores.single.title;
      for (final name in ['b', 'a']) {
        await on(name);
        await cloud(drive);
        oneScore();
        expect(Library.shared.scores.single.title, title);
      }
      expect(
        utf8.decode(drive.files['library.json']!.bytes),
        isNot(contains('"lost"')),
      );
      // One PDF, where the user put it.
      expect(inFolder(drive, 'scores'), isEmpty);
      expect(drive.files.keys, contains('Renamed.pdf'));
    });

    test('once another device has said it is gone', () async {
      await on('b');
      await cloud(drive, usual.copyWith(checkChanged: true));
      await on('a');
      await cloud(drive, searching);
      oneScore();
      await on('b');
      await cloud(drive);
      oneScore();
    });
  });

  test('merging a snapshot, which has no PDFs, leaves the pages', () async {
    await on('a');
    await import();
    await Backups.snapshot(Backups.beforeSync);
    final file = (await Backups.snapshots()).first.file;
    const options = Devices.asBackup;
    SyncPeer peer() => BackupPeer(file, label: 'Before sync');
    final same = SyncSession(peer(), options);
    addTearDown(same.dispose);
    await same.prepare();
    expect(same.preview!.changes, 0);

    await Library.shared.replacePdf(
      Library.shared.scores.single,
      music(200, 2100),
    );
    final now = Library.shared.scores.single;
    expect(now.pages, isNot(3));
    Library.shared.update(now.copyWith(title: 'Renamed'));
    await sync(peer(), options);
    final after = Library.shared.scores.single;
    expect(after.title, 'Piece 251');
    expect(after.pages, now.pages);
    expect(pdf().readAsBytesSync(), music(200, 2100));
  });

  test('the peers synced last are the ones remembered', () async {
    await on('a');
    await import();
    Future<void> with_(String id) =>
        sync(CloudPeer(FakeDrive(), id: id, name: id), usual);
    for (var i = 0; i < 12; i++) {
      await with_('p$i');
    }
    // First by name, last by time, whatever order the database has.
    await with_('a');
    await on('a');
    await with_('z');
    await on('a');
    expect(PeerMemory.of('a'), isNotNull);
    expect(PeerMemory.of('z'), isNotNull);
    expect(PeerMemory.of('p0'), isNull);
    expect(PeerMemory.of('p1'), isNull);
    expect(PeerMemory.of('p2'), isNotNull);
  });

  test('the parts still to come are named', () async {
    await on('a');
    await import();
    final uid = Library.shared.scores.single.uid;
    pdf().deleteSync();
    PendingFiles.shared.replace([Library.shared.scores.single.file!]);
    final s = SyncSession(
      CloudPeer(FakeDrive(), id: 'folder', name: 'Folder'),
      usual,
    );
    addTearDown(s.dispose);
    final snap = await s.local.snapshot();
    expect(snap.isComing(uid, ScoreSection.document), isTrue);
    expect(snap.isComing(uid, ScoreSection.audio), isFalse);
  });

  test('merging a copy without the recordings leaves the tracks, and needs '
      'no writing beside it', () async {
    await on('a');
    await import();
    final id = Library.shared.scores.single.id;
    final track = AppStorage.file('audio/$id/track.m4a');
    track.parent.createSync(recursive: true);
    track.writeAsBytesSync(music(100));
    void named(String name) => AppStorage.write('practice/$id', {
      'track': {'path': 'audio/$id/track.m4a', 'name': name, 'ms': 9000},
    });
    named('Take 1');
    await Backups.snapshot(Backups.beforeSync, include: BackupContents.light());
    final zip = (await Backups.snapshots()).first.file;
    const options = Devices.asBackup;
    final beside = <String>[];
    final watch = zip.parent.watch().listen((e) => beside.add(e.path));
    final same = SyncSession(BackupPeer(zip, label: 'Before sync'), options);
    addTearDown(same.dispose);
    await same.prepare();
    expect(same.failure, isNull);
    expect(same.preview!.changes, 0);
    await Future<void>.delayed(const Duration(milliseconds: 100));
    await watch.cancel();
    expect(beside.where((p) => p.endsWith('.tmp')), isEmpty);

    named('Take 2');
    Library.shared.update(
      Library.shared.scores.single.copyWith(title: 'Renamed'),
    );
    await sync(BackupPeer(zip, label: 'Before sync'), options);
    final now = (AppStorage.read('practice/$id')!['track']! as Map);
    expect(now['path'], 'audio/$id/track.m4a');
    expect(track.readAsBytesSync(), music(100));
  });

  test('a backup from a newer version isn\'t merged', () async {
    await on('a');
    await import();
    final db = File('${tmp.path}/newer.db');
    await Library.copySavedTo(db);
    sqlite3.open(db.path)
      ..execute('PRAGMA user_version = ${LibraryDb.version + 1}')
      ..close();
    final zip = File('${tmp.path}/newer.zip');
    await Backups.pack(
      zip,
      {LibraryDb.fileName: db.path},
      settings: false,
      bindings: false,
    );
    final s = SyncSession(BackupPeer(zip, label: 'Newer'), usual);
    addTearDown(s.dispose);
    await s.prepare();
    expect(s.failure, isA<BackupTooNew>());
  });
}
