import 'dart:io';

import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/models/score.dart';
import 'package:encore_sheets/core/models/score_section.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/core/storage/db/search_db.dart';
import 'package:encore_sheets/features/reader/search/page_text_index.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory tmp;

  setUp(() async {
    tmp = Directory.systemTemp.createTempSync('encore-text-');
    await AppStorage.init(dir: tmp);
    await Library.load();
    await Library.replaceWith(Library.sample());
  });

  tearDown(() async {
    await Library.close();
    AppStorage.reset();
    tmp.deleteSync(recursive: true);
  });

  test('reads each score once, again when its PDF changes, and drops '
      'erased ones', () async {
    final read = <int>[];
    Future<List<String>> textOf(Score s) async {
      read.add(s.id);
      return ['${s.title} intro', 'Lacrimosa <${s.id}>'];
    }

    await PageTextIndex.update(textOf: textOf);
    final lib = Library.shared;
    expect(read, hasLength(lib.scores.length));
    final db = Library.database!;
    final first = lib.scores.first;
    expect(
      (await db.searchPages('lacrimosa <${first.id}>')).map((h) => h.page),
      [1],
    );

    read.clear();
    await PageTextIndex.update(textOf: textOf);
    expect(read, isEmpty);

    // A page edit dates the document: read again.
    lib.stampSections(first.id, [ScoreSection.document]);
    await PageTextIndex.update(textOf: textOf);
    expect(read, [first.id]);

    lib
      ..trashScores([first.id])
      ..emptyTrash();
    await PageTextIndex.update(textOf: textOf);
    expect(await db.searchPages('lacrimosa <${first.id}>'), isEmpty);
  });
}
