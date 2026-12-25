import 'dart:io';
import 'dart:typed_data';

import 'package:encore_sheets/core/library/earlier_versions.dart';
import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/library/library_import.dart';
import 'package:encore_sheets/core/library/pdf_sources.dart';
import 'package:encore_sheets/core/models/score.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/features/import/cloud/cloud_drive.dart';
import 'package:encore_sheets/features/import/cloud/cloud_service.dart';
import 'package:encore_sheets/features/import/cloud/cloud_source.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_model.dart';
import 'package:encore_sheets/features/reader/marks/score_marks.dart';
import 'package:encore_sheets/features/reader/practice/practice_cues.dart';
import 'package:encore_sheets/features/reader/score_details/file/file_text.dart';
import 'package:encore_sheets/features/reader/score_details/file/replace_pdf.dart';
import 'package:encore_sheets/features/trash/earlier_version_actions.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:pdfrx/pdfrx.dart';

Future<Uint8List> _pdf(int pages, {bool words = true}) {
  final doc = pw.Document();
  for (var i = 0; i < pages; i++) {
    doc.addPage(
      pw.Page(build: (_) => words ? pw.Text('Page $i') : pw.SizedBox()),
    );
  }
  return doc.save();
}

/// A drive whose file is as [now] says.
class _Drive implements CloudDrive {
  _Drive(this.now);

  final CloudEntry? now;

  @override
  Future<CloudEntry?> latest(CloudEntry file) async => now;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late Directory tmp;

  Future<void> open() async {
    await AppStorage.flush();
    await Library.close();
    AppStorage.reset();
    ScoreInk.clearCache();
    ScoreMarks.clearCache();
    await AppStorage.init(dir: tmp);
    await Library.load();
  }

  setUpAll(pdfrxInitialize);

  setUp(() async {
    tmp = Directory.systemTemp.createTempSync('encore-replace-');
    await open();
  });

  tearDown(() async {
    await AppStorage.flush();
    await Library.close();
    AppStorage.reset();
    tmp.deleteSync(recursive: true);
  });

  Future<Score> added(int pages) async => Library.shared.importPdf(
    await _pdf(pages),
    fileName: 'minuet_scan.pdf',
    source: const PdfSource.file('minuet_scan.pdf'),
  );

  Future<NewPdf> choice(int pages) async =>
      newPdf(await _pdf(pages), const PdfSource.file('minuet_urtext.pdf'));

  Bookmark bookmark(int page) =>
      Bookmark(title: 'B$page', start: page, color: const Color(0xFFF5B841));

  test('pages are matched from where old page 1 is now', () {
    expect(matchedPages(old: 2, pages: 3, shift: 0), [0, 1, null]);
    expect(matchedPages(old: 2, pages: 3, shift: 1), [null, 0, 1]);
    expect(matchedPages(old: 3, pages: 2, shift: -1), [1, 2]);
  });

  test('a new PDF takes over, marks follow, and Undo puts it back', () async {
    final s = await added(2);
    final marks = ScoreMarks.of(s.id)
      ..bookmarks.add(bookmark(1))
      ..crops[0] = const Rect.fromLTWH(0.1, 0.1, 0.8, 0.8)
      ..changed();
    expect(hasCrops(s), isTrue);

    final before = await replaceScorePdf(s, await choice(3), shift: 1);

    expect(Library.shared.byId(s.id).pages, 3);
    expect(marks.bookmarks.single.start, 2);
    expect(marks.crops, isEmpty);
    expect(PdfSources.shared.of(s.uid)?.name, 'minuet_urtext.pdf');
    expect(PdfSources.shared.firstOf(s.uid)?.name, 'minuet_scan.pdf');
    expect(before!.source?.name, 'minuet_scan.pdf');

    await undoToEarlierVersion(before);
    expect(Library.shared.byId(s.id).pages, 2);
    expect(ScoreMarks.of(s.id).bookmarks.single.start, 1);
    expect(ScoreMarks.of(s.id).crops, isNotEmpty);
    expect(PdfSources.shared.of(s.uid), PdfSources.shared.firstOf(s.uid));
    expect(EarlierVersions.shared.all, isEmpty);
  });

