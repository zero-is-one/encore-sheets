import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:encore_sheets/core/l10n/l10n.dart';
import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/models/score.dart';
import 'package:encore_sheets/core/models/setlist.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/features/reader/marks/score_marks.dart';
import 'package:encore_sheets/features/sync/library_merge.dart';
import 'package:encore_sheets/features/sync/sync_run.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// A sync folder in memory (JSON round-tripped, like a real one).
class _Folder extends SyncPeer {
  String? manifest;
  final pdfs = <String, Uint8List>{};
  int pdfWrites = 0;

  @override
  bool get writable => true;

  @override
  Future<SyncManifest?> readManifest() async => manifest == null
      ? null
      : SyncManifest.fromJson((jsonDecode(manifest!) as Map).cast());

  @override
  Future<Uint8List> readPdf(String uid) async => pdfs[uid]!;

  @override
  Future<void> writePdf(String uid, Uint8List bytes) async {
    pdfWrites++;
    pdfs[uid] = bytes;
  }

  @override
  Future<void> writeManifest(SyncManifest m) async =>
      manifest = jsonEncode(m.toJson());
}

/// One device: its own folder and library.
class _Device {
  _Device(this.dir) : lib = Library.fromJson(const {});

  final Directory dir;
  Library lib;

  Future<T> run<T>(Future<T> Function(Library lib) body) async {
    AppStorage.reset();
    await AppStorage.init(dir: dir);
    Library.shared = lib;
    ScoreMarks.clearCache();
    try {
      return await body(lib);
    } finally {
      await AppStorage.flush();
      lib = Library.shared;
    }
  }

  Future<SyncReport> sync(SyncPeer peer) => run((_) => runSync(peer));

  /// Adds a score with a PDF holding [content].
  Future<Score> addScore(String title, String content) => run((lib) async {
    final id = lib.nextScoreId;
    final file = 'scores/$id.pdf';
    final f = AppStorage.file(file);
    await f.parent.create(recursive: true);
    await f.writeAsString(content);
    lib.add(Score(id: id, title: title, file: file, addedAt: DateTime.now()));
    return lib.byId(id);
  });

  Score? byTitle(String title) =>
      lib.scores.where((s) => s.title == title).firstOrNull;

  String pdfOf(Score s) =>
      File('${dir.path}/library/${s.file}').readAsStringSync();
}

Future<void> _tick() => Future<void>.delayed(const Duration(milliseconds: 5));

