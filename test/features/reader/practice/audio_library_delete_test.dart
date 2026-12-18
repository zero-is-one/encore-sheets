import 'dart:io';

import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/models/score.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/core/storage/pending_files.dart';
import 'package:encore_sheets/features/reader/practice/audio_library.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory tmp;
  late AudioLibrary audio;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('audio_delete');
    await AppStorage.init(dir: tmp);
    await Library.load();
    for (final id in [901, 902]) {
      Library.shared.add(Score(id: id, title: 'Score $id', composer: ''));
    }
    audio = AudioLibrary.shared;
  });

  tearDown(() async {
    PendingFiles.shared.replace(const []);
    await AppStorage.flush();
    await Library.close();
    AppStorage.reset();
    await tmp.delete(recursive: true);
  });

  LibraryAudio track(String name, Set<int> scores) {
    final file = 'audio/library/$name.mp3';
    AppStorage.file(file)
      ..createSync(recursive: true)
      ..writeAsBytesSync([1, 2, 3]);
    return audio.adopt(
      name: name,
      file: file,
      length: Duration.zero,
      scores: scores,
    );
  }

  Future<List<String>> unused() async => [
    for (final a in await audio.unused()) a.name,
  ];

  List<File> held() {
    final dir = Directory('${tmp.path}/deleted-audio');
    return dir.existsSync() ? dir.listSync().whereType<File>().toList() : [];
  }

  test('only a track no score uses is unused', () async {
    track('on a score', {901});
    track('in the trash', {902});
    track('on none', {});
    track('on an erased score', {555});
    Library.shared.trashScores([902]);
    expect(await unused(), ['on none', 'on an erased score']);

    Library.shared.emptyTrash();
    expect(await unused(), ['in the trash', 'on none', 'on an erased score']);
  });

  test("a track a score's practice settings still name is used", () async {
    final t = track('linked', {});
    AppStorage.write('practice/901', {
      'track': {'path': t.file, 'name': 'linked'},
    });
    expect(await unused(), isEmpty);
    expect((await audio.deleteUnused({t.id})).count, 0);
    expect(File(t.path!).existsSync(), isTrue);
  });

  test('a file on its way from a backup, or shared, is used', () async {
    final coming = track('coming', {});
    PendingFiles.shared.replace([coming.file!]);
    final used = track('used', {901});
    audio.adopt(name: 'twin', file: used.file, length: Duration.zero);
    expect(await unused(), isEmpty);
  });

  test('deleting leaves used tracks, and Undo brings the rest back', () async {
    final a = track('a', {});
    final b = track('b', {901});
    final c = track('c', {});
    final deleted = await audio.deleteUnused({a.id, b.id, c.id});
    expect(deleted.count, 2);
    expect(audio.items, [b]);
    expect(File(a.path!).existsSync(), isFalse);
    expect(File(b.path!).existsSync(), isTrue);

    deleted.undo();
    expect(audio.items, [a, b, c]);
    expect(File(a.path!).readAsBytesSync(), [1, 2, 3]);
    // Too late to erase them.
    deleted.finish();
    expect(File(c.path!).existsSync(), isTrue);
    expect(held(), isEmpty);
  });

  test('finishing erases the files, and Undo does nothing then', () async {
    final a = track('a', {});
    final deleted = await audio.deleteUnused({a.id});
    expect(held(), hasLength(1));
    deleted
      ..finish()
      ..undo();
    expect(held(), isEmpty);
    expect(audio.items, isEmpty);
  });

  test('closed before Undo ran out: erased at the next start', () async {
    final a = track('a', {});
    await audio.deleteUnused({a.id});
    await AppStorage.flush();
    AudioLibrary.reload();
    expect(audio.items, isEmpty);
    expect(held(), isEmpty);
  });

  test('closed before the deletion was saved: the file goes back', () async {
    final a = track('a', {});
    await AppStorage.flush();
    final saved = AppStorage.read('audio/library')!;
    await audio.deleteUnused({a.id});
    AppStorage.write('audio/library', saved);
    AudioLibrary.reload();
    expect(audio.items.single.id, a.id);
    expect(AppStorage.file(a.file!).existsSync(), isTrue);
    expect(held(), isEmpty);
  });
}
