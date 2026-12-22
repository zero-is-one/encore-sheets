import 'dart:io';
import 'dart:typed_data';

import 'package:encore_sheets/core/storage/replace_file.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory tmp;
  late File file;

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('encore_replace');
    file = File('${tmp.path}/1.pdf')..writeAsStringSync('old');
  });

  tearDown(() => tmp.deleteSync(recursive: true));

  final next = Uint8List.fromList('new'.codeUnits);

  test('replaces a file, and leaves nothing beside it', () async {
    await replaceFile(file, next);
    expect(file.readAsStringSync(), 'new');
    expect(tmp.listSync(), hasLength(1));
  });

  test('replaces one that is open', () async {
    final open = file.openSync();
    addTearDown(open.closeSync);
    await replaceFile(file, next);
    expect(file.readAsStringSync(), 'new');
    expect(tmp.listSync(), hasLength(1));
  });

  test('a file closed on half-written goes back to the old one', () async {
    file.renameSync('${file.path}.before.tmp');
    file.writeAsStringSync('n');
    await finishReplacing(tmp);
    expect(file.readAsStringSync(), 'old');
    expect(tmp.listSync(), hasLength(1));
  });
}
