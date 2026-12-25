import 'dart:math' as math;

import 'package:encore_sheets/features/reader/reader_models.dart';
import 'package:encore_sheets/features/reader/score_view/reflow_layout.dart';
import 'package:encore_sheets/features/reader/score_view/score_layout.dart';
import 'package:encore_sheets/features/reader/score_view/score_view.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../../helpers/localized_app.dart';

class _Document extends Fake implements PdfDocument {
  _Document(int count, double width, double height)
    : pages = List.generate(count, (_) => _Page(width, height));

  @override
  final List<PdfPage> pages;
}

class _Token implements PdfPageRenderCancellationToken {
  @override
  bool isCanceled = false;
  @override
  void cancel() => isCanceled = true;
}

/// A page that never finishes drawing.
class _Page extends Fake implements PdfPage {
  _Page(this.width, this.height);

  @override
  final double width;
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

void main() {
  late GlobalKey<ScoreViewState> key;
  late List<int> pages;
  late int turns;

  setUp(() {
    key = GlobalKey();
    pages = [];
    turns = 0;
  });

  Widget view(
    PdfDocument document, {
    int page = 0,
    bool scroll = false,
    ScoreLayout layout = const ScoreLayout(),
    List<ReflowZone>? reflow,
    Rect? crop,
    VoidCallback? onStylusMarkup,
  }) => LocalizedApp(
    home: ScoreView(
      key: key,
      document: document,
      page: page,
      direction: 1,
      jumped: true,
      twoUp: false,
      scrollMode: scroll,
      layout: layout,
      pageCrop: (_) => (rect: crop, angle: 0),
      reflow: reflow,
      paper: Paper.white,
      prefs: ReaderPrefs(),
      enabled: true,
      onTurn: (_) => turns++,
      onPastEnd: (_) {},
      onPageChanged: pages.add,
      onToggleControls: () {},
      onAnnotate: () {},
      onStylusMarkup: onStylusMarkup,
    ),
  );

  void size(WidgetTester tester, Size size) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  testWidgets('short last pages become current at the end of the scroll', (
    tester,
  ) async {
    size(tester, const Size(800, 1280));
    final document = _Document(6, 1200, 800);
    await tester.pumpWidget(view(document, scroll: true));
    await tester.pump();
    final position = tester
        .state<ScrollableState>(find.byType(Scrollable))
        .position;
    position.jumpTo(position.maxScrollExtent);
    await tester.pump();
    expect(pages.last, 5);
  });

  testWidgets('a jump to a short last page stays on it', (tester) async {
    size(tester, const Size(800, 1280));
    final document = _Document(6, 1200, 800);
    for (final page in [5, 4]) {
      pages.clear();
      key = GlobalKey();
      await tester.pumpWidget(view(document, scroll: true));
      await tester.pump();
      await tester.pumpWidget(view(document, page: page, scroll: true));
      await tester.pumpAndSettle();
      expect(pages.where((p) => p != page), isEmpty);
    }
  });

  testWidgets('a tall page keeps its place when the window is resized', (
    tester,
  ) async {
    size(tester, const Size(1200, 700));
    final document = _Document(3, 600, 800);
    const layout = ScoreLayout(fit: FitMode.width, tallPage: true);
    double down() {
      final m = tester
          .widget<InteractiveViewer>(find.byType(InteractiveViewer).first)
          .transformationController!
          .value;
      return -m.getTranslation().y;
    }

    await tester.pumpWidget(view(document, layout: layout));
    await tester.pumpAndSettle();
    expect(down(), 0);
    key.currentState!.step(1);
    await tester.pumpAndSettle();
    final before = down();
    expect(before, greaterThan(100));
    expect(turns, 0);

    tester.view.physicalSize = const Size(1000, 700);
    await tester.pumpAndSettle();
    // As far down the page as before: it's drawn 1000 wide, not 1200.
    expect(down(), closeTo(before * 1000 / 1200, 1));

    // Going to the page it's on already: back to its top.
    key.currentState!.showTop(0);
    tester.binding.scheduleFrame();
    await tester.pumpAndSettle();
    expect(down(), 0);

    // Another page still starts at its top.
    await tester.pumpWidget(view(document, page: 1, layout: layout));
    await tester.pumpAndSettle();
    expect(down(), 0);
  });

  testWidgets('a crop undone fits the page to the width again', (tester) async {
    size(tester, const Size(1200, 700));
    final document = _Document(3, 600, 800);
    const layout = ScoreLayout(fit: FitMode.width, tallPage: true);
    Matrix4 zoom() => tester
        .widget<InteractiveViewer>(find.byType(InteractiveViewer).first)
        .transformationController!
        .value;
    await tester.pumpWidget(view(document, layout: layout));
    await tester.pumpAndSettle();
    final whole = zoom().getMaxScaleOnAxis();
    key = GlobalKey();
    const crop = Rect.fromLTRB(0.2, 0, 0.8, 1);
    await tester.pumpWidget(view(document, layout: layout, crop: crop));
    await tester.pumpAndSettle();
    expect(zoom().getMaxScaleOnAxis(), greaterThan(whole + 0.1));
    key.currentState!.step(1);
    await tester.pumpAndSettle();
    // 2667 px tall cropped, 1600 whole.
    final down = -zoom().getTranslation().y / (1200 / 0.45);
    expect(down, greaterThan(0.1));
    await tester.pumpWidget(view(document, layout: layout));
    await tester.pumpAndSettle();
    expect(zoom().getMaxScaleOnAxis(), closeTo(whole, 0.001));
    expect(-zoom().getTranslation().y, closeTo(math.min(down * 1600, 900), 1));
  });

  testWidgets('scrolling keeps its place when a crop is undone', (
    tester,
  ) async {
    size(tester, const Size(800, 1200));
    final document = _Document(20, 600, 800);
    const crop = Rect.fromLTRB(0, 0, 1, 0.5);
    ScrollPosition list() =>
        tester.state<ScrollableState>(find.byType(Scrollable)).position;
    await tester.pumpWidget(view(document, scroll: true, page: 10, crop: crop));
    await tester.pumpAndSettle();
    // Cropped, a page is 533 px tall and 12 from the next; whole, 1067.
    expect(list().pixels, closeTo(10 * (800 / 1.5 + 12), 1));
    await tester.pumpWidget(view(document, scroll: true, page: 10));
    await tester.pumpAndSettle();
    expect(list().pixels, closeTo(10 * (800 / 0.75 + 12), 1));
    expect(pages.where((p) => p != 10), isEmpty);
    // Built again at the same heights: a scroll under way goes on.
    list().jumpTo(5000);
    await tester.pumpWidget(view(document, scroll: true, page: pages.last));
    await tester.pumpAndSettle();
    expect(list().pixels, 5000);
  });

  testWidgets("a trackpad's swipe turns the page, its pinch doesn't", (
    tester,
  ) async {
    size(tester, const Size(1200, 800));
    final document = _Document(5, 600, 800);
    Future<void> gesture({double scale = 1}) async {
      final g = await tester.createGesture(kind: PointerDeviceKind.trackpad);
      await g.panZoomStart(const Offset(600, 400));
      for (var i = 1; i <= 10; i++) {
        await g.panZoomUpdate(
          const Offset(600, 400),
          pan: Offset(-50.0 * i, 0),
          // Back at 1 by the end: a pinch all the same.
          scale: i < 10 ? scale : 1,
        );
        await tester.pump(const Duration(milliseconds: 16));
      }
      await g.panZoomEnd();
      await tester.pumpAndSettle();
    }

    await tester.pumpWidget(view(document, page: 1));
    await tester.pumpAndSettle();
    await gesture(scale: 1.3);
    expect(turns, 0);
    await gesture();
    expect(turns, 1);
  });

  testWidgets('quick Reflow turns add up', (tester) async {
    size(tester, const Size(800, 600));
    final document = _Document(100, 600, 800);
    await tester.pumpWidget(
      view(
        document,
        scroll: true,
        reflow: [
          for (var i = 0; i < 100; i++)
            (page: i, rect: const Rect.fromLTRB(0, 0.1, 1, 0.3)),
        ],
      ),
    );
    await tester.pumpAndSettle();
    double offset() => tester
        .stateList<ScrollableState>(find.byType(Scrollable))
        .map((s) => s.position.pixels)
        .reduce((a, b) => a > b ? a : b);
    expect(offset(), 0);
    key.currentState!.step(1);
    await tester.pump(const Duration(milliseconds: 60));
    key.currentState!.step(1);
    await tester.pumpAndSettle();
    expect(offset(), closeTo(800, 1));
  });

  testWidgets('a page much narrower than the window still fits its width', (
    tester,
  ) async {
    size(tester, const Size(1800, 400));
    final document = _Document(3, 600, 800);
    const layout = ScoreLayout(fit: FitMode.width, tallPage: true);
    await tester.pumpWidget(view(document, layout: layout));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final zoom = tester.widget<InteractiveViewer>(
      find.byType(InteractiveViewer).first,
    );
    final scale = zoom.transformationController!.value.getMaxScaleOnAxis();
    expect(scale, closeTo(6, 0.01));
    // Room to zoom in from there: a pinch doesn't drop it smaller.
    expect(zoom.maxScale, greaterThan(scale));
  });

  testWidgets('the stylus starts markup with either end', (tester) async {
    size(tester, const Size(800, 600));
    var started = 0;
    await tester.pumpWidget(
      view(_Document(3, 600, 800), onStylusMarkup: () => started++),
    );
    await tester.pumpAndSettle();
    for (final kind in [
      PointerDeviceKind.stylus,
      PointerDeviceKind.invertedStylus,
    ]) {
      started = 0;
      final pen = await tester.startGesture(const Offset(400, 300), kind: kind);
      await pen.up();
      await tester.pumpAndSettle();
      expect(started, 1);
    }
  });
}
