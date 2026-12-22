import 'dart:io';

import 'package:encore_sheets/core/storage/restore_files.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory tmp;
  late String root;
  late RestoreFiles files;

  File at(String path) => File('$root/$path');
  void put(String base, Map<String, String> texts) {
    for (final MapEntry(key: name, value: text) in texts.entries) {
      File('$base/$name')
        ..createSync(recursive: true)
        ..writeAsStringSync(text);
    }
  }

  Map<String, String> here() => {
    for (final e in Directory(root).listSync(recursive: true))
      if (e is File)
        e.path.substring(root.length + 1).replaceAll(r'\', '/'): e
            .readAsStringSync(),
  };

  const old = {'library.db': 'old', 'takes/1.m4a': 'take', 'device.json': 'me'};
  const incoming = {'library.db': 'new', 'scores/2.pdf': 'pdf'};
  const swapped = {...incoming, 'device.json': 'me'};

  void swap() => files.swap(
    old: ['library.db', 'takes/1.m4a'],
    incoming: [...incoming.keys],
  );

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('encore_swap');
    root = '${tmp.path}/library';
    files = RestoreFiles(root);
    put(root, old);
    files.begin();
    put(files.staging.path, incoming);
  });

  tearDown(() {
    RestoreFiles.resetMove();
    tmp.deleteSync(recursive: true);
  });

  void onlyLibraryLeft() => expect(
    tmp.listSync().map((e) => e.path.split(RegExp(r'[\\/]')).last),
    ['library'],
  );

  test('swaps the files and leaves the ones that stay', () {
    swap();
    files.end();
    expect(here(), swapped);
    onlyLibraryLeft();
  });

  test('a file in use leaves the library as it was', () {
    RestoreFiles.move = (from, to) {
      if (from.path.startsWith(root) && from.path.endsWith('1.m4a')) {
        throw const FileSystemException('in use');
      }
      from.renameSync(to);
    };
    // (The library folder's own files only.)
    expect(swap, throwsA(isA<FileSystemException>()));
    files.end();
    expect(here(), old);
    onlyLibraryLeft();
  });

  test('a new file that cannot be moved in brings the old ones back', () {
    RestoreFiles.move = (from, to) {
      if (to == at('scores/2.pdf').path) {
        throw const FileSystemException('full');
      }
      from.renameSync(to);
    };
    expect(swap, throwsA(isA<FileSystemException>()));
    files.end();
    expect(here(), old);
    onlyLibraryLeft();
  });

  test('closed after any move, launch has one whole library', () {
    final moves = 2 + incoming.length;
    for (var n = 0; n <= moves; n++) {
      tmp.listSync().forEach((e) => e.deleteSync(recursive: true));
      put(root, old);
      files.begin();
      put(files.staging.path, incoming);
      var left = n;
      // Every move after the [n]th fails, taking back included: closed.
      RestoreFiles.move = (from, to) {
        if (left-- <= 0) throw const FileSystemException('closed');
        from.renameSync(to);
      };
      try {
        swap();
      } on FileSystemException {
        // The app is gone: nothing tidies up.
      }
      RestoreFiles.resetMove();
      RestoreFiles(root).finish();
      // (After two, taking back got as far as saying so.)
      expect(here(), n <= 2 ? old : swapped, reason: 'closed after $n moves');
      onlyLibraryLeft();
    }
  });

  test('a finished launch leaves a later restore alone', () {
    swap();
    files
      ..end()
      ..finish()
      ..begin();
    put(files.staging.path, {'library.db': 'half'});
    files.finish();
    expect(here(), swapped);
  });
}
