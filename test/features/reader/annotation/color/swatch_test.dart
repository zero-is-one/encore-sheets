import 'package:encore_sheets/features/reader/annotation/drawing_presets.dart';
import 'package:encore_sheets/features/reader/annotation/rail/option_parts.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../helpers/localized_app.dart';

void main() {
  testWidgets('the chosen swatch shows a check and says its color name', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    Color picked = penColors[2];
    await tester.pumpWidget(
      LocalizedApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => OptionColors(
              colors: [...penColors, const Color(0xFF123456)],
              selected: picked,
              onPick: (c) => setState(() => picked = c!),
            ),
          ),
        ),
      ),
    );
    expect(find.byIcon(TablerIcons.check), findsOneWidget);
    expect(
      tester.getSemantics(find.bySemanticsLabel('Red')),
      matchesSemantics(
        label: 'Red',
        isButton: true,
        hasSelectedState: true,
        isSelected: true,
        hasTapAction: true,
      ),
    );
    expect(
      tester.getSemantics(find.bySemanticsLabel('Blue')),
      matchesSemantics(
        label: 'Blue',
        isButton: true,
        hasSelectedState: true,
        hasTapAction: true,
      ),
    );
    expect(find.bySemanticsLabel('Custom color'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Blue'));
    await tester.pump();
    expect(picked, penColors[3]);
    expect(
      tester.getSemantics(find.bySemanticsLabel('Blue')),
      matchesSemantics(
        label: 'Blue',
        isButton: true,
        hasSelectedState: true,
        isSelected: true,
        hasTapAction: true,
      ),
    );
    handle.dispose();
  });
}
