import 'package:encore_sheets/core/theme/encore_colors.dart';
import 'package:encore_sheets/core/widgets/encore_widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _pump(WidgetTester tester, Widget child) => tester.pumpWidget(
  MaterialApp(
    home: Scaffold(body: Center(child: child)),
  ),
);

void main() {
  testWidgets('Tap with no onTap is disabled for screen readers', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await _pump(tester, const Tap(child: Text('Go')));
    expect(
      tester.getSemantics(find.text('Go')),
      isNot(isSemantics(isEnabled: true)),
    );
    await _pump(tester, Tap(onTap: () {}, child: const Text('Go')));
    expect(
      tester.getSemantics(find.text('Go')),
      isSemantics(isEnabled: true, hasTapAction: true),
    );
    handle.dispose();
  });

  testWidgets('an icon-only button is named for screen readers', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await _pump(
      tester,
      Tap(
        onTap: () {},
        semanticLabel: 'Add',
        child: const SizedBox.square(dimension: 24),
      ),
    );
    expect(
      tester.getSemantics(find.bySemanticsLabel('Add')),
      isSemantics(label: 'Add', isButton: true),
    );
    await _pump(
      tester,
      RoundIconButton(icon: Icons.close, tooltip: 'Close', onTap: () {}),
    );
    expect(find.byTooltip('Close'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('a disabled AmberButton turns neutral gray', (tester) async {
    await _pump(tester, const AmberButton(label: 'Import'));
    final text = tester.widget<Text>(find.text('Import'));
    expect(text.style?.color, EncoreColors.disabledText);
    final ink = tester.widget<Ink>(find.byType(Ink));
    expect(
      (ink.decoration! as BoxDecoration).color,
      EncoreColors.disabledFill,
    );
  });

  testWidgets('a disabled SoftButton turns neutral gray', (tester) async {
    await _pump(tester, const SoftButton(label: 'Join', active: true));
    final text = tester.widget<Text>(find.text('Join'));
    expect(text.style?.color, EncoreColors.disabledText);
  });
}
