import 'package:encore_sheets/features/reader/reader_models.dart';
import 'package:encore_sheets/features/reader/score_view/score_layout.dart';
import 'package:encore_sheets/features/reader/score_view/score_page.dart';
import 'package:encore_sheets/features/reader/score_view/score_view.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../../helpers/localized_app.dart';

class _Document extends Fake implements PdfDocument {
  _Document(int count) : pages = List.generate(count, (_) => _Page());
  @override
  final List<PdfPage> pages;
}

class _Token implements PdfPageRenderCancellationToken {
  @override
  bool isCanceled = false;
  @override
  void cancel() => isCanceled = true;
}

/// A portrait page (3:4) that never finishes drawing.
class _Page extends Fake implements PdfPage {
  @override
  double get width => 600;
  @override
  double get height => 800;
  @override
  PdfPageRenderCancellationToken createCancellationToken() => _Token();
  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.memberName == #render) return Future<PdfImage?>.value();
    return super.noSuchMethod(invocation);
  }
}

/// A reader in miniature: a setlist of [documents] in Scroll view, moving
/// on to whichever piece the list scrolls into.
class _Setlist extends StatefulWidget {
  const _Setlist(this.documents, {required this.view});
  final List<PdfDocument> documents;
  final GlobalKey<ScoreViewState> view;

  @override
  State<_Setlist> createState() => _SetlistState();
}

class _SetlistState extends State<_Setlist> {
  int piece = 0;
  int page = 0;
  int revision = 0;
  final moves = <int>[];

  /// The pieces the list asked for.
  final asked = <int>{};

  /// Pieces not open yet: their pages' shapes are known, nothing else.
  final closed = <int>{};

  /// Only [pieces] not open.
  void close(Set<int> pieces) => setState(() {
    closed
      ..clear()
      ..addAll(pieces);
  });

  /// A piece left out before this one takes its place.
  void arrive(PdfDocument document) => setState(() {
    widget.documents.insert(0, document);
    piece++;
  });

  @override
  Widget build(BuildContext context) => ScoreView(
    key: widget.view,
    document: widget.documents[piece],
    pieceRevision: revision,
    page: page,
    direction: 0,
    twoUp: false,
    scrollMode: true,
    paper: Paper.white,
    prefs: ReaderPrefs(),
    enabled: true,
    scrollRun: ScoreRun(
      index: piece,
      count: widget.documents.length,
      pieceAt: (i) {
        asked.add(i);
        if (closed.contains(i)) return null;
        return ScoreNeighbour(
          document: widget.documents[i],
          first: 0,
          twoUp: false,
          continuous: true,
          layout: const ScoreLayout(),
          paper: Paper.white,
        );
      },
      passedOver: (_) => false,
      shapesAt: (i) => [for (final _ in widget.documents[i].pages) 0.75],
      onScrolledInto: (i, p) => setState(() {
        moves.add(i);
        piece = i;
        page = p;
        revision++;
      }),
    ),
    onTurn: (_) {},
    onPastEnd: (_) {},
    onPageChanged: (p) => page = p,
    onToggleControls: () {},
    onAnnotate: () {},
  );
}