  test('one that could not be written leaves no earlier version', () async {
    final s = await added(2);
    final kept = await replaceScorePdf(s, await choice(3));
    // Something is in the way of the new file.
    final path = AppStorage.file(Library.shared.byId(s.id).file!).path;
    final block = Directory('$path.new.tmp')..createSync();
    for (var i = 0; i < EarlierVersions.maxPerScore; i++) {
      await expectLater(
        replaceScorePdf(s, await choice(1)),
        throwsA(isA<FileSystemException>()),
      );
    }
    EarlierVersions.shared.trim();
    expect(EarlierVersions.shared.all, [kept]);
    block.deleteSync();
    expect(Library.shared.byId(s.id).pages, 3);
  });

  for (final shift in [0, 1]) {
    test("a new PDF, moved by $shift, drops its pieces' crops too", () async {
      final s = await added(2);
      final marks = ScoreMarks.of(s.id)
        ..bookmarks.add(bookmark(1)..ownItem = true)
        ..changed();
      final id = Library.shared.scoreByUid(marks.bookmarks.single.item)!.id;
      const crop = Rect.fromLTWH(0.1, 0.1, 0.8, 0.8);
      expect(hasCrops(s), isFalse);
      ScoreMarks.of(id)
        ..crops[0] = crop
        ..angles[0] = 2
        ..zones[0] = [crop]
        ..changed();
      expect(hasCrops(s), isTrue);

      final before = await replaceScorePdf(s, await choice(3), shift: shift);
      expect(Library.shared.byId(id).from, 1 + shift);
      expect(hasCrops(s), isFalse);
      expect(ScoreMarks.of(id).zones, isEmpty);

      await undoToEarlierVersion(before!);
      expect(Library.shared.byId(id).from, 1);
      final back = ScoreMarks.of(id);
      expect(back.crops, {0: crop});
      expect(back.angles, {0: 2.0});
      expect(back.zones, {
        0: [crop],
      });
    });
  }

  test('pages put back are looked at for systems again', () async {
    final s = await added(2);
    final marks = ScoreMarks.of(s.id)
      ..bookmarks.add(bookmark(0)..ownItem = true)
      ..changed();
    final item = Library.shared.scoreByUid(marks.bookmarks.single.item)!;
    final piece = ScoreMarks.of(item.id);
    final before = await replaceScorePdf(s, await choice(2));
    final blank = await PdfDocument.openData(await _pdf(1, words: false));
    addTearDown(blank.dispose);
    for (final m in [marks, piece]) {
      await m.detectZones(blank);
      // No systems there: not looked at again.
      await m.detectZones(blank);
      expect(m.findingZones, isFalse);
    }

    await undoToEarlierVersion(before!);
    for (final (name, m) in [('book', marks), ('piece', piece)]) {
      final search = m.detectZones(blank);
      expect(m.findingZones, isTrue, reason: name);
      await search;
    }
  });

  test('a piece that stays put is told, and its pages looked at', () async {
    final s = await added(2);
    final marks = ScoreMarks.of(s.id)
      ..bookmarks.add(bookmark(0)..ownItem = true)
      ..changed();
    final item = Library.shared.scoreByUid(marks.bookmarks.single.item)!;
    final piece = ScoreMarks.of(item.id)..crops[0] = Rect.zero;
    final blank = await PdfDocument.openData(await _pdf(1, words: false));
    addTearDown(blank.dispose);
    await piece.detectZones(blank);
    // No systems there: not looked at again.
    await piece.detectZones(blank);
    expect(piece.findingZones, isFalse);
    var told = 0;
    piece.addListener(() => told++);

    await replaceScorePdf(s, await choice(2));
    expect(piece.crops, isEmpty);
    expect(told, greaterThan(0));
    expect(
      AppStorage.read('marks/${item.id}')?['crops'],
      anyOf(isNull, isEmpty),
    );
    final search = piece.detectZones(blank);
    expect(piece.findingZones, isTrue);
    await search;
  });

