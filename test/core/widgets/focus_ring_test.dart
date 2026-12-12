import 'package:encore_sheets/core/widgets/encore_widgets.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Whether the ring painter is on (the [FocusRing]'s own CustomPaint).
bool _ringShown(WidgetTester tester) {
  final paint = tester.widget<CustomPaint>(
    find
        .descendant(
          of: find.byType(FocusRing),
          matching: find.byType(CustomPaint),
        )
        .first,
  );
  return paint.foregroundPainter != null;
}

void main() {
  testWidgets('keyboard focus shows the ring; a tap does not', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: Tap(
              onTap: () {},
              child: const SizedBox.square(dimension: 40),
            ),
          ),
        ),
      ),
    );
    expect(_ringShown(tester), isFalse);

    await tester.tap(find.byType(Tap));
    await tester.pump();
    expect(_ringShown(tester), isFalse);

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(_ringShown(tester), isTrue);
  });
}
