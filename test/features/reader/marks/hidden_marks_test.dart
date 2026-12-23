import 'dart:io';

import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/library/library_import.dart';
import 'package:encore_sheets/core/models/score.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/features/ai/tools/bookmark_tools.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_model.dart';
import 'package:encore_sheets/features/reader/annotation/layers/score_layers.dart';
import 'package:encore_sheets/features/reader/bookmarks/bookmarks_popover.dart';
import 'package:encore_sheets/features/reader/find/score_search.dart';
import 'package:encore_sheets/features/reader/marks/score_marks.dart';
import 'package:encore_sheets/features/reader/search/note_search.dart';
import 'package:encore_sheets/features/share/share_score_pdfs.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../../helpers/localized_app.dart';
import '../../import/msb_fixture.dart' show fixturePdf;

class _Doc extends Fake implements PdfDocument {
  @override
  final List<PdfPage> pages = [_Page()];
}

class _Page extends Fake implements PdfPage {}

/// A piece whose start moved a page on in its book: what was on its first
/// page is kept past its last one, out of sight.
void main() {
  late Directory tmp;
  late Bookmark range;
  late Score piece;

  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    await pdfrxInitialize();
  });

  setUp(() async {
    tmp = Directory.systemTemp.createTempSync('encore-hidden-');
    await AppStorage.init(dir: tmp);
    await Library.load();
    final book = await Library.shared.importPdf(
      await fixturePdf(4, label: 'Book'),
      fileName: 'Book.pdf',
      pages: 4,
    );
    range = Bookmark(
      title: 'Piece',
      start: 1,
      end: 2,
      color: const Color(0xFFFFFFFF),
      ownItem: true,
    );
    final marks = ScoreMarks.of(book.id)..bookmarks.add(range);
    marks.changed();
    piece = Library.shared.scoreByUid(range.item)!;
    InkItem note(String text) => InkItem(
      kind: InkKind.text,
      layer: ScoreInk.of(piece.id).activeLayer.id,
      color: const Color(0xFF000000),
      width: 18,
      points: const [Offset(.1, .1)],
      text: text,
    );
    ScoreInk.of(piece.id)
      ..setPage(0, [note('Solo first')])
      ..setPage(1, [note('Solo second')]);
    ScoreMarks.of(piece.id)
      ..crops[0] = const Rect.fromLTWH(0, 0, .5, .5)
      ..crops[1] = const Rect.fromLTWH(0, 0, .7, .7)
      ..bookmarks.addAll([
        for (final (i, t) in ['Solo one', 'Solo two'].indexed)
          Bookmark(title: t, start: i, color: const Color(0xFFFFFFFF)),
      ])
      ..links.add(
        JumpLink(label: '1', from: 1, at: const Offset(.5, .5), to: 0),
      )
      ..changed();
    range.start = 2;
    marks.changed();
    piece = Library.shared.byId(piece.id);
  });

  tearDown(() async {
    await AppStorage.flush();
    await Library.close();
    AppStorage.reset();
    ScoreInk.clearCache();
    ScoreMarks.clearCache();
    tmp.deleteSync(recursive: true);
  });

  List<String> bookmarks(Score s) => [
    for (final b in ScoreMarks.of(s.id).bookmarks) b.title,
  ];

  test('Find and Search leave it out', () {
    expect(piece.pages, 1);
    expect(bookmarks(piece), hasLength(2));
    expect([
      for (final h in findInScore(
        'solo',
        ScoreMarks.of(piece.id),
        ink: ScoreInk.of(piece.id),
        pages: pagesOfPiece(piece),
      ))
        h.snippet,
    ], unorderedEquals(['Solo second', 'Solo two']));
    expect([
      for (final n in WrittenNotes.shared.find('solo')) n.text,
    ], unorderedEquals(['Solo second', 'Solo two']));
  });

  test('a copy has only what shows, and the piece keeps it all', () async {
    final copy = await duplicateScore(piece, title: 'Copy');
    expect(copy.pages, 1);
    expect(bookmarks(copy), ['Solo two']);
    final marks = ScoreMarks.of(copy.id);
    expect(marks.crops, {0: const Rect.fromLTWH(0, 0, .7, .7)});
    expect(marks.links, isEmpty);
    expect(ScoreInk.of(copy.id).pages.keys, [0]);

    ScoreMarks.of(Library.shared.parentOf(piece)!.id)
      ..bookmarks.single.start = 1
      ..changed();
    expect(bookmarks(piece), unorderedEquals(['Solo one', 'Solo two']));
    expect(ScoreInk.of(piece.id).on(0).single.text, 'Solo first');
    expect(ScoreMarks.of(piece.id).links.single.to, 0);
  });

  test('an assistant is told only of what shows', () {
    final told = BookmarkTools.list(piece);
    expect(
      [for (final b in told['bookmarks']! as List) (b as Map)['title']],
      ['Solo two'],
    );
  });

  testWidgets('Bookmarks leaves it out', (tester) async {
    await tester.pumpWidget(
      LocalizedApp(
        home: Scaffold(
          body: BookmarksPopover(
            marks: ScoreMarks.of(piece.id),
            document: _Doc(),
            page: 0,
            top: 0,
            onGoTo: (_) {},
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('Solo two', findRichText: true), findsOneWidget);
    expect(find.text('Solo one', findRichText: true), findsNothing);
  });
}
