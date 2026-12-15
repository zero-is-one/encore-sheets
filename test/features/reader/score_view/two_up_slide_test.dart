import 'package:encore_sheets/features/reader/reader_models.dart';
import 'package:encore_sheets/features/reader/score_view/score_layout.dart';
import 'package:encore_sheets/features/reader/score_view/score_page.dart';
import 'package:encore_sheets/features/reader/score_view/score_view.dart';
import 'package:encore_sheets/features/reader/settings/general_settings.dart';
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

/// A portrait page that never finishes drawing.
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

ScoreNeighbour _neighbour(
  PdfDocument document, {
  int first = 0,
  ScoreNeighbour? onward,
}) => ScoreNeighbour(
  document: document,
  first: first,
  twoUp: true,
  continuous: false,
  layout: const ScoreLayout(),
  paper: Paper.white,
  onward: onward,
);

void main() {
  testWidgets('a one-page piece keeps its side until explicitly selected', (
    tester,
  ) async {
    final one = _Document(1);
    final next = _Document(3);
    for (final offset in [true, false]) {
      await tester.pumpWidget(
        LocalizedApp(
          home: ScoreView(
            document: one,
            page: 0,
            direction: 0,
            twoUp: true,
            scrollMode: false,
            alternateOffset: offset,
            layout: const ScoreLayout(
              alternate: true,
              advance: PageAdvance.alternate,
            ),
            paper: Paper.white,
            prefs: ReaderPrefs(),
            enabled: true,
            nextPiece: _neighbour(next),
            onTurn: (_) {},
            onPastEnd: (_) {},
            onPageChanged: (_) {},
            onToggleControls: () {},
            onAnnotate: () {},
          ),
        ),
      );
      double left(PdfDocument doc) => tester
          .getRect(
            find.byWidgetPredicate(
              (w) => w is ScorePage && identical(w.document, doc),
            ),
          )
          .left;
      expect(left(one) > left(next), offset);
    }
  });

  testWidgets('rapid pedal turns retain every destination across pieces', (
    tester,
  ) async {
    final docs = List.generate(7, (_) => _Document(2));
    final view = GlobalKey<ScoreViewState>();
    var index = 0;
    await tester.pumpWidget(
      LocalizedApp(
        home: StatefulBuilder(
          builder: (context, update) {
            void land(int dir) {
              if (index + dir < 0 || index + dir >= docs.length) return;
              view.currentState!.preparePieceChange(keepSlide: true);
              update(() => index += dir);
            }

            return ScoreView(
              key: view,
              document: docs[index],
              pieceRevision: index,
              page: 0,
              direction: 0,
              twoUp: true,
              scrollMode: false,
              still: true,
              paper: Paper.white,
              prefs: ReaderPrefs(),
              enabled: true,
              nextPiece: index + 1 < docs.length
                  ? _neighbour(docs[index + 1])
                  : null,
              previousPiece: index > 0 ? _neighbour(docs[index - 1]) : null,
              onSwipedPast: land,
              onTurn: land,
              onPastEnd: land,
              onPageChanged: (_) {},
              onToggleControls: () {},
              onAnnotate: () {},
            );
          },
        ),
      ),
    );
    for (var i = 0; i < 5; i++) {
      view.currentState!.step(1);
    }
    await tester.pumpAndSettle();
    expect(index, 5);
    for (final dir in [-1, -1, -1, 1]) {
      view.currentState!.step(dir);
    }
    await tester.pumpAndSettle();
    expect(index, 3);
  });

  testWidgets(
    'two-up: a one-page next piece slides in beside the piece after it',
    (tester) async {
      tester.view.physicalSize = const Size(800, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final here = _Document(8);
      final next = _Document(1);
      final after = _Document(4);
      final view = GlobalKey<ScoreViewState>();
      await tester.pumpWidget(
        LocalizedApp(
          home: ScoreView(
            key: view,
            document: here,
            page: 6,
            direction: 0,
            twoUp: true,
            scrollMode: false,
            paper: Paper.white,
            prefs: ReaderPrefs(),
            enabled: true,
            nextPiece: _neighbour(next, onward: _neighbour(after)),
            onSwipedPast: (_) {},
            onTurn: (_) {},
            onPastEnd: (_) {},
            onPageChanged: (_) {},
            onToggleControls: () {},
            onAnnotate: () {},
          ),
        ),
      );
      Rect pageOf(PdfDocument document) => tester.getRect(
        find.byWidgetPredicate(
          (w) => w is ScorePage && identical(w.document, document),
        ),
      );
      final shown = tester.getRect(
        find
            .byWidgetPredicate(
              (w) => w is ScorePage && identical(w.document, here),
            )
            .last,
      );
      // The next piece's only page comes in as half of a spread, the size
      // of this score's pages, with the first of the piece after it.
      expect(pageOf(next).size, shown.size);
      expect(pageOf(after).size, shown.size);
      expect(pageOf(after).left, greaterThan(pageOf(next).right));
      view.currentState!.step(1);
      await tester.pump(const Duration(milliseconds: 100));
      expect(pageOf(next).size, shown.size);
    },
  );
}
