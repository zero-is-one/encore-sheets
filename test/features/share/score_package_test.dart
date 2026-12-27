import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/library/library_import.dart';
import 'package:encore_sheets/core/models/setlist.dart';
import 'package:encore_sheets/core/models/setlist_note.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/features/import/import_options.dart';
import 'package:encore_sheets/features/import/job/import_job.dart';
import 'package:encore_sheets/features/import/job/import_report.dart';
import 'package:encore_sheets/features/import/job/import_units.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_model.dart';
import 'package:encore_sheets/features/reader/marks/button_score.dart';
import 'package:encore_sheets/features/reader/marks/score_marks.dart';
import 'package:encore_sheets/features/share/score_package.dart';
import 'package:encore_sheets/features/share/share_score_pdfs.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/painting.dart' show Color;
import 'package:flutter_test/flutter_test.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../helpers/full_disk.dart';

void main() {
  late Directory tmp;
  late Uint8List pdf;

  setUpAll(() async {
    await pdfrxInitialize();
    pdf = File('assets/test_scores/minuet_in_g.pdf').readAsBytesSync();
  });

  setUp(() async {
    tmp = Directory.systemTemp.createTempSync('encore-package-');
    await AppStorage.init(dir: tmp);
    await Library.load();
  });

  tearDown(() async {
    await AppStorage.flush();
    await Library.close();
    AppStorage.reset();
    ScoreInk.clearCache();
    ScoreMarks.clearCache();
    tmp.deleteSync(recursive: true);
  });

  test('overlapping imports keep separate files and library entries', () async {
    final lib = Library.shared;
    final inputs = [
      pdf,
      Uint8List.fromList([...pdf, 10]),
    ];
    final scores = await Future.wait([
      for (final (i, bytes) in inputs.indexed)
        lib.importPdf(bytes, fileName: 'piece$i.pdf', pages: 1),
    ]);
    expect(scores.first.id, isNot(scores.last.id));
    for (final (i, score) in scores.indexed) {
      expect(lib.byId(score.id).title, 'piece$i');
      expect(await scorePdfBytes(score), inputs[i]);
    }
  });

  test('a PDF that doesn’t fit leaves nothing behind', () async {
    final lib = Library.shared;
    await expectLater(
      onFullDisk(() => lib.importPdf(pdf, fileName: 'big.pdf', pages: 1)),
      throwsA(isA<FileSystemException>()),
    );
    expect(lib.scores, isEmpty);
    expect(Directory(AppStorage.file('scores').path).listSync(), isEmpty);
  });

  test('a package that fails part way adds nothing', () async {
    final lib = Library.shared;
    final a = await lib.importPdf(pdf, fileName: 'A.pdf', pages: 1);
    final b = await lib.importPdf(pdf, fileName: 'B.pdf', pages: 1);
    final archive = ZipDecoder().decodeBytes(
      await setlistPackage(
        Setlist(id: 'x', name: 'S', meta: '', scoreIds: [a.id, b.id]),
      ),
    );
    // The second score's PDF is fine, its ink isn't.
    archive.addFile(ArchiveFile('scores/1/ink.json', 3, [1, 2, 3]));
    final broken = Uint8List.fromList(ZipEncoder().encode(archive));
    await expectLater(importPackage(broken), throwsFormatException);
    expect({for (final s in lib.scores) s.id}, {a.id, b.id});
    expect(lib.trash, isEmpty);
    expect(lib.setlists, isEmpty);
    expect(Directory(AppStorage.file('scores').path).listSync(), hasLength(2));
  });

  test('a damaged package is unreadable, and adds nothing', () async {
    final lib = Library.shared;
    final a = await lib.importPdf(pdf, fileName: 'A.pdf', pages: 1);
    final list = Setlist(id: 'x', name: 'S', meta: '', scoreIds: [a.id]);
    final good = await setlistPackage(list);
    Uint8List change(void Function(Archive a) f) {
      final archive = ZipDecoder().decodeBytes(good);
      f(archive);
      return Uint8List.fromList(ZipEncoder().encode(archive));
    }

    final changed = Uint8List.fromList(
      ZipEncoder().encode(ZipDecoder().decodeBytes(good), level: 0),
    );
    changed[String.fromCharCodes(changed).indexOf('%PDF') + 5000] ^= 1;
    const page = '<html>Not found</html>';
    for (final (bytes, why) in [
      (Uint8List.fromList(page.codeUnits), 'a web page'),
      (Uint8List.sublistView(good, 0, good.length ~/ 2), 'half downloaded'),
      (
        change((a) => a.removeFile(a.findFile('scores/0/score.pdf')!)),
        'no PDF',
      ),
      (
        change((a) => a.add(ArchiveFile.string('scores/0/score.pdf', page))),
        'no real PDF',
      ),
      (changed, 'a changed byte'),
    ]) {
      final report = await ImportJob([
        ImportUnit(ImportKind.package, [
          XFile.fromData(bytes, name: 's.encoresetlist'),
        ], name: 's.encoresetlist'),
      ], const ImportOptions()).run();
      expect(
        report.outcomes.single.problem,
        ImportProblem.unreadable,
        reason: why,
      );
      expect({for (final s in lib.scores) s.id}, {a.id}, reason: why);
      expect(lib.setlists, isEmpty, reason: why);
    }

    // One without scores is nothing to refuse.
    await importPackage(
      await setlistPackage(
        const Setlist(id: 'x', name: 'Empty', meta: '', scoreIds: []),
      ),
    );
    expect(lib.setlists.single.name, 'Empty');
  });

  test('a setlist with a score missing from its file isn’t made shorter, but '
      'one gone before it was shared is', () async {
    final lib = Library.shared;
    final ids = [
      for (final title in ['A', 'Gone', 'B', 'C'])
        (await lib.importPdf(pdf, fileName: '$title.pdf', pages: 1)).id,
    ];
    lib
      ..trashScores([ids[1]])
      ..eraseFromTrash(ids[1]);
    final good = await setlistPackage(
      Setlist(id: 'x', name: 'S', meta: '', scoreIds: [...ids, ids.first]),
    );
    Uint8List without(String start, {bool old = false}) {
      final archive = ZipDecoder().decodeBytes(good);
      for (final f in [...archive.files]) {
        if (start.isNotEmpty && f.name.startsWith(start)) archive.removeFile(f);
      }
      if (old) {
        // Older versions don't say which scores are in it.
        final info = jsonDecode(
          utf8.decode(archive.findFile('package.json')!.content),
        ) as Map..remove('scores');
        archive.add(ArchiveFile.string('package.json', jsonEncode(info)));
      }
      return Uint8List.fromList(ZipEncoder().encode(archive));
    }

    for (final (start, old) in [
      ('scores/1/score.pdf', false),
      ('scores/1/score.pdf', true),
      ('scores/1/score.json', true),
      ('scores/0/', true),
      ('scores/1/', true),
      ('scores/2/', false),
    ]) {
      await expectLater(
        importPackage(without(start, old: old)),
        throwsFormatException,
        reason: start,
      );
      expect(lib.scores, hasLength(3), reason: start);
      expect(lib.setlists, isEmpty, reason: start);
    }

    for (final old in [false, true]) {
      final [a, b, c] = await importPackage(without('', old: old));
      expect(lib.setlists.last.scoreIds, [a.id, b.id, c.id, a.id]);
    }
  });

  test('a package import cancelled part way adds nothing', () async {
    final lib = Library.shared;
    final a = await lib.importPdf(pdf, fileName: 'A.pdf', pages: 1);
    final b = await lib.importPdf(pdf, fileName: 'B.pdf', pages: 1);
    final bytes = await setlistPackage(
      Setlist(id: 'x', name: 'S', meta: '', scoreIds: [a.id, b.id]),
    );
    // While the file is read, after its first score, and after its last.
    for (final scores in [2, 3, 4]) {
      final job = ImportJob([
        ImportUnit(ImportKind.package, [
          XFile.fromData(bytes, name: 's.encoresetlist'),
        ], name: 's.encoresetlist'),
      ], const ImportOptions());
      void stop() {
        if (lib.scores.length >= scores) job.cancel();
      }

      lib.addListener(stop);
      final running = job.run();
      stop();
      final report = await running;
      lib.removeListener(stop);
      expect(report.cancelled, isTrue);
      expect(report.outcomes, isEmpty);
      expect({for (final s in lib.scores) s.id}, {a.id, b.id});
      expect(lib.trash, isEmpty);
      expect(lib.setlists, isEmpty);
    }
  });

  test('packages preserve repeats and named empty slots', () async {
    final lib = Library.shared;
    final score = await lib.importPdf(pdf, fileName: 'piece.pdf');
    final list = Setlist(
      id: 'new',
      name: 'Concert',
      meta: '',
      scoreIds: [score.id, score.id],
      placeholders: const [
        (index: 1, note: 'Solo'),
        (index: 3, note: 'Encore'),
      ],
    );
    final bytes = await setlistPackage(list);
    final archive = ZipDecoder().decodeBytes(bytes);
    expect(archive.files.where((f) => f.name.endsWith('.pdf')), hasLength(1));

    // Also exercise the old format with one directory per occurrence.
    for (final f in archive.files.toList()) {
      if (f.name.startsWith('scores/0/')) {
        archive.addFile(
          ArchiveFile(f.name.replaceFirst('0/', '1/'), f.size, f.content),
        );
      }
    }
    final legacy = Uint8List.fromList(ZipEncoder().encode(archive));
    for (final package in [bytes, legacy]) {
      final added = await importPackage(package);
      final id = added.single.id;
      final saved = lib.setlists.singleWhere((l) => l.scoreIds.contains(id));
      expect(saved.scoreIds, [id, id]);
      expect(saved.placeholders, list.placeholders);
    }
  });

  test('a setlist is shared without its scores in the Trash', () async {
    final lib = Library.shared;
    final a = await lib.importPdf(pdf, fileName: 'a.pdf');
    final b = await lib.importPdf(pdf, fileName: 'b.pdf');
    final list = lib.saveSetlist(
      Setlist(id: 'new', name: 'Gig', meta: '', scoreIds: [b.id, a.id]),
    );
    lib.trashScores([b.id]);
    final added = await importPackage(await setlistPackage(list));
    expect(added.single.title, 'a');
    final got = lib.setlists.singleWhere((l) => l.id != list.id);
    expect(got.scoreIds, [added.single.id]);
  });

  test('a duplicate keeps its categories', () async {
    final lib = Library.shared;
    final s = await lib.importPdf(pdf, fileName: 'Minuet.pdf', pages: 1);
    lib.update(
      s.copyWith(
        categories: {
          'inst': ['Piano'],
        },
      ),
    );
    final copy = await duplicateScore(lib.byId(s.id), title: 'Minuet copy');
    expect(lib.byId(copy.id).categories, {
      'inst': ['Piano'],
    });
  });

  test('a shared setlist lands in the open library, not played yet', () async {
    final lib = Library.shared;
    final score = await lib.importPdf(pdf, fileName: 'piece.pdf');
    final bytes = await setlistPackage(
      Setlist(
        id: 'x',
        name: 'Shared',
        meta: '',
        scoreIds: [score.id],
        library: 'senders-library',
        playedAt: DateTime(2026),
      ),
    );
    lib.addLibrary('Band');
    await importPackage(bytes);
    final got = lib.visibleSetlists.single;
    expect(got.name, 'Shared');
    expect(got.playedAt, isNull);
  });

  test('bookmarks counted while a setlist opens are not lost', () async {
    final lib = Library.shared;
    final ids = <int>[];
    for (final title in ['A', 'B', 'C']) {
      final s = await lib.importPdf(pdf, fileName: '$title.pdf', pages: 1);
      ScoreMarks.of(s.id)
        ..bookmarks.add(
          Bookmark(
            title: 'Coda',
            start: 0,
            end: 0,
            color: const Color(0xFFFFB020),
          ),
        )
        ..changed();
      ids.add(s.id);
    }
    final bytes = await setlistPackage(
      Setlist(id: 'x', name: 'S', meta: '', scoreIds: ids),
    );
    void count() {
      for (final s in lib.scores) {
        ScoreMarks.of(s.id).bookmarks.length;
      }
    }

    lib.addListener(count);
    final added = await importPackage(bytes);
    lib.removeListener(count);
    expect(added, hasLength(3));
    for (final s in added) {
      ScoreMarks.of(s.id).changed();
      ScoreMarks.forget(s.id);
      expect(ScoreMarks.of(s.id).bookmarks.map((b) => b.title), ['Coda']);
    }
  });

  test('a button still opens its score once shared', () async {
    final a = await Library.shared.importPdf(pdf, fileName: 'A.pdf');
    final b = await Library.shared.importPdf(pdf, fileName: 'B.pdf');
    ScoreMarks.of(a.id)
      ..buttons.add(
        PageButton(
          page: 0,
          at: const Offset(0.5, 0.5),
          label: 'Next',
          action: ButtonAction.openScore,
          value: formatScoreAt(b.uid, 2),
        ),
      )
      ..changed();
    final bytes = await setlistPackage(
      Setlist(id: 'x', name: 'S', meta: '', scoreIds: [a.id, b.id]),
    );

    final added = await importPackage(bytes);
    final at = parseScoreAt(ScoreMarks.of(added.first.id).buttons.single.value);
    expect(scoreNamed(at)!.id, added.last.id);
    expect(at!.page, 2);
  });

  test("a copied book's pieces go in its libraries, deleted ones stay "
      'deleted', () async {
    final lib = Library.shared;
    final book = await lib.importPdf(pdf, fileName: 'book.pdf');
    final band = lib.addLibrary('Band');
    lib
      ..setScoresInLibrary([book.id], band.uid, on: true)
      ..addLibrary('Choir');
    final marks = ScoreMarks.of(book.id);
    for (final title in ['Gone', 'Here']) {
      marks.bookmarks.add(
        Bookmark(
          title: title,
          start: 0,
          color: const Color(0xFFFFFFFF),
          ownItem: true,
        ),
      );
    }
    marks.changed();
    lib.trashScores([lib.scoreByUid(marks.bookmarks.first.item)!.id]);

    final source = lib.byId(book.id);
    final copy = await duplicateScore(source, title: 'Copy');
    final pieces = lib.itemsOf(copy);
    expect([for (final p in pieces) p.title], ['Here']);
    expect(pieces.single.libraries, source.libraries);
    expect(lib.byId(copy.id).libraries, source.libraries);
  });

  test("a setlist is sent with its program notes, not the player's own "
      'notes', () async {
    final lib = Library.shared;
    final a = await lib.importPdf(pdf, fileName: 'A.pdf', pages: 1);
    final l = Setlist(
      id: 'x',
      name: 'S',
      meta: '',
      scoreIds: [a.id],
      notes: 'Doors at 7',
      stickies: const [SetlistNote(id: 1, text: 'Own')],
    );
    await importPackage(await setlistPackage(l));
    expect(lib.setlists.single.notes, 'Doors at 7');
    expect(lib.setlists.single.stickies, isEmpty);
  });
}