void main() {
  // 800 wide: each 3:4 page is 1066.67 tall, 12 apart.
  const pageHeight = 800 / 0.75;

  Future<_SetlistState> pump(
    WidgetTester tester,
    List<PdfDocument> documents,
    GlobalKey<ScoreViewState> view,
  ) async {
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      LocalizedApp(home: _Setlist(documents, view: view)),
    );
    return tester.state<_SetlistState>(find.byType(_Setlist));
  }

  Finder pageOf(PdfDocument document, int number) => find.byWidgetPredicate(
    (w) =>
        w is ScorePage &&
        identical(w.document, document) &&
        w.pageNumber == number,
  );

  testWidgets('scrolling runs on into the next piece without a stop', (
    tester,
  ) async {
    final documents = [_Document(2), _Document(2), _Document(2)];
    final view = GlobalKey<ScoreViewState>();
    final setlist = await pump(tester, documents, view);

    // Down past the first piece's two pages: the second piece's first page
    // comes up under them, and the reader moves on into it.
    final gesture = await tester.startGesture(const Offset(400, 900));
    for (var i = 0; i < 30; i++) {
      await gesture.moveBy(const Offset(0, -80));
      await tester.pump();
    }
    final before = tester.getRect(pageOf(documents[1], 1));
    await tester.pump();
    expect(setlist.moves, [1]);
    expect(setlist.piece, 1);
    // Moving on didn't move the music.
    expect(tester.getRect(pageOf(documents[1], 1)), before);
    // The finger keeps scrolling it, as one long score.
    await gesture.moveBy(const Offset(0, -100));
    await tester.pump();
    expect(
      tester.getRect(pageOf(documents[1], 1)).top,
      moreOrLessEquals(before.top - 100),
    );
    await gesture.up();
    await tester.pumpAndSettle();
    // Settled: the list counts from this piece now, and nothing moved.
    expect(
      tester.getRect(pageOf(documents[1], 1)).top,
      moreOrLessEquals(before.top - 100),
    );
  });

  testWidgets('a fling runs on through pieces', (tester) async {
    final documents = [_Document(1), _Document(1), _Document(1), _Document(1)];
    final view = GlobalKey<ScoreViewState>();
    final setlist = await pump(tester, documents, view);

    await tester.fling(find.byType(ScoreView), const Offset(0, -600), 6000);
    await tester.pumpAndSettle();
    // Past more than one piece's end without stopping at either.
    expect(setlist.piece, greaterThanOrEqualTo(2));
    expect(setlist.moves, [for (var i = 1; i <= setlist.piece; i++) i]);
  });

  testWidgets('a piece not open yet shows blank, at its size', (tester) async {
    final documents = [_Document(1), _Document(2), _Document(1)];
    final view = GlobalKey<ScoreViewState>();
    final setlist = await pump(tester, documents, view);
    setlist.close({1});
    await tester.pump();

    // Down onto the middle piece's second page: still blank, and the
    // reader stays on the first piece until it opens.
    final gesture = await tester.startGesture(const Offset(400, 1100));
    for (var i = 0; i < 25; i++) {
      await gesture.moveBy(const Offset(0, -100));
      await tester.pump();
    }
    expect(pageOf(documents[1], 2), findsNothing);
    expect(setlist.moves, isEmpty);
    // The piece after it sits where the blank pages' sizes put it.
    final after = tester.getRect(pageOf(documents[2], 1));

    // Open: the pages come in where the blanks were, nothing moves, and
    // the next scroll moves the reader on into it.
    setlist.close({});
    await tester.pump();
    expect(pageOf(documents[1], 2), findsOneWidget);
    expect(tester.getRect(pageOf(documents[2], 1)), after);
    await gesture.moveBy(const Offset(0, -10));
    await tester.pump();
    expect(setlist.moves, [1]);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(
      tester.getRect(pageOf(documents[2], 1)).top,
      moreOrLessEquals(after.top - 10),
    );
    expect(after.top, lessThan(1200));
    expect(after.height, moreOrLessEquals(pageHeight));
  });

  testWidgets('a piece that opens once the scrolling stopped is moved into', (
    tester,
  ) async {
    final documents = [_Document(1), _Document(2), _Document(1)];
    final view = GlobalKey<ScoreViewState>();
    final setlist = await pump(tester, documents, view);
    setlist.close({1});
    await tester.pump();
    final gesture = await tester.startGesture(const Offset(400, 1100));
    for (var i = 0; i < 25; i++) {
      await gesture.moveBy(const Offset(0, -50));
      await tester.pump(const Duration(milliseconds: 100));
    }
    await gesture.up();
    await tester.pumpAndSettle();
    expect(setlist.moves, isEmpty);

    setlist.close({});
    await tester.pump();
    final before = tester.getRect(pageOf(documents[1], 1));
    await tester.pumpAndSettle();
    expect(setlist.moves, [1]);
    expect(tester.getRect(pageOf(documents[1], 1)), before);
  });

  testWidgets('a piece arriving before this one moves nothing', (tester) async {
    final documents = [_Document(2), _Document(2), _Document(2)];
    final view = GlobalKey<ScoreViewState>();
    final setlist = await pump(tester, documents, view);
    view.currentState!.step(1);
    await tester.pumpAndSettle();
    final second = pageOf(documents[0], 2);
    final before = tester.getRect(second);
    setlist.arrive(_Document(3));
    await tester.pumpAndSettle();
    expect(tester.getRect(second), before);
    expect(setlist.moves, isEmpty);
    expect(setlist.piece, 1);
    // Turning back twice: this piece's first page, then the new one's last.
    for (var i = 0; i < 2; i++) {
      view.currentState!.step(-1);
      await tester.pumpAndSettle();
    }
    expect(setlist.piece, 0);
  });

  testWidgets('a long setlist lists only the pieces near the one showing', (
    tester,
  ) async {
    final documents = [for (var i = 0; i < 400; i++) _Document(1)];
    final view = GlobalKey<ScoreViewState>();
    final setlist = await pump(tester, documents, view);
    expect(setlist.asked, {1, 2, 3});
    await tester.fling(find.byType(ScoreView), const Offset(0, -600), 6000);
    await tester.pumpAndSettle();
    expect(setlist.piece, greaterThan(0));
    // A few pieces past the one showing, never the whole setlist.
    expect(setlist.asked.length, lessThan(12));
  });

  testWidgets('half a screen back from the end is half a screen', (
    tester,
  ) async {
    final documents = [_Document(1), _Document(3)];
    final view = GlobalKey<ScoreViewState>();
    await pump(tester, documents, view);
    while (view.currentState!.scrollBy(0.5, onward: true)) {
      await tester.pump();
    }
    await tester.pumpAndSettle();
    final top = tester.getRect(pageOf(documents[1], 3)).top;
    expect(view.currentState!.scrollBy(-0.5), isTrue);
    await tester.pump();
    expect(
      tester.getRect(pageOf(documents[1], 3)).top,
      moreOrLessEquals(top + 600),
    );
  });

  testWidgets('turns step from one piece onto the next', (tester) async {
    final documents = [_Document(1), _Document(1), _Document(1)];
    final view = GlobalKey<ScoreViewState>();
    final setlist = await pump(tester, documents, view);

    // The next piece's top is less than a screen down: a turn goes there,
    // just under the top bar, as to a page's.
    view.currentState!.step(1);
    await tester.pumpAndSettle();
    expect(setlist.piece, 1);
    expect(tester.getRect(pageOf(documents[1], 1)).top, moreOrLessEquals(56));
    // And back up into the first piece's.
    view.currentState!.step(-1);
    await tester.pumpAndSettle();
    expect(setlist.piece, 0);
    final first = tester.getRect(pageOf(documents[0], 1));
    expect(first.top, moreOrLessEquals(56));
    expect(first.height, moreOrLessEquals(pageHeight));
  });
  for (final stepped in [false, true]) {
    testWidgets(
      'auto-scroll matches one PDF across 2+1+2 pages, stepped=$stepped',
      (tester) async {
        Future<List<int>> trace(List<PdfDocument> docs) async {
          final view = GlobalKey<ScoreViewState>();
          final state = await pump(tester, docs, view);
          final result = <int>[];
          for (var i = 0; i < 100; i++) {
            final moved = stepped
                ? view.currentState!.scrollMove(.25, onward: true) != null
                : view.currentState!.scrollBy(.08, onward: true);
            await tester.pumpAndSettle();
            final page =
                state.page +
                docs
                    .take(state.piece)
                    .fold<int>(0, (a, b) => a + b.pages.length);
            result.add(page);
            if (!moved) break;
          }
          expect(result.length, lessThan(100));
          expect(result.last, 4);
          return result;
        }

        final single = await trace([_Document(5)]);
        await tester.pumpWidget(const SizedBox());
        expect(await trace([_Document(2), _Document(1), _Document(2)]), single);
      },
    );
  }
}
