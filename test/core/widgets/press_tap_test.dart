import 'package:encore_sheets/core/widgets/press_tap.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Future<List<String>> _pump(WidgetTester tester) async {
  final pressed = <String>[];
  await tester.pumpWidget(
    MaterialApp(
      home: Center(
        child: PressTap(
          onPress: () => pressed.add('press'),
          child: const SizedBox.square(dimension: 40),
        ),
      ),
    ),
  );
  return pressed;
}

void main() {
  testWidgets('acts on the press, once, before the finger lifts', (
    tester,
  ) async {
    final pressed = await _pump(tester);

    final finger = await tester.startGesture(
      tester.getCenter(find.byType(PressTap)),
    );
    expect(pressed, ['press']);
    await finger.up();
    expect(pressed, ['press']);
  });

  testWidgets('a right click does nothing', (tester) async {
    final pressed = await _pump(tester);

    final mouse = await tester.startGesture(
      tester.getCenter(find.byType(PressTap)),
      kind: PointerDeviceKind.mouse,
      buttons: kSecondaryMouseButton,
    );
    await mouse.up();
    expect(pressed, isEmpty);
  });

  testWidgets('Enter presses it once focused', (tester) async {
    final pressed = await _pump(tester);

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(pressed, ['press']);
  });
}
