import 'package:encore_sheets/features/reader/marks/spot_catcher.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('a tap reports its spot; a swipe reports nothing', (
    tester,
  ) async {
    final spots = <Offset>[];
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: SizedBox(
            width: 400,
            height: 400,
            child: SpotCatcher(onSpot: spots.add),
          ),
        ),
      ),
    );
    final box = tester.getTopLeft(find.byType(SpotCatcher));
    await tester.tapAt(box + const Offset(100, 200));
    expect(spots.single.dx, closeTo(0.25, 1e-6));
    expect(spots.single.dy, closeTo(0.5, 1e-6));
    await tester.dragFrom(box + const Offset(300, 300), const Offset(-200, 0));
    expect(spots, hasLength(1));
  });
}
