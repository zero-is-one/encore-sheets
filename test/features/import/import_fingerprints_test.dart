import 'dart:io';

import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/features/import/job/import_fingerprints.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('two imports open at once both remember what they read', () async {
    final tmp = await Directory.systemTemp.createTemp('encore_prints');
    await AppStorage.init(dir: tmp);
    addTearDown(() async {
      await AppStorage.flush();
      AppStorage.reset();
      await tmp.delete(recursive: true);
    });
    final library = Library.sample();
    final [a, b, c, ...] = library.scores;
    final first = ImportFingerprints(library);
    final second = ImportFingerprints(library);
    first.remember('one', a, made: 'pdf');
    second.remember('two', b);
    await AppStorage.flush();
    first.remember('three', c);

    final next = ImportFingerprints(library);
    expect(next.known('one')?.id, a.id);
    expect(next.madePdf('one', a), 'pdf');
    expect(next.known('two')?.id, b.id);
    expect(next.known('three')?.id, c.id);
  });
}