void main() {
  late Directory tmp;
  late _Device a;
  late _Device b;
  late _Folder folder;

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('encore_sync_test');
    a = _Device(Directory('${tmp.path}/a')..createSync());
    b = _Device(Directory('${tmp.path}/b')..createSync());
    folder = _Folder();
  });

  tearDown(() {
    AppStorage.reset();
    Library.shared = Library.sample();
    tmp.deleteSync(recursive: true);
  });

  test('a new device gets every score, PDF and setlist', () async {
    final s1 = await a.addScore('Minuet', 'pdf one');
    await a.addScore('Prelude', 'pdf two');
    await a.run((lib) async {
      lib.saveSetlist(
        Setlist(id: 'new', name: 'Gig', meta: '', scoreIds: [s1.id]),
      );
    });
    final first = await a.sync(folder);
    // Two scores, the setlist and My library.
    expect(first.sent, 4);
    expect(folder.pdfs, hasLength(2));

    final got = await b.sync(folder);
    expect(got.received, 3);
    final minuet = b.byTitle('Minuet')!;
    expect(minuet.uid, s1.uid);
    expect(b.pdfOf(minuet), 'pdf one');
    expect(b.lib.setlists.single.scoreIds, [minuet.id]);

    // Nothing changed: nothing more to do.
    final again = await a.sync(folder);
    final en = lookupAppLocalizations(const Locale('en'));
    expect(again.summary(en), 'Already up to date');
    expect(got.summary(en), 'Synced · 3 items updated here');
    expect(first.summary(en), 'Synced · 4 sent');
    expect(folder.pdfWrites, 2);
  });

  test('edits to different scores on two devices are both kept', () async {
    await a.addScore('Minuet', 'one');
    await a.addScore('Prelude', 'two');
    await a.sync(folder);
    await b.sync(folder);

    await _tick();
    await a.run((lib) async {
      lib.update(a.byTitle('Minuet')!.copyWith(composer: 'Bach'));
    });
    await b.run((lib) async {
      lib.update(b.byTitle('Prelude')!.copyWith(rating: 5));
    });
    await b.addScore('Etude', 'three');

    await a.sync(folder);
    await b.sync(folder);
    await a.sync(folder);

    for (final d in [a, b]) {
      expect(d.byTitle('Minuet')!.composer, 'Bach');
      expect(d.byTitle('Prelude')!.rating, 5);
      expect(d.pdfOf(d.byTitle('Etude')!), 'three');
      expect(d.lib.scores, hasLength(3));
    }
  });

  test('the same score edited on both: the newer edit wins', () async {
    await a.addScore('Minuet', 'one');
    await a.sync(folder);
    await b.sync(folder);

    await a.run((lib) async {
      lib.update(a.byTitle('Minuet')!.copyWith(composer: 'Older'));
    });
    await _tick();
    await b.run((lib) async {
      lib.update(b.byTitle('Minuet')!.copyWith(composer: 'Newer'));
    });
    await b.sync(folder);
    await a.sync(folder);
    expect(a.byTitle('Minuet')!.composer, 'Newer');
  });

  test('a deletion moves the score to the Trash on the other device', () async {
    await a.addScore('Minuet', 'one');
    await a.sync(folder);
    await b.sync(folder);

    await _tick();
    await a.run((lib) async => lib.trashScores([a.byTitle('Minuet')!.id]));
    await a.sync(folder);
    await b.sync(folder);
    expect(b.lib.scores, isEmpty);
    expect(b.lib.trash.single.score.title, 'Minuet');

    // Recovering it on B is a newer edit: A gets it back too.
    await _tick();
    await b.run((lib) async => lib.recover(lib.trash.single.score.id));
    await b.sync(folder);
    await a.sync(folder);
    expect(a.byTitle('Minuet'), isNotNull);
    expect(a.lib.trash, isEmpty);
  });

  test('an erased score stays gone', () async {
    await a.addScore('Minuet', 'one');
    await a.sync(folder);
    await b.sync(folder);
    await _tick();
    await a.run((lib) async {
      lib
        ..trashScores([a.byTitle('Minuet')!.id])
        ..emptyTrash();
    });
    await a.sync(folder);
    await b.sync(folder);
    expect(b.lib.scores, isEmpty);
    expect(b.lib.trash, hasLength(1));
    // A never gets it back from the folder.
    await a.sync(folder);
    expect(a.lib.scores, isEmpty);
  });

  test('marks changed outside the library still sync', () async {
    final s = await a.addScore('Minuet', 'one');
    await a.sync(folder);
    await b.sync(folder);

    await _tick();
    await a.run((lib) async {
      AppStorage.write('marks/${s.id}', {
        'bookmarks': [
          {'page': 2, 'name': 'Coda'},
        ],
      });
    });
    await a.sync(folder);
    await b.sync(folder);
    final onB = b.byTitle('Minuet')!;
    final marks = await b.run((_) async => AppStorage.read('marks/${onB.id}'));
    expect(marks?['bookmarks'], [
      {'page': 2, 'name': 'Coda'},
    ]);
  });

  test('a changed PDF is sent and replaces the old one', () async {
    final s = await a.addScore('Minuet', 'one');
    await a.sync(folder);
    await b.sync(folder);
    await _tick();
    await a.run((lib) async {
      await AppStorage.file(s.file!).writeAsString('one, edited');
      lib.update(lib.byId(s.id).copyWith(pages: 2));
    });
    await a.sync(folder);
    expect(folder.pdfWrites, 2);
    await b.sync(folder);
    expect(b.pdfOf(b.byTitle('Minuet')!), 'one, edited');
  });
}
