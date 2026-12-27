import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/features/import/other_apps/other_app.dart';
import 'package:encore_sheets/features/import/other_apps/other_app_actions.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdfrx/pdfrx.dart';

import 'fsb_fixture.dart';
import 'msb_fixture.dart';

/// A backup the system hands over without a file to read from is copied
/// first; the copy (gigabytes, sometimes) mustn't stay behind.
void main() {
  late Directory dir;
  late Directory temp;

  setUp(() async {
    await pdfrxInitialize();
    dir = await Directory.systemTemp.createTemp('copy_test');
    temp = await Directory('${dir.path}/temp').create();
    await AppStorage.init(dir: dir);
  });
  tearDown(() async {
    try {
      await dir.delete(recursive: true);
    } on FileSystemException {
      // Windows may hold a file open a moment longer.
    }
  });

  XFile pathless(String name, Uint8List bytes) =>
      XFile.fromData(bytes, name: name, path: name);

  Future<void> check(
    String name,
    Uint8List bytes, {
    String called = 'mine',
  }) async {
    final backup = await readOtherAppFile(pathless(name, bytes), temp: temp);
    expect(backup.name, called);
    expect(temp.listSync(), isNotEmpty);
    await backup.source!.dispose();
    expect(temp.listSync(), isEmpty);
  }

  test('forScore', () async {
    final f = FsbFixture()..add('{%DOCUMENTS_DIR%}/A.pdf', await fixturePdf(1));
    await check('mine.4sb', File(await f.write(dir)).readAsBytesSync());
  });

  test('forScore, chosen by its row, whatever the file is called', () async {
    final f = FsbFixture()..add('{%DOCUMENTS_DIR%}/A.pdf', await fixturePdf(1));
    final bytes = File(await f.write(dir)).readAsBytesSync();
    final backup = await readOtherAppFile(
      pathless('mine.bin', bytes),
      chosen: OtherApp.forScore,
      temp: temp,
    );
    expect(backup.app, OtherApp.forScore);
    await backup.source!.dispose();
  });

  test('MobileSheets', () async {
    final f = MsbFixture(await dir.createTemp('fx'));
    f.file(f.song('A'), 'a.pdf', bytes: await fixturePdf(1));
    await check('mine.msb', File(f.write()).readAsBytesSync());
  });

  test('one with a name this device does not allow', () async {
    final f = MsbFixture(await dir.createTemp('fx'));
    f.file(f.song('A'), 'a.pdf', bytes: await fixturePdf(1));
    await check(
      'Mine? "All" *.msb',
      File(f.write()).readAsBytesSync(),
      called: 'Mine? "All" *',
    );
  });

  test('one that is not a backup', () async {
    for (final name in ['bad.msb', 'bad.4sb']) {
      await expectLater(
        readOtherAppFile(
          pathless(name, Uint8List.fromList(utf8.encode('nonsense' * 50))),
          temp: temp,
        ),
        throwsA(anything),
      );
      expect(temp.listSync(), isEmpty, reason: name);
    }
  });
}