  test('says how many marked pages a shorter PDF leaves out', () async {
    final s = await added(3);
    ScoreMarks.of(s.id)
      ..bookmarks.addAll([bookmark(0), bookmark(2)])
      ..changed();
    int lost(int shift) =>
        markedPagesLost(s, matchedPages(old: 3, pages: 2, shift: shift));
    expect(lost(0), 1);
    expect(lost(-1), 1);
    expect(lost(-2), 1);
    expect(lost(2), 2);
    // A practice note on a page counts too, and a deleted layer's ink not.
    ScoreMarks.of(s.id)
      ..notes.add(PracticeNote(text: 'Slow', page: 1))
      ..changed();
    expect(lost(2), 3);
  });

  test('counts the ink a piece in the Trash loses, and only that', () async {
    // The piece shows pages 2 and 3, with ink on its second.
    for (final (pages, lost) in [(3, 0), (2, 1), (1, 0)]) {
      final s = await added(3);
      final marks = ScoreMarks.of(s.id)
        ..bookmarks.add(
          Bookmark(
            title: 'Trio',
            start: 1,
            end: 2,
            color: const Color(0xFFF5B841),
            ownItem: true,
          ),
        )
        ..changed();
      final piece = Library.shared.scoreByUid(marks.bookmarks.single.item)!.id;
      ScoreInk.of(piece).add(
        1,
        const InkItem(
          kind: InkKind.pen,
          layer: 0,
          color: Color(0xFF111111),
          width: 2,
          points: [Offset(0.1, 0.1), Offset(0.2, 0.2)],
        ),
      );
      marks
        ..bookmarks.clear()
        ..changed();
      expect(Library.shared.isTrashed(piece), isTrue);
      expect(hasCrops(s), isFalse);
      ScoreMarks.of(piece)
        ..crops[0] = const Rect.fromLTWH(0.1, 0.1, 0.8, 0.8)
        ..changed();
      expect(hasCrops(s), isTrue);
      File(Library.pathOf(s)!).deleteSync();
      Library.invalidateFiles();

      expect(
        markedPagesLost(s, matchedPages(old: 3, pages: pages, shift: 0)),
        lost,
        reason: '$pages pages',
      );
      expect(await replaceScorePdf(s, await choice(pages)), isNull);
      expect(
        ScoreInk.of(piece).on(1),
        hasLength(1 - lost),
        reason: '$pages pages',
      );
    }
  });

  test('counts the ink lost on pages a piece no longer shows', () async {
    // The ink is on the book's page [ink] (0-based), which the piece showed
    // before it was cut down to pages 2 and 3.
    for (final (ink, pages, shift, lost) in [
      (3, 4, 1, 1),
      (3, 4, 0, 0),
      (3, 3, 0, 1),
      (0, 4, -1, 1),
      (0, 5, 1, 0),
      // Too short to have a page for it: left where it was.
      (0, 3, -1, 0),
      // The piece loses its pages: it goes to the Trash with all its ink.
      (3, 2, 2, 0),
    ]) {
      for (final trashed in [false, true]) {
        final reason = 'page $ink, $pages by $shift, in the Trash: $trashed';
        final s = await added(4);
        final marks = ScoreMarks.of(s.id)
          ..bookmarks.add(
            Bookmark(
              title: 'Trio',
              start: 0,
              end: 3,
              color: const Color(0xFFF5B841),
              ownItem: true,
            ),
          )
          ..changed();
        final uid = marks.bookmarks.single.item;
        final piece = ScoreInk.of(Library.shared.scoreByUid(uid)!.id)
          ..add(
            ink,
            const InkItem(
              kind: InkKind.pen,
              layer: 0,
              color: Color(0xFF111111),
              width: 2,
              points: [Offset(0.1, 0.1), Offset(0.2, 0.2)],
            ),
          );
        marks.bookmarks.single
          ..start = 1
          ..end = 2;
        marks.changed();
        if (trashed) {
          marks
            ..bookmarks.clear()
            ..changed();
        }
        int left() => piece.pages.values.expand((items) => items).length;
        expect(left(), 1, reason: reason);
        File(Library.pathOf(s)!).deleteSync();
        Library.invalidateFiles();

        final order = matchedPages(old: 4, pages: pages, shift: shift);
        // Its bookmark, if that goes, is lost with its first page.
        final bookmarks = marks.bookmarks.length;
        final count = markedPagesLost(s, order);
        expect(
          await replaceScorePdf(s, await choice(pages), shift: shift),
          isNull,
        );
        expect(left(), 1 - lost, reason: reason);
        expect(
          count,
          lost + bookmarks - marks.bookmarks.length,
          reason: reason,
        );
      }
    }
  });

