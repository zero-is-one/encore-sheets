import 'dart:io';
import 'dart:typed_data';

import 'package:encore_sheets/features/import/cloud/downloaded_files.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('what doesn’t fit in memory goes to files, gone once done', () async {
    final dir = Directory.systemTemp.createTempSync('downloads');
    addTearDown(() {
      if (dir.existsSync()) dir.deleteSync(recursive: true);
    });
    final files = DownloadedFiles(inMemory: 10, folder: dir);
    final a = await files.keep('a.pdf', Uint8List(8));
    expect(dir.listSync(), isEmpty);
    final b = await files.keep('b.pdf', Uint8List(8));
    final again = await files.keep('b.pdf', Uint8List(9));
    expect([a.name, b.name, again.name], ['a.pdf', 'b.pdf', 'b.pdf']);
    expect(
      [
        for (final f in [a, b, again]) await f.length(),
      ],
      [8, 8, 9],
    );
    expect(File(b.path).existsSync(), isTrue);
    await files.clear();
    expect(dir.existsSync(), isFalse);
    await files.keep('c.pdf', Uint8List(8));
    expect(dir.existsSync(), isFalse);
  });
}
