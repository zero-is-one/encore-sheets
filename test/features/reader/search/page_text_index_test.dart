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
    PageTextIndex.stop();
    await Library.close();
    AppStorage.reset();
    tmp.deleteSync(recursive: true);
  });

  test(
    'incremental work waits for performance mode and skips metadata',
    () async {
      final lib = Library.shared;
      final reads = <int>[];
      Future<List<String>> read(Score s) async {
        reads.add(s.id);
        return [s.title];
      }

      PageTextIndex.start();
      await PageTextIndex.update(textOf: read);
      reads.clear();
      final score = lib.scores.first;
      lib.update(score.copyWith(title: 'Updated'));
      await PageTextIndex.update(textOf: read, reconcile: false);
      expect(reads, isEmpty);
      final reader = Object();
      PageTextIndex.performing(reader, true);
      try {
        lib.stampSections(score.id, [ScoreSection.document]);
        await PageTextIndex.update(textOf: read, reconcile: false);
        expect(reads, isEmpty);
      } finally {
        PageTextIndex.performing(reader, false);
      }
      await PageTextIndex.update(textOf: read, reconcile: false);
      expect(reads, [score.id]);
    },
  );

  test('reads a score whose PDF has just come from a restore', () async {
    Library.shared.add(
      const Score(id: 950, title: 'Late', composer: '', file: 'scores/950.pdf'),
    );
    final read = <int>[];
    Future<List<String>> textOf(Score s) async {
      read.add(s.id);
      return [s.title];
    }

    PageTextIndex.start();
    await PageTextIndex.update(textOf: textOf);
    expect(read, isNot(contains(950)));
    AppStorage.file('scores/950.pdf')
      ..createSync(recursive: true)
      ..writeAsStringSync('pdf');
    read.clear();
    ArrivingScores.arrived('scores/950.pdf');
    await PageTextIndex.update(textOf: textOf, reconcile: false);
    expect(read, [950]);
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

  test('a PDF that failed to open is tried again later', () async {
    final first = Library.shared.scores.first;
    final read = <int>[];
    var fails = true;
    Future<List<String>> textOf(Score s) async {
      read.add(s.id);
      if (fails && s.id == first.id) throw const FileSystemException('In use');
      // Without any text, like a scan.
      return s.id == first.id ? ['Lacrimosa'] : [''];
    }

    await PageTextIndex.update(textOf: textOf);
    expect(read.where((id) => id == first.id), hasLength(1));
    read.clear();
    fails = false;
    await PageTextIndex.update(textOf: textOf);
    expect(read, [first.id]);
    final hits = await Library.database!.searchPages('lacrimosa');
    expect(hits.map((h) => h.scoreId), [first.id]);
  });

  test("reads a book's pieces again when its PDF changes", () async {
    final lib = Library.shared;
    AppStorage.file('scores/950.pdf')
      ..createSync(recursive: true)
      ..writeAsStringSync('pdf');
    lib.add(const Score(id: 950, title: 'Book', file: 'scores/950.pdf'));
    final book = lib.byId(950);
    final piece = lib.addItem(book, title: 'Song', from: 0, to: 1);
    final read = <int>[];
    Future<List<String>> textOf(Score s) async {
      read.add(s.id);
      return [s.title];
    }

    PageTextIndex.start();
    await PageTextIndex.update(textOf: textOf);
    read.clear();
    lib.stampSections(book.id, [ScoreSection.document]);
    await PageTextIndex.update(textOf: textOf, reconcile: false);
    expect(read, unorderedEquals([book.id, piece.id]));

    // Also when it wasn't told (a change made by sync).
    PageTextIndex.stop();
    read.clear();
    lib.stampSections(book.id, [ScoreSection.document]);
    await PageTextIndex.update(textOf: textOf);
    expect(read, unorderedEquals([book.id, piece.id]));
  });
}
