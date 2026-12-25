import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:encore_sheets/core/library/earlier_versions.dart';
import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/library/library_import.dart';
import 'package:encore_sheets/core/library/pdf_pages.dart';
import 'package:encore_sheets/core/library/pdf_sources.dart';
import 'package:encore_sheets/core/models/score.dart';
import 'package:encore_sheets/core/models/setlist.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/core/widgets/score_document.dart';
import 'package:encore_sheets/features/pages/page_editor_actions.dart';
import 'package:encore_sheets/features/pages/page_editor_model.dart';
import 'package:encore_sheets/features/reader/annotation/annotation_session.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_model.dart';
import 'package:encore_sheets/features/reader/annotation/ink/text_edit.dart';
import 'package:encore_sheets/features/reader/annotation/layers/score_layers.dart';
import 'package:encore_sheets/features/reader/find/score_search.dart';
import 'package:encore_sheets/features/reader/marks/button_score.dart';
import 'package:encore_sheets/features/reader/marks/page_analysis.dart';
import 'package:encore_sheets/features/reader/marks/score_marks.dart';
import 'package:encore_sheets/features/reader/score_details/file/replace_pdf.dart';
import 'package:encore_sheets/features/reader/setlist/setlist_pieces.dart';
import 'package:encore_sheets/features/trash/earlier_version_actions.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdfrx/pdfrx.dart';

