import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/library/library_import.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/core/storage/backup.dart' show Backups;
import 'package:encore_sheets/features/reader/practice/audio_library.dart';
import 'package:encore_sheets/features/sync/engine/planner.dart';
import 'package:encore_sheets/features/sync/engine/planner_options.dart';
import 'package:encore_sheets/features/sync/local/applier.dart';
import 'package:encore_sheets/features/sync/local/local_side.dart';
import 'package:encore_sheets/features/sync/local/section_stamper.dart';
import 'package:encore_sheets/features/sync/model/snapshot.dart';
import 'package:encore_sheets/features/sync/model/sync_options.dart';
import 'package:flutter_test/flutter_test.dart';

typedef _Taken = (Snapshot, Map<String, File>);

/// A track replaced on another device ([a]), arriving here ([b]).
void main() {
  late Directory tmp;
  late Directory a;
  late Directory b;

  Future<void> useFolder(Directory dir) async {
    AppStorage.reset();
    await AppStorage.init(dir: dir);
    SectionStamper.install();
    await Library.load();
  }

  Future<_Taken> taken() async {
    await AppStorage.flush();
    final side = LocalSide();
    final snap = await side.snapshot();
    return (
      snap,
      {for (final f in snap.files.values) f.hash: side.file(f.hash)!},
    );
  }

  /// Makes the only score's track one full of [fill].
  Future<_Taken> track(String name, int fill) async {
    final file = 'audio/library/$name.m4a';
    AppStorage.file(file)
      ..parent.createSync(recursive: true)
      ..writeAsBytesSync(List.filled(500, fill));
    AppStorage.write('practice/${Library.shared.scores.single.id}', {
      'track': {'path': file, 'name': name, 'ms': 1000},
    });
    return taken();
  }

  Future<void> bring(_Taken from) async {
    final side = LocalSide();
    final plan = await Planner(
      await side.snapshot(),
      from.$1,
      PlannerOptions.of(const SyncOptions(direction: SyncDirection.toThis)),
    ).run();
    await LocalApplier(
      files: (h) => from.$2[h],
      fingerprints: side.fingerprints,
    ).apply(plan.here);
  }

  String path() {
    final doc = AppStorage.read('practice/${Library.shared.scores.single.id}');
    return (doc!['track']! as Map)['path'] as String;
  }

  int music(String file) => AppStorage.file(file).readAsBytesSync().first;

  late _Taken first;
  late _Taken second;

  setUp(() async {
    tmp = Directory.systemTemp.createTempSync('encore-track-');
    a = Directory('${tmp.path}/a')..createSync();
    b = Directory('${tmp.path}/b')..createSync();
    await useFolder(a);
    await Library.shared.importPdf(
      Uint8List.fromList(List.generate(2000, (i) => i % 251)),
      fileName: 'One.pdf',
      pages: 1,
    );
    first = await track('t1', 1);
    second = await track('t2', 2);
    await useFolder(b);
    await bring(first);
  });

  tearDown(() async {
    await AppStorage.flush();
    await Library.close();
    AppStorage.reset();
    tmp.deleteSync(recursive: true);
  });

  test('another score with the old one keeps it', () async {
    final audio = AudioLibrary.shared;
    final score = Library.shared.scores.single.id;
    final old = audio.adopt(
      name: 't1',
      file: path(),
      length: Duration.zero,
      scores: {score, 999},
    );
    await bring(second);

    expect(music(path()), 2);
    expect(old.scores, {999});
    expect(music(old.file!), 1);

    // And back to the first: no third file.
    await bring(first);
    expect(path(), old.file);
  });

  test('one nothing uses goes', () async {
    final old = path();
    await bring(second);
    expect(music(path()), 2);
    expect(AppStorage.file(old).existsSync(), isFalse);
  });

  test('the copy kept before holds the track that goes, and no other '
      'recording', () async {
    final id = Library.shared.scores.single.id;
    final old = path();
    final take = 'audio/$id/take_1.m4a';
    AppStorage.file(take).writeAsBytesSync([3]);
    Future<Map<String, List<int>>> kept() async {
      final f = (await Backups.snapshots()).first.file;
      return {
        for (final e in ZipDecoder().decodeBytes(f.readAsBytesSync()).files)
          if (e.name.endsWith('.m4a')) e.name: e.content,
      };
    }

    await AppStorage.flush();
    // Only a title changes: nothing of the recordings goes.
    await useFolder(a);
    Library.shared.update(
      Library.shared.scores.single.copyWith(title: 'Renamed'),
    );
    AppStorage.write('practice/${Library.shared.scores.single.id}', {
      'track': {'path': 'audio/library/t1.m4a', 'name': 't1', 'ms': 1000},
    });
    final renamed = await taken();
    await useFolder(b);
    await bring(renamed);
    expect(Library.shared.scores.single.title, 'Renamed');
    expect(await kept(), isEmpty);

    // Snapshots are named by the millisecond.
    await Future<void>.delayed(const Duration(milliseconds: 5));
    await bring(second);
    expect(AppStorage.file(old).existsSync(), isFalse);
    expect(await kept(), {old: List.filled(500, 1)});

    // Going back to it brings the track back, and leaves the take.
    await Backups.restoreFile((await Backups.snapshots()).first.file);
    expect(path(), old);
    expect(music(old), 1);
    expect(music(take), 3);
  });
}
