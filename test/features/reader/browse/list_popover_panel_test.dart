import 'package:encore_sheets/core/widgets/encore_widgets.dart';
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

  testWidgets('a short list ends the panel under its last row', (
    tester,
  ) async {
    // Header 20 + 50 + 16, then the list, inside a 1px border.
    expect(await panelHeight(tester, 100), 20 + 50 + 16 + 100 + 2);
  });

  testWidgets('a long list stops the panel above the bottom edge', (
    tester,
  ) async {
    expect(await panelHeight(tester, 5000), 900 - 16);
  });
}
