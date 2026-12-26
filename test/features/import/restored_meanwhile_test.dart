import 'dart:io';
import 'dart:typed_data';

import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/library/library_import.dart';
import 'package:encore_sheets/core/models/setlist.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/core/storage/backup.dart';
import 'package:encore_sheets/features/import/import_options.dart';
import 'package:encore_sheets/features/import/job/import_job.dart';
import 'package:encore_sheets/features/import/job/import_units.dart';
import 'package:encore_sheets/features/import/other_apps/forscore/fsb_source.dart';
import 'package:encore_sheets/features/import/other_apps/mobilesheets/msb_source.dart';
import 'package:encore_sheets/features/import/other_apps/other_app.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_model.dart';
import 'package:encore_sheets/features/reader/marks/score_marks.dart';
import 'package:encore_sheets/features/reader/practice/audio_library.dart';
import 'package:encore_sheets/features/share/score_package.dart';
import 'package:encore_sheets/features/sync/cloud/cloud_folder.dart';
import 'package:encore_sheets/features/sync/cloud/cloud_import.dart';
import 'package:encore_sheets/features/sync/cloud/cloud_peer.dart';
import 'package:encore_sheets/features/sync/model/sync_options.dart';
import 'package:encore_sheets/features/sync/run/sync_session.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../helpers/slow_disk.dart';
import '../sync/cloud/cloud_peer_test.dart' show FakeDrive;
import 'bplist_writer.dart';
import 'fsb_fixture.dart';
import 'msb_fixture.dart';

/// A file called [name] whose bytes [_read] gives.
class _File extends XFile {
  _File(this.name, this._read) : super(name);

  @override
  final String name;
  final Future<Uint8List> Function() _read;

  @override
  Future<Uint8List> readAsBytes() => _read();
}

/// A sync folder in which something happens before a file arrives.
class _Folder extends FakeDrive {
  Future<void> Function(String path)? downloading;

  @override
  Future<void> download(String path, File dest) async {
    await downloading?.call(path);
    await super.download(path, dest);
  }
}

class _Yes implements SyncPrompter {
  @override
  Future<bool> confirm(SyncWarning w) async => true;
}