/// Page edits of a book, for the pieces made from its bookmarks.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tmp;
  late Uint8List pdf;
  late Score book;
  late Score piece;

  Library lib() => Library.shared;
  List<PagePick> own(List<int> pages, {int turned = 0}) => [
    for (final p in pages)
      (source: 'self', page: p, quarterTurns: p == turned ? 1 : 0),
  ];

  setUpAll(() async {
    await pdfrxInitialize();
    pdf = File('assets/test_scores/minuet_in_g.pdf').readAsBytesSync();
  });

  /// A book of six pages, with a piece on its pages 3 to 5: a stroke and a
  /// button on the piece's first page, another stroke on its last.
  setUp(() async {
    tmp = Directory.systemTemp.createTempSync('encore-pieces-');
    SharedLayers.reset();
    await AppStorage.init(dir: tmp);
    await Library.load();
    final s = await lib().importPdf(pdf, fileName: 'Book.pdf');
    await rewritePages(s, own([1, 2, 3, 4, 1, 2]));
    EarlierVersions.shared.clear();
    final b = Bookmark(
      title: 'Piece',
      start: 2,
      end: 4,
      color: const Color(0xFFFFFFFF),
      ownItem: true,
    );
    ScoreMarks.of(s.id)
      ..bookmarks.add(b)
      ..changed();
    book = lib().byId(s.id);
    piece = lib().scoreByUid(b.item)!;
    InkItem stroke(double x) => InkItem(
      layer: 0,
      kind: InkKind.pen,
      color: const Color(0xFF000000),
      width: 1,
      points: [Offset(x, 0.1), Offset(x, 0.2)],
    );
    ScoreInk.of(piece.id)
      ..add(0, stroke(0.1))
      ..add(2, stroke(0.3));
    ScoreMarks.of(piece.id)
      ..buttons.add(
        PageButton(
          page: 0,
          at: const Offset(0.5, 0.2),
          label: 'Tempo',
          action: ButtonAction.tempo,
          value: '90',
        ),
      )
      ..changed();
  });

  tearDown(() async {
    await AppStorage.flush();
    await Library.close();
    AppStorage.reset();
    await EarlierVersions.shared.load();
    SharedLayers.reset();
    ScoreInk.clearCache();
    ScoreMarks.clearCache();
    try {
      tmp.deleteSync(recursive: true);
    } on FileSystemException {
      // A PDF still open: the system clears it.
    }
  });

  (int, int) range() {
    final p = lib().byId(piece.id);
    return (p.from, p.to);
  }

  /// The pages of the piece with the first stroke, and with the second.
  (int?, int?) inked() {
    int? on(double x) =>
        ScoreInk.of(piece.id).pages.entries
            .where((e) => e.value.any((i) => i.points.first.dx == x))
            .firstOrNull
            ?.key;
    return (on(0.1), on(0.3));
  }

  int button() => ScoreMarks.of(piece.id).buttons.single.page;

  void asItWas() {
    expect(lib().isTrashed(piece.id), isFalse);
    expect(range(), (2, 4));
    expect(inked(), (0, 2));
    expect(button(), 0);
    expect(ScoreMarks.of(piece.id).buttons.single.at, const Offset(0.5, 0.2));
  }

  test("other scores' buttons follow the page they open, and go back with "
      'Undo', () async {
    final other = await lib().importPdf(pdf, fileName: 'Other.pdf');
    PageButton open(Score s, int page) => PageButton(
      page: 0,
      at: Offset(0.1 * page, 0.5),
      label: s.title,
      action: ButtonAction.openScore,
      value: formatScoreAt(s.uid, page),
    );
    ScoreMarks.of(other.id)
      ..buttons.addAll([open(book, 1), open(book, 5), open(piece, 2)])
      ..changed();
    ScoreMarks.of(book.id)
      ..buttons.add(open(book, 5))
      ..changed();
    await AppStorage.flush();
    ScoreMarks.clearCache();
    List<int> pages(Score s) => [
      for (final b in ScoreMarks.of(s.id).buttons) parseScoreAt(b.value)!.page,
    ];

    // Page 2 goes, page 6 to the front, the piece's pages swapped round.
    final before = await rewritePages(book, own([6, 1, 5, 4, 3]));
    // The deleted page's button stays put.
    expect(pages(other), [1, 0, 0]);
    expect(pages(book), [0]);
    await undoToEarlierVersion(before);
    expect(pages(other), [1, 5, 2]);
    expect(pages(book), [5]);

    // The piece starts a page later: its first page is still that.
    ScoreMarks.of(other.id)
      ..buttons.add(open(piece, 0))
      ..changed();
    final marks = ScoreMarks.of(book.id);
    marks.bookmarks.single.start = 3;
    marks.changed();
    expect(pages(other), [1, 5, 1, 0]);
  });

  test("a book's buttons that open its piece go back with Undo", () async {
    ScoreMarks.of(book.id)
      ..buttons.addAll([
        for (final page in [0, 1, 2])
          PageButton(
            page: 0,
            at: Offset(0.2 * page, 0.5),
            label: 'Piece',
            action: ButtonAction.openScore,
            value: formatScoreAt(piece.uid, page),
          ),
        PageButton(
          page: 0,
          at: const Offset(0.5, 0.8),
          label: 'Tempo',
          action: ButtonAction.tempo,
          value: '90',
        ),
      ])
      ..changed();
    List<String> values() => [
      for (final b in ScoreMarks.of(book.id).buttons) b.value,
    ];
    final was = values();
    // A page added before the piece, then one deleted.
    for (final pages in [
      [1, 1, 2, 3, 4, 5, 6],
      [2, 3, 4, 5, 6],
    ]) {
      await undoToEarlierVersion(await rewritePages(book, own(pages)));
      expect(values(), was);
      asItWas();
    }
  });

  test(
    "a piece's markings follow its pages, and Undo puts them back",
    () async {
      // Its middle page deleted.
      var before = await rewritePages(book, own([1, 2, 3, 5, 6]));
      expect((range(), inked(), button()), ((2, 3), (0, 1), 0));
      await undoToEarlierVersion(before);
      asItWas();

      // Its first and middle pages swapped: it keeps all three.
      before = await rewritePages(book, own([1, 2, 4, 3, 5, 6]));
      expect((range(), inked(), button()), ((2, 4), (1, 2), 1));
      await undoToEarlierVersion(before);
      asItWas();

      // A page before it: only its place in the book changes.
      before = await rewritePages(book, own([1, 1, 2, 3, 4, 5, 6]));
      expect((range(), inked(), button()), ((3, 5), (0, 2), 0));
      await undoToEarlierVersion(before);
      asItWas();
    },
  );

  test('a note being typed goes with its page', () async {
    for (final (score, page) in [(book, 5), (piece, 2)]) {
      final ink = ScoreInk.of(score.id);
      final session = AnnotationSession()..ink = ink;
      session.startText(
        TextEdit.create(
          ink,
          page,
          InkItem(
            layer: ink.activeLayer.id,
            kind: InkKind.text,
            color: const Color(0xFF000000),
            width: 14,
            points: const [Offset(0.5, 0.5)],
          ),
        ),
      );
      session.textEdit!.controller.text = 'Slower';
      final before = await rewritePages(book, own([6, 5, 1, 2, 3, 4]));
      expect(session.textEdit, isNull);
      final notes = [
        for (final s in [book, piece])
          for (final MapEntry(key: p, value: items) in ScoreInk.of(
            s.id,
          ).pages.entries)
            for (final i in items)
              if (i.kind == InkKind.text) (s.id, lib().byId(s.id).from + p),
      ];
      expect(notes, [(score.id, score == book ? 0 : 1)]);
      // And what Undo puts back has it.
      await undoToEarlierVersion(before);
      expect(ScoreInk.of(score.id).on(page).last.text, 'Slower');
      ScoreInk.of(score.id).setPage(page, const []);
      session.dispose();
    }
  });

  test('ink chosen on a piece is let go as its book is rearranged', () async {
    final session = AnnotationSession()
      ..ink = ScoreInk.of(piece.id)
      ..inkPage = 0
      ..inkSelection = {0};
    addTearDown(session.dispose);
    await rewritePages(book, own([1, 2, 5, 4, 3, 6]));
    session.deleteInkSelection();
    expect(inked(), (2, 0));
  });

  test('an earlier version put back ends the marking up', () async {
    final before = await rewritePages(book, own([1, 2, 3, 5, 4, 6]));
    final ink = ScoreInk.of(piece.id);
    final session = AnnotationSession()..ink = ink;
    addTearDown(session.dispose);
    ink.add(
      1,
      InkItem(
        layer: ink.activeLayer.id,
        kind: InkKind.text,
        color: const Color(0xFF000000),
        width: 14,
        points: const [Offset(0.5, 0.5)],
        text: 'Slower',
      ),
    );
    session
      ..inkPage = 1
      ..inkSelection = {0}
      ..textEdit = TextEdit.open(ink, 1, ink.on(1).last);
    await restoreEarlierVersion(before);
    expect(session.textEdit, isNull);
    expect(session.inkSelection, isEmpty);
    asItWas();
  });

  test('a detail edited while the PDF is rewritten stays', () async {
    final edit = rewritePages(book, own([1, 2, 3]));
    lib().update(lib().byId(book.id).copyWith(composer: 'Petzold'));
    await edit;
    expect(lib().byId(book.id).composer, 'Petzold');
    expect(lib().byId(book.id).pages, 3);
  });

  test('pages picked from a PDF that is replaced meanwhile are not '
      'written', () async {
    final ink = ScoreInk.of(piece.id).on(0).length;
    final kept = EarlierVersions.shared.all.length;
    final edit = rewritePages(book, own([6, 5]));
    // As a sync does it.
    AppStorage.file(book.file!).writeAsBytesSync(pdf);
    Library.bumpRevision(book.id);
    await expectLater(edit, throwsA(isA<PagesChanged>()));
    expect(AppStorage.file(book.file!).readAsBytesSync(), pdf);
    expect(lib().byId(piece.id).from, 2);
    expect(ScoreInk.of(piece.id).on(0), hasLength(ink));
    expect(EarlierVersions.shared.all, hasLength(kept));
  });

  test('nor are they when it changes, or the score is deleted, as the '
      'version before is kept', () async {
    final versions = EarlierVersions.shared;
    final before = AppStorage.file(book.file!).readAsBytesSync();
    Future<void> refused(void Function() change, Matcher why) async {
      void once() {
        versions.removeListener(once);
        scheduleMicrotask(change);
      }

      versions.addListener(once);
      await expectLater(rewritePages(book, own([1, 2])), throwsA(why));
      expect(versions.all, isEmpty);
      expect(lib().tryById(book.id)!.pages, 6);
      expect(ScoreInk.of(piece.id).on(0), hasLength(1));
    }

    await refused(() => lib().trashScores([book.id]), isStateError);
    expect(AppStorage.file(book.file!).readAsBytesSync(), before);
    lib().recover(book.id);
    await refused(() {
      AppStorage.file(book.file!).writeAsBytesSync(pdf);
      Library.bumpRevision(book.id);
    }, isA<PagesChanged>());
    expect(AppStorage.file(book.file!).readAsBytesSync(), pdf);
  });

  test('one change of the pages at a time, Undo too', () async {
    final before = await rewritePages(book, own([1, 2, 3, 5, 6]));
    final undo = withPagesInHand(before, () => undoToEarlierVersion(before));
    expect(pagesInHand, {book.id});
    await expectLater(
      withPagesInHand(before, () async => fail('ran')),
      throwsStateError,
    );
    await undo;
    expect(pagesInHand, isEmpty);
    asItWas();
  });

  test('its first page deleted, a piece starts on the next', () async {
    final before = await rewritePages(book, own([1, 2, 4, 5, 6]));
    expect(lib().isTrashed(piece.id), isFalse);
    expect((range(), inked()), ((2, 3), (null, 1)));
    expect(ScoreMarks.of(piece.id).buttons, isEmpty);
    // An earlier version restored brings back what was on it too.
    expect(await restoreEarlierVersion(before), isTrue);
    asItWas();
  });

  test('all its pages deleted, it goes to the Trash until Undo', () async {
    final before = await rewritePages(book, own([1, 2, 6]));
    expect(lib().isTrashed(piece.id), isTrue);
    await undoToEarlierVersion(before);
    asItWas();
  });

  test('turned pages turn the markings of the piece too', () async {
    final before = await rewritePages(book, own([1, 2, 3, 4, 5, 6], turned: 3));
    final at = ScoreMarks.of(piece.id).buttons.single.at;
    expect(at.dx, closeTo(0.8, 1e-9));
    expect(at.dy, closeTo(0.5, 1e-9));
    final p = ScoreInk.of(piece.id).on(0).single.points.first;
    expect(p.dx, closeTo(0.9, 1e-9));
    expect(p.dy, closeTo(0.1, 1e-9));
    await undoToEarlierVersion(before);
    asItWas();
  });

  group('a piece in the Trash still shows its own music once recovered', () {
    setUp(() => lib().trashScores([piece.id]));

    void recovered((int, int) pages, (int?, int?) strokes) {
      lib().recover(piece.id);
      // Whatever changes a mark in the book next leaves it so.
      for (var i = 0; i < 2; i++) {
        expect((range(), inked()), (pages, strokes));
        ScoreMarks.of(book.id).changed();
      }
      expect(lib().byId(piece.id).pages, pages.$2 - pages.$1 + 1);
    }

    test('after a page before it was deleted', () async {
      await rewritePages(book, own([2, 3, 4, 5, 6]));
      expect(lib().isTrashed(piece.id), isTrue);
      recovered((1, 3), (0, 2));
      expect(button(), 0);
    });

    test('after a page of its own was deleted, twice over', () async {
      await rewritePages(book, own([1, 2, 3, 5, 6]));
      await rewritePages(book, own([2, 3, 4, 5]));
      recovered((1, 2), (0, 1));
    });

    test('its bookmark deleted too, recovered just before', () async {
      lib().recover(piece.id);
      ScoreMarks.of(book.id)
        ..bookmarks.clear()
        ..changed();
      lib().recover(piece.id);
      final before = await rewritePages(book, own([2, 3, 4, 5, 6]));
      expect((range(), inked(), button()), ((1, 3), (0, 2), 0));
      expect(ScoreMarks.of(book.id).bookmarks.single.start, 1);
      await undoToEarlierVersion(before);
      asItWas();

      ScoreMarks.of(book.id)
        ..bookmarks.clear()
        ..changed();
      lib().recover(piece.id);
      final to = await newPdf(pdf, const PdfSource.file('New.pdf'));
      await replaceScorePdf(book, to, shift: -1);
      expect((range(), inked(), button()), ((1, 3), (0, 2), 0));
    });

    test('its bookmark deleted too', () async {
      lib().recover(piece.id);
      ScoreMarks.of(book.id)
        ..bookmarks.clear()
        ..changed();
      expect(lib().isTrashed(piece.id), isTrue);
      await rewritePages(book, own([2, 3, 5, 6]));
      recovered((1, 2), (0, 1));
    });

    test('its pages turned', () async {
      await rewritePages(book, own([2, 3, 4, 5, 6], turned: 3));
      recovered((1, 3), (null, 2));
      expect(ScoreMarks.of(piece.id).buttons.single.at.dx, closeTo(0.8, 1e-9));
      final p = ScoreInk.of(piece.id).on(0).single.points.first;
      expect(p.dx, closeTo(0.9, 1e-9));
    });

    test('after Replace PDF', () async {
      final to = await newPdf(pdf, const PdfSource.file('New.pdf'));
      await replaceScorePdf(book, to, shift: -1);
      recovered((1, 3), (0, 2));
    });

    test('after Undo of the page edit', () async {
      for (final pages in [
        [2, 3, 5, 6],
        // None of its own left.
        [1, 2, 6],
      ]) {
        final before = await rewritePages(book, own(pages));
        await undoToEarlierVersion(before);
        expect(lib().isTrashed(piece.id), isTrue);
      }
      recovered((2, 4), (0, 2));
      asItWas();
    });

    test('and is saved so', () async {
      await rewritePages(book, own([2, 3, 4, 5, 6]));
      await AppStorage.flush();
      await Library.close();
      await Library.load();
      recovered((1, 3), (0, 2));
    });
  });

  test("a deleted last page's markings don't come back on another", () async {
    // The piece's last page goes, and another comes in its place.
    await rewritePages(
      book,
      [
        ...own([1, 2, 3, 4]),
        (source: 'file', page: 1, quarterTurns: 0),
        ...own([6]),
      ],
      files: {'file': pdf},
    );
    expect(range(), (2, 3));
    final marks = ScoreMarks.of(book.id);
    marks.bookmarks.single.end = 4;
    marks.changed();
    expect((range(), inked()), ((2, 4), (0, null)));
  });

  test('markings on a page the piece no longer shows come back', () async {
    final marks = ScoreMarks.of(book.id);
    marks.bookmarks.single.end = 3;
    marks.changed();
    await rewritePages(book, own([2, 3, 4, 5, 6]));
    marks.bookmarks.single.end = 3;
    marks.changed();
    expect((range(), inked()), ((1, 3), (0, 2)));
  });

  /// Has the piece show the book's pages from [start] to [end].
  void show(int start, int end) {
    final marks = ScoreMarks.of(book.id);
    marks.bookmarks.single
      ..start = start
      ..end = end;
    marks.changed();
  }

  test('also of a page before the one it starts on now', () async {
    show(3, 4);
    expect(inked(), (5, 1));
    // The two pages after its old start swapped, and the last one deleted.
    final before = await rewritePages(book, own([1, 2, 3, 5, 4]));
    expect((range(), inked()), ((3, 4), (4, 0)));
    show(2, 4);
    expect((inked(), button()), ((0, 1), 0));

    await undoToEarlierVersion(before);
    expect(inked(), (5, 1));
    lib().trashScores([piece.id]);
    await rewritePages(book, own([2, 3, 4, 5, 6]));
    lib().recover(piece.id);
    show(1, 3);
    expect((inked(), button()), ((0, 2), 0));
  });

  test('those are turned with their page', () async {
    show(3, 3);
    // Neither page is the piece's now.
    var before = await rewritePages(book, own([1, 2, 3, 4, 5, 6], turned: 3));
    before = await rewritePages(book, own([1, 2, 3, 4, 5, 6], turned: 5));
    expect(before.pages, 6);
    show(2, 4);
    final ink = ScoreInk.of(piece.id);
    expect(ink.on(0).single.points.first.dx, closeTo(0.9, 1e-9));
    expect(ink.on(0).single.points.first.dy, closeTo(0.1, 1e-9));
    expect(ink.on(2).single.points.first.dy, closeTo(0.3, 1e-9));
    expect(ScoreMarks.of(piece.id).buttons.single.at.dx, closeTo(0.8, 1e-9));
  });

  test('a piece erased before the edit stays deleted on Undo', () async {
    lib()
      ..trashScores([piece.id])
      ..eraseFromTrash(piece.id);
    final before = await rewritePages(book, own([1, 2, 3, 4, 5]));
    await undoToEarlierVersion(before);
    expect(lib().itemsOf(lib().byId(book.id)), isEmpty);
  });

  test('a score keeps at least a page', () async {
    await expectLater(rewritePages(book, const []), throwsArgumentError);
    expect(lib().byId(book.id).pages, 6);
    expect(EarlierVersions.shared.all, isEmpty);
  });

  test('a setlist opens a piece again once its pages changed', () async {
    final pieces = SetlistPieces(
      Setlist(id: 'x', name: 'x', meta: '', scoreIds: [piece.id]),
    )..focus(0);
    addTearDown(pieces.dispose);
    await pieces.ensureAvailable(0);
    final was = pieces.documentAt(0);
    expect(pieces.pagesIn(0), 3);
    await rewritePages(book, own([1, 1, 2, 3, 4, 4, 5, 6]));
    expect((pieces.scores[0].from, pieces.scores[0].to), (3, 6));
    await pieces.ensureAvailable(0);
    expect(pieces.documentAt(0), isNot(same(was)));
    expect(pieces.pagesIn(0), 4);
  });

  test(
    'a setlist sees a page edit that comes before any other change',
    () async {
      final pieces = SetlistPieces(
        Setlist(id: 'x', name: 'x', meta: '', scoreIds: [book.id]),
      )..focus(0);
      addTearDown(pieces.dispose);
      await pieces.ensureAvailable(0);
      expect(pieces.pagesIn(0), 6);
      await rewritePages(book, own([1, 2]));
      await pieces.ensureAvailable(0);
      expect(pieces.pagesIn(0), 2);
    },
  );

  test('a search for systems cut short goes on next time', () async {
    final marks = ScoreMarks.of(book.id);
    final closed = await openScoreDocument(book);
    final cut = marks.detectZones(closed);
    await closed.dispose();
    await cut;
    expect(marks.findingZones, isFalse);
    expect(marks.zones.length, lessThan(6));
    // Auto crop leaves such a page's crop alone.
    expect(await printedArea(closed.pages.last), isNull);

    // Another document of the score opened meanwhile takes over.
    final one = await openScoreDocument(book);
    final two = await openScoreDocument(book);
    final stopped = marks.detectZones(one);
    await marks.detectZones(two);
    await stopped;
    expect(marks.zones.keys, unorderedEquals([0, 1, 2, 3, 4, 5]));
    await one.dispose();
    await two.dispose();
  });

  test('text found on a turned page is outlined where it shows', () async {
    Future<(String, Rect)> first() async {
      final doc = await openScoreDocument(lib().byId(book.id));
      final line = (await ScoreTextIndex.read(doc)).lines.first;
      await doc.dispose();
      return (line.text, line.at);
    }

    final (text, was) = await first();
    await rewritePages(book, own([1, 2, 3, 4, 5, 6], turned: 1));
    final (same, at) = await first();
    expect(same, text);
    // Down the right edge.
    expect(at.left, closeTo(1 - was.bottom, 0.01));
    expect(at.right, closeTo(1 - was.top, 0.01));
    expect(at.top, closeTo(was.left, 0.01));
    expect(at.bottom, closeTo(was.right, 0.01));
  });

  test('pages of another score that is replaced meanwhile are not '
      'written', () async {
    final other = await lib().importPdf(pdf, fileName: 'Other.pdf');
    final picks = [
      ...own([1]),
      (source: 'score:${other.id}', page: 2, quarterTurns: 0),
    ];
    final before = AppStorage.file(book.file!).readAsBytesSync();
    final sources = versionsOf(picks);
    final edit = rewritePages(book, picks);
    Library.bumpRevision(other.id);
    await expectLater(edit, throwsA(isA<PagesChanged>()));
    // Replaced before that.
    await expectLater(
      rewritePages(book, picks, sources: sources),
      throwsA(isA<PagesChanged>()),
    );
    final model = PageEditorModel(pageCount: 6, scoreTitle: 'Book');
    addTearDown(model.dispose);
    model.insertFrom('Other', 2, source: 'score:${other.id}');
    final revision = Library.revisionOf(book.id);
    model.toggle(model.pages.firstWhere((p) => !p.isOwn).id);
    await expectLater(
      extractPages(book, model, const {}, revision, sources),
      throwsA(isA<PagesChanged>()),
    );
    expect(AppStorage.file(book.file!).readAsBytesSync(), before);
    expect(EarlierVersions.shared.all, isEmpty);
    // One no page is taken from any more doesn't matter.
    await rewritePages(book, own([1, 2]), sources: sources);
    expect(lib().byId(book.id).pages, 2);
  });
}
