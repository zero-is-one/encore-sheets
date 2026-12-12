import 'package:encore_sheets/core/widgets/encore_switch.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('a switch is toggled for screen readers and Space flips it', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    var on = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: StatefulBuilder(
              builder: (context, setState) => EncoreSwitch(
                value: on,
                label: 'Labels',
                onTap: () => setState(() => on = !on),
              ),
            ),
          ),
        ),
      ),
    );
    expect(
      tester.getSemantics(find.byType(EncoreSwitch)),
      isSemantics(
        label: 'Labels',
        hasToggledState: true,
        isToggled: false,
        hasTapAction: true,
      ),
    );

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();
    expect(on, isTrue);
    expect(
      tester.getSemantics(find.byType(EncoreSwitch)),
      isSemantics(isToggled: true),
    );
    handle.dispose();
  });
}
