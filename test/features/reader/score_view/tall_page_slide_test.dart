import 'package:encore_sheets/features/reader/reader_models.dart';
import 'package:encore_sheets/features/reader/score_view/score_layout.dart';
import 'package:encore_sheets/features/reader/score_view/score_view.dart';
import 'package:encore_sheets/features/reader/settings/general_settings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../../helpers/localized_app.dart';

class _Token implements PdfPageRenderCancellationToken {
  @override
  bool isCanceled = false;
  @override
  void cancel() => isCanceled = true;
}

/// A page that never finishes drawing.
class _Page extends Fake implements PdfPage {
  _Page(this.height);
  @override
  double get width => 600;
  @override
  final double height;
  @override
  PdfPageRenderCancellationToken createCancellationToken() => _Token();
  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.memberName == #render) return Future<PdfImage?>.value();
    return super.noSuchMethod(invocation);
  }
}

class _Document extends Fake implements PdfDocument {
  _Document(List<double> heights) : pages = [for (final h in heights) _Page(h)];
  @override
  final List<PdfPage> pages;
}

const _layout = ScoreLayout(fit: FitMode.width, tallPage: true);

ScoreNeighbour _neighbour(PdfDocument document, int first) => ScoreNeighbour(
  document: document,
  first: first,
  twoUp: false,
  continuous: false,
  layout: _layout,
  paper: Paper.white,
);

/// Fit width on a screen 1200 by 700: a page of 800 high shows 1600 tall, so
/// it takes a few turns to read; one of 300 shows whole.
void main() {
  late GlobalKey<ScoreViewState> view;
  late int piece;
  late int page;
  late int pastEnds;

  setUp(() {
    GeneralSettings.shared.transition = PageTransition.slide;
    view = GlobalKey();
    piece = 0;
    page = 0;
    pastEnds = 0;
  });
  tearDown(GeneralSettings.shared.reset);

  /// The reader in miniature, on a setlist of [pieces].
  Future<void> pump(WidgetTester tester, List<List<double>> pieces) async {
    tester.view.physicalSize = const Size(1200, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final docs = [for (final p in pieces) _Document(p)];
    await tester.pumpWidget(
      LocalizedApp(
        home: StatefulBuilder(
          builder: (context, update) => ScoreView(
            key: view,
            document: docs[piece],
            pieceRevision: piece,
            page: page,
            direction: 1,
            twoUp: false,
            scrollMode: false,
            still: true,
            layout: _layout,
            paper: Paper.white,
            prefs: ReaderPrefs(),
            enabled: true,
            nextPiece: piece + 1 < docs.length
                ? _neighbour(docs[piece + 1], 0)
                : null,
            previousPiece: piece > 0
                ? _neighbour(docs[piece - 1], docs[piece - 1].pages.length - 1)
                : null,
            onSwipedPast: (dir) {
              view.currentState!.preparePieceChange(keepSlide: true);
              update(() {
                piece += dir;
                page = dir > 0 ? 0 : docs[piece].pages.length - 1;
              });
            },
            onTurn: (dir) {
              final to = page + dir;
              if (to < 0 || to >= docs[piece].pages.length) {
                pastEnds++;
                return;
              }
              update(() => page = to);
            },
            onPastEnd: (_) {},
            onPageChanged: (_) {},
            onToggleControls: () {},
            onAnnotate: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  double down(WidgetTester tester) => -tester
      .widget<InteractiveViewer>(find.byType(InteractiveViewer).first)
      .transformationController!
      .value
      .getTranslation()
      .y
      .roundToDouble();

  /// To the bottom of the page showing.
  Future<void> bottom(WidgetTester tester) async {
    view.currentState!.pageEdge(1);
    await tester.pumpAndSettle();
    expect(down(tester), 900);
  }

  Future<void> slideOn(WidgetTester tester, int dir) async {
    view.currentState!.step(dir);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 40));
  }

  testWidgets('Next while a tall page slides in goes down that page', (
    tester,
  ) async {
    await pump(tester, [
      [800, 800, 800],
    ]);
    // One turn down the page, to compare.
    view.currentState!.step(1);
    await tester.pumpAndSettle();
    final one = down(tester);
    expect(one, greaterThan(100));

    await bottom(tester);
    await slideOn(tester, 1);
    view.currentState!.step(1);
    await tester.pumpAndSettle();
    expect((page, down(tester)), (1, one));
  });

  testWidgets('three quick presses each count', (tester) async {
    await pump(tester, [
      [800, 800, 800],
    ]);
    view.currentState!.step(1);
    await tester.pumpAndSettle();
    view.currentState!.step(1);
    await tester.pumpAndSettle();
    final two = down(tester);

    await bottom(tester);
    for (var i = 0; i < 3; i++) {
      view.currentState!.step(1);
    }
    await tester.pumpAndSettle();
    expect((page, down(tester)), (1, two));
  });

  testWidgets('Back while a tall page slides in goes back a page', (
    tester,
  ) async {
    await pump(tester, [
      [800, 800, 800],
    ]);
    await bottom(tester);
    await slideOn(tester, 1);
    view.currentState!.step(-1);
    await tester.pumpAndSettle();
    expect((page, down(tester)), (0, 0));
  });

  testWidgets('the last page is stepped down before the end', (tester) async {
    await pump(tester, [
      [800, 800],
    ]);
    await bottom(tester);
    await slideOn(tester, 1);
    view.currentState!.step(1);
    await tester.pumpAndSettle();
    expect((page, pastEnds), (1, 0));
    expect(down(tester), greaterThan(100));
    await bottom(tester);
    view.currentState!.step(1);
    await tester.pumpAndSettle();
    expect((page, pastEnds), (1, 1));
  });

  testWidgets('quick turns still go over pages that show whole', (
    tester,
  ) async {
    await pump(tester, [
      [300, 300, 300, 300, 300],
    ]);
    for (var i = 0; i < 3; i++) {
      view.currentState!.step(1);
    }
    await tester.pumpAndSettle();
    expect(page, 3);
  });

  testWidgets('Next into the next piece goes down its first page, Back '
      'stays', (tester) async {
    await pump(tester, [
      [800],
      [800, 800],
    ]);
    await bottom(tester);
    await slideOn(tester, 1);
    view.currentState!.step(-1);
    await tester.pumpAndSettle();
    expect((piece, down(tester)), (0, 900));

    await slideOn(tester, 1);
    view.currentState!.step(1);
    await tester.pumpAndSettle();
    expect((piece, page), (1, 0));
    expect(down(tester), greaterThan(100));
  });
}
