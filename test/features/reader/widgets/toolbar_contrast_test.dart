import 'package:encore_sheets/core/theme/encore_colors.dart';
import 'package:encore_sheets/core/theme/high_contrast_scope.dart';
import 'package:encore_sheets/core/widgets/encore_widgets.dart';
import 'package:encore_sheets/features/reader/practice/practice_tools.dart';
import 'package:encore_sheets/features/reader/widgets/practice_button.dart';
import 'package:encore_sheets/features/reader/widgets/toolbar_button.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/localized_app.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  tearDown(() => EncoreColors.highContrast = false);

  testWidgets('Higher contrast reaches the toolbar icons at once', (
    tester,
  ) async {
    final tools = PracticeTools();
    addTearDown(tools.dispose);
    final bar = Scaffold(
      body: Row(
        children: [
          ToolbarButton(
            icon: TablerIcons.search,
            tooltip: 'Find',
            onTap: () {},
          ),
          PracticeButton(
            metronome: tools.metronome,
            tools: tools,
            active: false,
            onTap: () {},
          ),
        ],
      ),
    );
    for (final on in [false, true, false]) {
      await tester.pumpWidget(
        LocalizedApp(
          home: MediaQuery(
            data: MediaQueryData(highContrast: on),
            child: HighContrastScope(child: bar),
          ),
        ),
      );
      await tester.pump();
      expect(EncoreColors.highContrast, on);
      expect(
        [
          for (final i in tester.widgetList<AppIcon>(find.byType(AppIcon)))
            i.color,
        ],
        [EncoreColors.textPrimary, EncoreColors.textPrimary],
      );
    }
  });
}
