import 'package:encore_sheets/core/pdf/page_renders.dart';
import 'package:encore_sheets/core/pdf/page_sharpness.dart';
import 'package:encore_sheets/features/reader/reader_models.dart';
import 'package:encore_sheets/features/reader/score_view/reflow_layout.dart';
import 'package:encore_sheets/features/reader/score_view/score_view.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../../helpers/localized_app.dart';

class _Document extends Fake implements PdfDocument {
  @override
  final List<PdfPage> pages = List.generate(100, (_) => _Page());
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

void main() {
  final document = _Document();
  testWidgets('only asks for neighbours beyond the draw window', (
    tester,
  ) async {
    final requests = <(int, int)>[];
    Widget view(int page) => LocalizedApp(
      home: ScoreView(
        document: document,
        page: page,
        direction: 1,
        jumped: false,
        twoUp: false,
        scrollMode: false,
        paper: Paper.white,
        prefs: ReaderPrefs(),
        enabled: true,
        onTurn: (_) {},
        onPastEnd: (_) {},
        onPageChanged: (_) {},
        onToggleControls: () {},
        onAnnotate: () {},
        renderNeighbours: (dir, count) {
          requests.add((dir, count));
          return [];
        },
      ),
    );
    await tester.pumpWidget(view(50));
    expect(requests, isEmpty);
    await tester.pumpWidget(view(98));
    expect(requests, [(1, 1)]);
  });

  testWidgets('cached scroll pages change priority at viewport edges', (
    tester,
  ) async {
    await tester.pumpWidget(
      LocalizedApp(
        home: ScoreView(
          document: document,
          page: 0,
          direction: 1,
          jumped: false,
          twoUp: false,
          scrollMode: true,
          paper: Paper.white,
          prefs: ReaderPrefs(),
          enabled: true,
          onTurn: (_) {},
          onPastEnd: (_) {},
          onPageChanged: (_) {},
          onToggleControls: () {},
          onAnnotate: () {},
        ),
      ),
    );
    final position = tester
        .state<ScrollableState>(find.byType(Scrollable))
        .position;
    List<PageRenderDemand> demands() => tester
        .widgetList<PageSharpness>(
          find.byType(PageSharpness, skipOffstage: false),
        )
        .map((s) => s.demand)
        .toList();
    position.jumpTo(400);
    await tester.pump();
    expect(demands(), [PageRenderDemand.visible, PageRenderDemand.incoming]);
    position.jumpTo(700);
    await tester.pump();
    expect(demands(), [PageRenderDemand.visible, PageRenderDemand.visible]);
    position.jumpTo(1200);
    await tester.pump();
    expect(demands(), [PageRenderDemand.nearby, PageRenderDemand.visible]);
    position.jumpTo(1180);
    await tester.pump();
    expect(demands(), [PageRenderDemand.incoming, PageRenderDemand.visible]);
  });

  final zones = <ReflowZone>[
    for (var i = 0; i < 100; i++)
      (page: i, rect: const Rect.fromLTRB(0, 0.1, 1, 0.3)),
  ];

  for (final reflow in [false, true]) {
    final name = reflow ? 'Reflow' : 'Scroll';

    /// The scroll offsets just after page 81 is asked for, and once
    /// everything has settled.
    Future<(double, double)> goFar(
      WidgetTester tester, {
      required bool jumped,
      double? landing,
    }) async {
      final key = GlobalKey<ScoreViewState>();
      final pages = <int>[];
      Widget view(int page) => LocalizedApp(
        home: ScoreView(
          key: key,
          document: document,
          page: page,
          direction: 1,
          jumped: jumped,
          twoUp: false,
          scrollMode: true,
          reflow: reflow ? zones : null,
          paper: Paper.white,
          prefs: ReaderPrefs(),
          enabled: true,
          onTurn: (_) {},
          onPastEnd: (_) {},
          onPageChanged: pages.add,
          onToggleControls: () {},
          onAnnotate: () {},
        ),
      );
      double offset() => tester
          .stateList<ScrollableState>(find.byType(Scrollable))
          .map((s) => s.position.pixels)
          .reduce((a, b) => a > b ? a : b);

      await tester.pumpWidget(view(0));
      await tester.pump();
      if (landing != null) {
        key.currentState!.showPoint(80, landing, jump: jumped);
      }
      await tester.pumpWidget(view(80));
      await tester.pump();
      await tester.pump();
      final first = offset();
      await tester.pump(const Duration(seconds: 1));
      await tester.pump();
      // A jump passes no page on its way.
      if (jumped) expect(pages.where((p) => p != 80), isEmpty);
      return (first, offset());
    }

    testWidgets('$name: a jump goes straight to its page', (tester) async {
      final (first, settled) = await goFar(tester, jumped: true);
      expect(first, greaterThan(1000));
      expect(first, settled);
    });

    if (!reflow) {
      testWidgets('$name: a link jumps straight to its landing', (
        tester,
      ) async {
        final (top, _) = await goFar(tester, jumped: true);
        await tester.pumpWidget(const SizedBox());
        final (first, settled) = await goFar(
          tester,
          jumped: true,
          landing: 0.5,
        );
        expect(first, greaterThan(top));
        expect(first, settled);
      });
    }

    testWidgets('$name: other page changes still glide', (tester) async {
      final (first, settled) = await goFar(tester, jumped: false);
      expect(first, lessThan(settled));
    });
  }
}
