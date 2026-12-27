import 'package:encore_sheets/features/reader/marks/link_look.dart';
import 'package:encore_sheets/features/reader/marks/link_marker.dart';
import 'package:encore_sheets/features/reader/marks/mark_chip.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  for (final (name, mark) in [
    (
      'button',
      (int flash) => MarkChip(
        icon: Icons.timer,
        label: 'x',
        color: Colors.blue,
        scale: 1,
        onTap: () {},
        flash: flash,
      ),
    ),
    (
      'jump',
      (int flash) => LinkMarker(
        color: Colors.blue,
        number: 1,
        radius: 12,
        look: LinkLook.shared,
        flash: flash,
      ),
    ),
  ]) {
    testWidgets("a $name flashes when it's run, not when the next one is", (
      tester,
    ) async {
      Future<void> pump(int flash) =>
          tester.pumpWidget(MaterialApp(home: Center(child: mark(flash))));
      await pump(0);
      await tester.pumpAndSettle();
      await pump(1);
      await tester.pump(const Duration(milliseconds: 50));
      expect(tester.hasRunningAnimations, isTrue);
      await tester.pumpAndSettle();
      await pump(0);
      await tester.pump(const Duration(milliseconds: 50));
      expect(tester.hasRunningAnimations, isFalse);
      // Run again.
      await pump(3);
      await tester.pump(const Duration(milliseconds: 50));
      expect(tester.hasRunningAnimations, isTrue);
      await tester.pumpAndSettle();
    });
  }
}
