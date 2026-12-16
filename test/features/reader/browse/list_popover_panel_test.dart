import 'package:encore_sheets/core/widgets/encore_widgets.dart';
import 'package:encore_sheets/features/reader/browse/floating_header.dart';
import 'package:encore_sheets/features/reader/browse/list_popover_panel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('the index rail sits under the header from the first frame', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    const rail = Key('rail');

    // One frame only: no settling, so a rail placed a frame late would
    // be missing here.
    await tester.pumpWidget(
      const MaterialApp(
        home: Align(
          alignment: Alignment.topLeft,
          child: ListPopoverPanel(
            top: 0,
            header: SizedBox(height: 50),
            list: SliverToBoxAdapter(child: SizedBox(height: 2000)),
            rail: SizedBox.expand(key: rail),
            railWidth: 20,
          ),
        ),
      ),
    );

    // The header starts 20 down; the rail 8 below its end.
    expect(tester.getTopLeft(find.byKey(rail)).dy, 20 + 50 + 8);
  });

  Future<double> panelHeight(WidgetTester tester, double listHeight) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Align(
          alignment: Alignment.topLeft,
          child: ListPopoverPanel(
            top: 0,
            header: const SizedBox(height: 50),
            list: SliverToBoxAdapter(child: SizedBox(height: listHeight)),
          ),
        ),
      ),
    );
    return tester.getSize(find.byType(FrostedPanel)).height;
  }

  testWidgets('a short list ends the panel under its last row', (tester) async {
    // Header 20 + 50 + 16, then the list, inside a 1px border.
    expect(await panelHeight(tester, 100), 20 + 50 + 16 + 100 + 2);
  });

  testWidgets('a long list stops the panel above the bottom edge', (
    tester,
  ) async {
    expect(await panelHeight(tester, 5000), 900 - 16);
  });

  group('the header', () {
    const key = Key('header');
    final scroll = ScrollController();
    final away = FloatingHeaderController();

    Future<void> pumpList(WidgetTester tester, {double height = 50}) async {
      tester.view.physicalSize = const Size(1200, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: Align(
            alignment: Alignment.topLeft,
            child: ListPopoverPanel(
              top: 0,
              controller: scroll,
              headerController: away,
              header: SizedBox(key: key, height: height),
              list: const SliverToBoxAdapter(child: SizedBox(height: 5000)),
            ),
          ),
        ),
      );
    }

    // 20 down inside the panel's 1px border, when it shows.
    double top(WidgetTester tester) =>
        tester.getTopLeft(find.byKey(key, skipOffstage: false)).dy;
    const shown = 21.0;
    const hidden = shown - (20 + 50 + 16);

    Future<void> drag(WidgetTester tester, double by) async {
      // Slow, so it stops where the finger does.
      await tester.timedDragFrom(
        const Offset(300, 500),
        Offset(0, by),
        const Duration(seconds: 2),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('hides going down and comes back on the way up', (
      tester,
    ) async {
      await pumpList(tester);
      expect(top(tester), shown);
      await drag(tester, -400);
      expect(top(tester), hidden);
      // Part way in, it finishes opening; the list is still far down.
      await drag(tester, 50);
      expect(top(tester), shown);
      expect(scroll.offset, greaterThan(200));
      // And part way out, it finishes closing.
      await drag(tester, -50);
      expect(top(tester), hidden);
    });

    testWidgets('is put away after a jump, up or down', (tester) async {
      await pumpList(tester);
      await drag(tester, -400);
      await drag(tester, 100);
      expect(top(tester), shown);
      scroll.jumpTo(150);
      away.hide();
      await tester.pumpAndSettle();
      expect(top(tester), hidden);
      scroll.jumpTo(0);
      await tester.pumpAndSettle();
      expect(top(tester), shown);
    });

    testWidgets('stays hidden when it gets taller', (tester) async {
      await pumpList(tester);
      await drag(tester, -400);
      await pumpList(tester, height: 90);
      expect(top(tester), hidden - 40);
    });
  });
}
