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

  test(
    'a copy of the old one that cannot be deleted is not put back',
    () async {
      // Large, so that writing it takes a while.
      final large = Uint8List(1 << 24);
      final open = file.openSync();
      // Another program looks at the copy as soon as it's there.
      RandomAccessFile? held;
      final before = File('${file.path}.before.tmp');
      final writing = replaceFile(file, large);
      while (held == null) {
        try {
          held = before.openSync();
        } on FileSystemException {
          await Future<void>.delayed(Duration.zero);
        }
      }
      await writing;
      expect(file.lengthSync(), large.length);
      expect(before.existsSync(), isTrue);

      // Still open at the next launch.
      await finishReplacing(tmp);
      expect(file.lengthSync(), large.length);

      held.closeSync();
      open.closeSync();
      await finishReplacing(tmp);
      expect(file.lengthSync(), large.length);
      expect(tmp.listSync(), hasLength(1));

      // The next one is put back again when it's cut short.
      file.renameSync(before.path);
      file.writeAsStringSync('n');
      await finishReplacing(tmp);
      expect(file.lengthSync(), large.length);
    },
    skip: !Platform.isWindows,
  );

  test('what a save that failed left is not put back over a later one, nor '
      'over a file deleted since', () async {
    final before = File('${file.path}.before.tmp')..writeAsStringSync('old');
    await replaceFile(file, next);
    expect(tmp.listSync(), hasLength(1));
    await finishReplacing(tmp);
    expect(file.readAsStringSync(), 'new');

    before.writeAsStringSync('old');
    file.deleteSync();
    forgetReplaced(file);
    await finishReplacing(tmp);
    expect(tmp.listSync(), isEmpty);
  });

  test('a file closed on half-written goes back to the old one', () async {
    file.renameSync('${file.path}.before.tmp');
    file.writeAsStringSync('n');
    await finishReplacing(tmp);
    expect(file.readAsStringSync(), 'old');
    expect(tmp.listSync(), hasLength(1));
  });
}
