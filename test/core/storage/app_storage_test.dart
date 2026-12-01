import 'dart:convert';
import 'dart:io';

import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory dir;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('app_storage_test');
    await AppStorage.init(dir: dir);
  });

  tearDown(() async {
    AppStorage.reset();
    await dir.delete(recursive: true);
  });

  Map<String, Object?> onDisk(String name) =>
      (jsonDecode(AppStorage.file('$name.json').readAsStringSync()) as Map)
          .cast();

  test('overlapping flushes of one document all land, newest last', () async {
    final flushes = <Future<void>>[];
    for (var i = 0; i < 20; i++) {
      AppStorage.write('prefs', {'n': i});
      flushes.add(AppStorage.flush());
    }
    await Future.wait(flushes);
    expect(onDisk('prefs'), {'n': 19});
    expect(File('${dir.path}/library/prefs.json.tmp').existsSync(), isFalse);
  });

  test('a document being written still reads as its new version', () async {
    AppStorage.write('prefs', {'n': 1});
    final flushing = AppStorage.flush();
    expect(AppStorage.read('prefs'), {'n': 1});
    await flushing;
    expect(AppStorage.read('prefs'), {'n': 1});
  });

  test('remove wins over a write under way', () async {
    AppStorage.write('ink/3', {'n': 1});
    final flushing = AppStorage.flush();
    AppStorage.remove('ink/3');
    await flushing;
    await AppStorage.flush();
    expect(File('${dir.path}/library/ink/3.json').existsSync(), isFalse);
  });
}