  test('counts what else is set for a page, but not a kept bookmark', () async {
    final s = await added(4);
    ScoreMarks.of(s.id)
      ..bookmarks.add(bookmark(0)..end = 1)
      ..splits[0] = 0.3
      ..noStops.add(2)
      ..changed();
    AppStorage.write('practice/${s.id}', <String, Object?>{});
    PracticeCues.restore(s.id, {
      'take:a.m4a': [
        {'page': 4, 'ms': 1000},
      ],
    });
    int lost(int pages, int shift) =>
        markedPagesLost(s, matchedPages(old: 4, pages: pages, shift: shift));
    expect(lost(4, 0), 0);
    expect(lost(3, 0), 1);
    expect(lost(2, 0), 2);
    expect(lost(3, -1), 1);
    // The bookmark goes too, from the page with the split.
    expect(lost(2, -2), 1);
  });

  test('a PDF that went missing can be replaced', () async {
    final s = await added(1);
    File(Library.pathOf(s)!).deleteSync();
    Library.invalidateFiles();
    expect(Library.isMissing(s), isTrue);
    expect(await replaceScorePdf(s, await choice(2)), isNull);
    expect(Library.isMissing(s), isFalse);
    expect(Library.shared.byId(s.id).pages, 2);
  });

  test('a file that is no PDF is refused', () async {
    await expectLater(
      newPdf(Uint8List.fromList([1, 2, 3]), const PdfSource.file('x.pdf')),
      throwsA(isA<UnreadablePdf>()),
    );
  });

  test('where a PDF came from is kept, and goes with the score', () async {
    final s = await added(1);
    await replaceScorePdf(s, await choice(1));
    await open();
    expect(PdfSources.shared.of(s.uid)?.name, 'minuet_urtext.pdf');
    expect(PdfSources.shared.firstOf(s.uid)?.name, 'minuet_scan.pdf');
    expect(EarlierVersions.shared.all.single.source?.name, 'minuet_scan.pdf');
    PdfSources.shared.renameUid(s.uid, 'other');
    expect(PdfSources.shared.of(s.uid), isNull);
    expect(PdfSources.shared.of('other')?.name, 'minuet_urtext.pdf');
  });

  test('tells a PDF with words from one of pictures', () async {
    final s = await added(1);
    final facts = await readPdfFacts(s);
    expect(facts.searchable, isTrue);
    expect(facts.bytes, File(Library.pathOf(s)!).lengthSync());
    final scan = await Library.shared.importPdf(
      await _pdf(1, words: false),
      fileName: 'scan.pdf',
    );
    expect((await readPdfFacts(scan)).searchable, isFalse);
  });

  test('a cloud file is newer when it changed since', () async {
    const account = CloudAccount(
      service: CloudService.dropbox,
      name: 'me',
      id: 'a',
    );
    final then = DateTime.utc(2026, 12);
    CloudEntry file(DateTime? modified, int size) => CloudEntry(
      id: '/Lessons/a.pdf',
      name: 'a.pdf',
      size: size,
      modified: modified,
    );
    Future<CloudCheck> check(CloudEntry had, CloudEntry? now) => checkCloudCopy(
      account,
      cloudSource(account, had, folder: 'Lessons'),
      drive: _Drive(now),
    );

    expect(await check(file(then, 5), file(then, 5)), isA<CloudUpToDate>());
    expect(
      await check(file(then, 5), file(then.add(const Duration(days: 1)), 5)),
      isA<CloudNewer>(),
    );
    expect(await check(file(null, 5), file(null, 6)), isA<CloudNewer>());
    expect(await check(file(then, 5), null), isA<CloudGone>());
    // Only a PDF is the score's own file.
    const song = CloudEntry(id: '/a.cho', name: 'a.cho');
    expect(cloudSource(account, song).file, isEmpty);
  });
}
