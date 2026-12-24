import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/library/library_import.dart';
import 'package:encore_sheets/core/models/score.dart';
import 'package:encore_sheets/core/models/setlist.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/features/ensemble/shared/outgoing.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_model.dart';
import 'package:encore_sheets/features/reader/annotation/layers/score_layers.dart';
import 'package:encore_sheets/features/reader/marks/button_score.dart';
import 'package:encore_sheets/features/reader/marks/score_marks.dart';
import 'package:encore_sheets/features/share/score_package.dart';
import 'package:encore_sheets/features/share/share_score_pdfs.dart';
import 'package:flutter/painting.dart' show Color, Rect;
import 'package:flutter_test/flutter_test.dart';
import 'package:pdfrx/pdfrx.dart';

import '../import/msb_fixture.dart' show fixturePdf;

/// Pieces made from a book's bookmarks, in Encore files: what's on them is
/// their own.
void main() {
  late Directory tmp;
  Library lib = Library.shared;

  setUpAll(pdfrxInitialize);

  setUp(() async {
    tmp = Directory.systemTemp.createTempSync('encore-pieces-');
    await AppStorage.init(dir: tmp);
    await Library.load();
    lib = Library.shared;
  });

  tearDown(() async {
    await AppStorage.flush();
    await Library.close();
    AppStorage.reset();
    ScoreInk.clearCache();
    ScoreMarks.clearCache();
    tmp.deleteSync(recursive: true);
  });

  InkItem stroke(int layer) => InkItem(
    kind: InkKind.pen,
    layer: layer,
    color: const Color(0xFF000000),
    width: 2,
    points: const [Offset(.1, .1), Offset(.2, .2)],
  );

  /// A four-page book of two pieces. The second has its own details, ink on
  /// its second page, a page note, and a button that opens the first; the
  /// book has ink on page 3 that the second no longer has.
  Future<Score> songbook() async {
    final book = await lib.importPdf(
      await fixturePdf(4, label: 'Book'),
      fileName: 'Book.pdf',
      pages: 4,
    );
    final ink = ScoreInk.of(book.id);
    ink.add(2, stroke(ink.activeLayer.id));
    final marks = ScoreMarks.of(book.id);
    for (final (title, start) in [('One', 0), ('Two', 2)]) {
      marks.bookmarks.add(
        Bookmark(
          title: title,
          start: start,
          end: start + 1,
          color: const Color(0xFFFFFFFF),
          ownItem: true,
        ),
      );
    }
    marks.changed();
    final [one, two] = [
      for (final b in marks.bookmarks) lib.scoreByUid(b.item)!,
    ];
    lib.update(
      two.copyWith(
        composer: 'Bach',
        era: 'Baroque',
        tags: ['slow'],
        rating: 4,
        difficulty: 2,
        keySignature: 'D minor',
        seconds: 90,
        categories: {
          'inst': ['Piano'],
        },
      ),
    );
    final own = ScoreInk.of(two.id);
    own
      ..setPage(0, const [])
      ..add(1, stroke(own.activeLayer.id));
    ScoreMarks.of(two.id)
      ..notes.add(PracticeNote(text: 'Mine', page: 1))
      ..buttons.add(
        PageButton(
          page: 0,
          at: const Offset(.5, .5),
          label: 'First',
          action: ButtonAction.openScore,
          value: formatScoreAt(one.uid, 0),
        ),
      )
      ..changed();
    return lib.byId(book.id);
  }

  void expectSecondPiece(Score book, {required bool notes}) {
    final pieces = {for (final i in lib.itemsOf(book)) i.title: i};
    expect(pieces.keys, unorderedEquals(['One', 'Two']));
    final two = pieces['Two']!;
    expect(
      (two.composer, two.era, two.rating, two.difficulty),
      ('Bach', 'Baroque', 4, 2),
    );
    expect((two.tags.single, two.keySignature), ('slow', 'D minor'));
    expect(two.seconds, 90);
    expect((two.from, two.to), (2, 3));
    final ink = ScoreInk.of(two.id);
    expect(ink.on(0), isEmpty);
    expect(ink.on(1), hasLength(1));
    expect(ink.showsLayer(ink.on(1).single.layer), isTrue);
    expect(two.annotated, isTrue);
    final marks = ScoreMarks.of(two.id);
    expect([for (final n in marks.notes) n.text], notes ? ['Mine'] : isEmpty);
    // The button opens the first piece of the same copy.
    final at = parseScoreAt(marks.buttons.single.value);
    expect(scoreNamed(at)!.uid, pieces['One']!.uid);
  }

  test("a shared book's pieces keep what's on them", () async {
    final book = await songbook();
    final [made] = await importPackage(await scorePackage(book));
    expect(made.uid, isNot(book.uid));
    expectSecondPiece(lib.byId(made.id), notes: false);
  });

  test('what is sent of a shortened piece ends where it does', () async {
    final book = await songbook();
    final two = lib.itemsOf(book).firstWhere((i) => i.title == 'Two');
    ScoreInk.of(two.id)
      ..add(0, stroke(0))
      // On a layer that was deleted.
      ..add(0, stroke(77));
    ScoreMarks.of(book.id)
      ..bookmarks.last.end = null
      ..changed();
    ScoreMarks.of(two.id)
      ..zones[1] = [const Rect.fromLTRB(0, 0, .1, .1)]
      ..changed();
    void expectFirstPage(Map<Object?, Object?> sent) {
      final ink = sent['ink']! as Map;
      expect(ink.keys.where((k) => k != 'shared'), ['0']);
      expect(ink['0'], hasLength(1));
      expect((sent['marks']! as Map)['zones'], isEmpty);
    }

    // To players, and in the file of its book.
    final out = await OutgoingScore.of(lib.byId(two.id), markings: true);
    expectFirstPage(jsonDecode(utf8.decode(out!.extra.bytes!)) as Map);
    final file = ZipDecoder()
        .decodeBytes(await scorePackage(lib.byId(book.id)))
        .findFile('pieces.json')!;
    final pieces = jsonDecode(utf8.decode(file.content as List<int>)) as Map;
    expectFirstPage(pieces.values.last as Map);
  });

  test("a shared setlist's books do, too", () async {
    final book = await songbook();
    final [made] = await importPackage(
      await setlistPackage(
        Setlist(id: 'x', name: 'S', meta: '', scoreIds: [book.id]),
      ),
    );
    expectSecondPiece(lib.byId(made.id), notes: false);
  });

  test('a duplicate does, with notes and categories', () async {
    final book = await songbook();
    final copy = await duplicateScore(book, title: 'Copy');
    expectSecondPiece(lib.byId(copy.id), notes: true);
    final two = lib.itemsOf(copy).firstWhere((i) => i.title == 'Two');
    expect(two.categories, {
      'inst': ['Piano'],
    });
  });

  test('a file from before pieces were packed still opens', () async {
    final book = await songbook();
    final now = ZipDecoder().decodeBytes(await scorePackage(book));
    final old = Archive();
    for (final f in now.files) {
      if (f.name != 'pieces.json') old.addFile(f);
    }
    expect(old.length, now.length - 1);
    final [made] = await importPackage(
      Uint8List.fromList(ZipEncoder().encode(old)),
    );
    final two = lib
        .itemsOf(lib.byId(made.id))
        .firstWhere((i) => i.title == 'Two');
    // Copied from the book, as it always was.
    expect(ScoreInk.of(two.id).on(0), hasLength(1));
  });

  test('a shared setlist is in no folder here', () async {
    final score = await lib.importPdf(
      await fixturePdf(1),
      fileName: 'a.pdf',
      pages: 1,
    );
    await importPackage(
      await setlistPackage(
        Setlist(
          id: 'x',
          name: 'Shared',
          meta: '',
          scoreIds: [score.id],
          folder: 'Private/2025',
        ),
      ),
    );
    expect(lib.setlists.singleWhere((l) => l.name == 'Shared').folder, '');
  });
}
