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
}
