import 'package:encore_sheets/features/reader/marks/placing_tap_catcher.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Future<List<Offset>> _catcher(WidgetTester tester) async {
  final placed = <Offset>[];
  await tester.pumpWidget(
    MaterialApp(
      home: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(
          width: 400,
          height: 400,
          child: PlacingTapCatcher(onPlace: placed.add),
        ),
      ),
    ),
  );
  return placed;
}

void main() {
  testWidgets('one finger places where it lifts, after sliding', (
    tester,
  ) async {
    final placed = await _catcher(tester);
    final g = await tester.startGesture(const Offset(100, 300));
    await tester.pump();
    expect(find.byType(RawMagnifier), findsOneWidget);
    await g.moveTo(const Offset(200, 200));
    await tester.pump();
    await g.up();
    await tester.pump();
    expect(find.byType(RawMagnifier), findsNothing);
    expect(placed, [const Offset(0.5, 0.5)]);
  });

  testWidgets('a second finger places nothing', (tester) async {
    final placed = await _catcher(tester);
    final a = await tester.startGesture(const Offset(100, 300));
    final b = await tester.startGesture(const Offset(300, 300));
    await tester.pump();
    expect(find.byType(RawMagnifier), findsNothing);
    await b.up();
    await a.up();
    expect(placed, isEmpty);
  });
}