/// Imports a link left running, with another library restored meanwhile. Its
/// scores have the ids the import gave its own.
void main() {
  late Directory tmp;

  setUpAll(pdfrxInitialize);

  setUp(() async {
    tmp = Directory.systemTemp.createTempSync('encore-restored-');
    await AppStorage.init(dir: tmp);
    await Library.load();
  });

  tearDown(() async {
    await AppStorage.flush();
    await Library.close();
    AppStorage.reset();
    ScoreInk.clearCache();
    ScoreMarks.clearCache();
    tmp.deleteSync(recursive: true);
  });

  /// A backup of a library with [count] scores; an empty one is open after.
  Future<Uint8List> backupOf(int count) async {
    final empty = await Backups.create(full: true);
    for (var i = 1; i <= count; i++) {
      await Library.shared.importPdf(
        await fixturePdf(2, label: 'Kept $i'),
        fileName: 'Kept $i.pdf',
        pages: 2,
      );
    }
    final zip = await Backups.create(full: true);
    await Backups.restore(empty);
    ScoreInk.clearCache();
    ScoreMarks.clearCache();
    expect(Library.shared.scores, isEmpty);
    return zip;
  }

  /// The PDFs in the library folder, by name.
  Map<String, List<int>> pdfs() => {
    for (final f in Directory(AppStorage.file('scores').path).listSync())
      if (f is File) f.uri.pathSegments.last: f.readAsBytesSync(),
  };

  test('a setlist file that stops leaves the restored scores alone', () async {
    final zip = await backupOf(3);
    final lib = Library.shared;
    final ids = [
      for (final name in ['A', 'B'])
        (await lib.importPdf(
          await fixturePdf(1, label: name),
          fileName: '$name.pdf',
          pages: 1,
        )).id,
    ];
    final package = await setlistPackage(
      Setlist(id: 'x', name: 'S', meta: '', scoreIds: ids),
    );
    lib.trashScores(ids);
    ids.forEach(lib.eraseFromTrash);
    // As when the library was new: its ids are the restored scores' own.
    await AppStorage.flush();
    AppStorage.remove('score_ids');
    await AppStorage.flush();
    await Library.load();

    Future<void>? restoring;
    final now = Library.shared;
    await expectLater(
      importPackage(
        package,
        cancelled: () {
          // One of the two is in.
          if (now.scores.isNotEmpty) {
            restoring ??= Backups.restore(zip);
          }
          return false;
        },
      ),
      throwsA(isA<LibraryGone>()),
    );
    await restoring;

    expect(
      {for (final s in Library.shared.scores) s.title},
      {'Kept 1', 'Kept 2', 'Kept 3'},
    );
    expect(Library.shared.trash, isEmpty);
    expect(Library.shared.setlists, isEmpty);
    expect(pdfs(), hasLength(3));
  });

  /// Restores [zip] while the storage is next asked to save everything.
  void restoreAtNextFlush(Uint8List zip) {
    var asked = false;
    AppStorage.flushers.add(() async {
      if (asked) return;
      asked = true;
      await Backups.restore(zip);
      ScoreInk.clearCache();
      ScoreMarks.clearCache();
    });
  }

  /// Imports [open]'s backup again onto the scores it gave before, with
  /// another library restored in between, which it leaves as it was.
  Future<void> stops(Future<OtherAppBackup> Function() open) async {
    final zip = await backupOf(3);
    Future<OtherAppResult> import(OtherAppBackup b) async {
      try {
        return await b.source!.run(
          const OtherAppChoices(parts: {...OtherAppPart.values}),
          progress: (_) {},
          cancelled: () => false,
        );
      } finally {
        await b.source!.dispose();
      }
    }

    expect((await import(await open())).scores, greaterThan(0));
    final old = Library.shared.scores.map((s) => s.id).toSet();
    final again = await open();
    restoreAtNextFlush(zip);
    await expectLater(import(again), throwsA(isA<LibraryGone>()));
    await AppStorage.flush();

    expect(Library.shared.scores.map((s) => s.id).toSet().union(old), old);
    expect(Library.shared.setlists, isEmpty);
    for (final s in Library.shared.scores) {
      expect(s.title, startsWith('Kept'));
      for (final kind in ['marks', 'ink', 'practice']) {
        expect(AppStorage.read('$kind/${s.id}'), isNull);
      }
    }
    expect(AppStorage.read('import-sources'), isNull);
    expect(AppStorage.read('audio/library'), isNull);
  }

  test('a MobileSheets import stops', () async {
    final f = MsbFixture(await tmp.createTemp('fx'));
    final songs = <int>[];
    for (final (i, name) in ['A', 'B', 'C'].indexed) {
      final song = f.song(name);
      songs.add(song);
      f
        ..file(song, '$name.pdf', bytes: await fixturePdf(2, label: name))
        ..bookmark(song, 'Coda', 2)
        ..draw(f.mark(song, 0, 1, [1, 4, 2, 10, 10, 20, 20]))
        ..audio(song, '$name.mp3', Uint8List.fromList([i, 2, 3]));
    }
    f.group('Setlists', 'SetlistSong', 'SetlistId', 'Gig', songs);
    final path = f.write();
    await stops(() => openMobileSheetsBackup(path, name: 'x', temp: tmp));
  });

  test('a forScore import stops', () async {
    final fx = FsbFixture()
      ..add(
        'A.4sb',
        writeBplist({
          for (final name in ['A', 'B', 'C']) ...{
            '$name.pdf|title': name,
            '$name.pdf|bookmarks': [
              {'Title': 'Coda', 'First Page': 2},
            ],
          },
        }),
      );
    for (final name in ['A', 'B', 'C']) {
      fx.add('{%DOCUMENTS_DIR%}/$name.pdf', await fixturePdf(3, label: name));
    }
    final path = await fx.write(await tmp.createTemp('fx'));
    await stops(() => openForScoreBackup(path, name: 'x', temp: tmp));
  });

  test('an import of files stops, and says so', () async {
    final zip = await backupOf(1);
    final read = <String>[];
    ImportUnit unit(String name, {bool restore = false}) =>
        ImportUnit(ImportKind.pdf, [
          _File(name, () async {
            read.add(name);
            if (restore) await Backups.restore(zip);
            return fixturePdf(1, label: name);
          }),
        ], name: name);
    final report = await ImportJob([
      unit('A.pdf'),
      unit('B.pdf', restore: true),
      unit('C.pdf'),
    ], const ImportOptions(groups: ImportGroups(newSetlists: ['S']))).run();
    expect(read, ['A.pdf', 'B.pdf']);
    final o = report.outcomes.single;
    expect(o.name, 'B.pdf');
    expect(o.error, isA<LibraryGone>());
    expect(o.retryable, isFalse);
    expect(Library.shared.scores.single.title, 'Kept 1');
    expect(Library.shared.setlists, isEmpty);
    expect(AppStorage.read('import-sources'), isNull);
  });

  test('an audio file on its way in is not added', () async {
    final zip = await backupOf(1);
    final id = Library.shared.reserveScoreId();
    await expectLater(
      AudioLibrary.shared.importFile(
        _File('a.mp3', () async {
          await Backups.restore(zip);
          return Uint8List(3);
        }),
        score: id,
      ),
      throwsA(isA<LibraryGone>()),
    );
    await AppStorage.flush();
    expect(AppStorage.read('audio/library'), isNull);
  });

  for (final cancelled in [true, false]) {
    test('a search of the sync folder${cancelled ? ' that was left' : ''} '
        'stops', () async {
      final zip = await backupOf(1);
      final drive = _Folder();
      const options = SyncOptions(searchNew: true);
      final pdf = await fixturePdf(1);
      await Library.shared.importPdf(pdf, fileName: 'Own.pdf', pages: 1);
      Future<SyncSession> prepared() async {
        final s = SyncSession(
          CloudPeer(drive, id: 'f', name: 'Folder', options: () => options),
          options,
        );
        addTearDown(s.dispose);
        await s.prepare();
        return s;
      }

      await (await prepared()).run(_Yes());
      for (final name in ['A', 'B']) {
        await drive.write(
          '$name.pdf',
          Uint8List.fromList([...pdf, name.codeUnitAt(0)]),
        );
      }
      final s = await prepared();
      final library = await drive.read(CloudFolder.library);
      Map<String, Object?>? noted;
      drive.downloading = (path) async {
        if (!cancelled && path == 'A.pdf') return;
        drive.downloading = null;
        if (cancelled) s.cancel();
        await Backups.restore(zip);
        noted = AppStorage.read('cloud_imports');
      };
      await s.run(_Yes());
      expect(drive.downloading, isNull);
      expect(s.phase, SyncPhase.failed);
      expect(s.failure, isA<LibraryGone>());
      await AppStorage.flush();

      expect(Library.shared.scores.single.title, 'Kept 1');
      expect(pdfs(), hasLength(1));
      expect(AppStorage.read('cloud_imports'), noted);
      // Nor does the folder say they're scores.
      expect((await drive.read(CloudFolder.library))!.rev, library!.rev);
    });
  }

  test('nor is a file found in the sync folder', () async {
    final file = File('${tmp.path}/New.pdf')
      ..writeAsBytesSync(await fixturePdf(1));
    final adding = expectLater(
      importFolderFile(Library.shared, file, 'New.pdf'),
      throwsA(isA<LibraryGone>()),
    );
    await Library.load();
    await adding;
    expect(Library.shared.scores, isEmpty);
  });

  for (final open in [false, true]) {
    test(
      'a PDF put in place as a restore begins is replaced by the '
      "restored one${open ? ', also when the old one is open' : ''}",
      () async {
        final zip = await backupOf(1);
        final lib = Library.shared;
        final s = await lib.importPdf(
          await fixturePdf(1, label: 'Here'),
          fileName: 'Here.pdf',
          pages: 1,
        );
        final edited = await fixturePdf(3, label: 'Edited');
        final disk = SlowDisk('${s.id}.pdf', open: open);
        final writing = disk.run(
          () => lib.replacePdf(s, edited, pageIds: ['a', 'b', 'c']),
        );
        await disk.reached;

        final restoring = Backups.restore(zip);
        // Time to finish, if it doesn't wait.
        await restoring.timeout(const Duration(seconds: 2), onTimeout: () {});
        disk.go();
        await writing.then<void>((_) {}, onError: (_) {});
        await restoring;
        await AppStorage.flush();

        final kept = Library.shared.scores.single;
        expect(kept.title, 'Kept 1');
        expect(kept.id, s.id);
        final doc = await PdfDocument.openData(
          File(Library.pathOf(kept)!).readAsBytesSync(),
        );
        expect(doc.pages, hasLength(2));
        await doc.dispose();
        expect(AppStorage.read('pages/${s.id}'), isNull);
      },
    );
  }
}
