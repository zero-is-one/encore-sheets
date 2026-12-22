import 'dart:io';
import 'dart:typed_data';

import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/library/library_import.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/features/reader/practice/audio_library.dart';
import 'package:encore_sheets/features/sync/engine/planner.dart';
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
      SyncRules.withDirection(const SyncOptions(), SyncDirection.toThis),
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
}
