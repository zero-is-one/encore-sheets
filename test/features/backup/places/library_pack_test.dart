import 'dart:io';

import 'package:encore_sheets/features/backup/places/library_pack.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

void main() {
  test('packing that fails leaves nothing beside the copy', () async {
    final tmp = await Directory.systemTemp.createTemp('encore_pack');
    addTearDown(() => tmp.delete(recursive: true));
    final copy = File('${tmp.path}${Platform.pathSeparator}copy.db');
    sqlite3.open(copy.path)
      ..execute('CREATE TABLE t (a)')
      ..close();
    // Windows doesn't delete a file that's open: the packed one can't
    // take its place.
    final open = await copy.open();
    addTearDown(open.close);

    await expectLater(
      LibraryPack.pack(copy),
      throwsA(isA<FileSystemException>()),
    );
    expect(tmp.listSync().map((f) => f.uri.pathSegments.last), ['copy.db']);
  }, skip: Platform.isWindows ? false : 'an open file can be deleted here');
}
