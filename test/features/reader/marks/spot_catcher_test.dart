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

  testWidgets('a finger on each of two pages is no tap on either', (
    tester,
  ) async {
    final spots = <Offset>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Row(
          children: [
            for (var i = 0; i < 2; i++)
              Expanded(child: SpotCatcher(onSpot: spots.add)),
          ],
        ),
      ),
    );
    final a = await tester.startGesture(const Offset(200, 300));
    final b = await tester.startGesture(const Offset(600, 300));
    await tester.pump();
    await a.moveBy(const Offset(-10, 0));
    await b.moveBy(const Offset(10, 0));
    await a.up();
    await b.up();
    expect(spots, isEmpty);
    await tester.tapAt(const Offset(600, 300));
    await tester.tapAt(const Offset(200, 300));
    expect(spots, hasLength(2));
  });

  testWidgets('a finger lifted once the page has gone does nothing', (
    tester,
  ) async {
    final spots = <Offset>[];
    await tester.pumpWidget(MaterialApp(home: SpotCatcher(onSpot: spots.add)));
    final g = await tester.startGesture(const Offset(200, 300));
    await tester.pump();
    await tester.pumpWidget(const SizedBox());
    await g.up();
    expect(tester.takeException(), isNull);
    expect(spots, isEmpty);
  });
}
