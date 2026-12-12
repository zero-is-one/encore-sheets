import 'package:encore_sheets/core/widgets/encore_widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _app(Widget child) =>
    MaterialApp(home: Scaffold(body: Center(child: child)));

void main() {
  testWidgets('a small Tap takes taps just outside it', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      _app(
        Tap(
          onTap: () => taps++,
          child: const SizedBox.square(dimension: 24),
        ),
      ),
    );
    final box = tester.getRect(find.byType(Tap));
    // 8 px outside: inside 44 × 44, outside the 24 px drawing.
    await tester.tapAt(box.centerRight + const Offset(8, 0));
    expect(taps, 1);
    // 14 px outside: past 44 × 44.
    await tester.tapAt(box.centerRight + const Offset(14, 0));
    expect(taps, 1);
  });

  testWidgets('it never takes a tap that lands on a neighbour', (
    tester,
  ) async {
    final taps = <String>[];
    Widget button(String name) => Tap(
      onTap: () => taps.add(name),
      child: const SizedBox.square(dimension: 24),
    );
    await tester.pumpWidget(
      _app(
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [button('a'), const SizedBox(width: 4), button('b')],
        ),
      ),
    );
    final a = tester.getRect(find.byType(Tap).first);
    final b = tester.getRect(find.byType(Tap).last);
    // On a's right edge: within b's 44 px square, but a's.
    await tester.tapAt(a.centerRight - const Offset(2, 0));
    // In the gap: free space, someone's.
    await tester.tapAt(Offset(a.right + 2, a.center.dy));
    // On b's left edge.
    await tester.tapAt(b.centerLeft + const Offset(2, 0));
    expect(taps.first, 'a');
    expect(taps.length, 3);
    expect(taps.last, 'b');
  });
}
