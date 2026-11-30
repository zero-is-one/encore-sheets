import 'package:encore_sheets/features/reader/settings/settings_split_view.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/localized_app.dart';

final _sections = <SettingsSection>[
  const SettingsSection(
    icon: TablerIcons.adjustments,
    title: 'General',
    rows: [Text('Lock')],
  ),
  const SettingsSection(
    icon: TablerIcons.brush,
    title: 'Annotation',
    rows: [Text('Stylus')],
  ),
];

Future<void> _pump(WidgetTester tester, double width) => tester.pumpWidget(
  LocalizedApp(
    home: Scaffold(
      body: Center(
        child: SizedBox(
          width: width,
          child: SingleChildScrollView(
            child: SettingsSplitView(sections: _sections),
          ),
        ),
      ),
    ),
  ),
);

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets('wide: the sidebar switches the category beside it', (
    tester,
  ) async {
    await _pump(tester, 600);
    expect(find.text('Lock'), findsOneWidget);
    expect(find.text('Stylus'), findsNothing);
    await tester.tap(find.text('Annotation'));
    await tester.pump();
    expect(find.text('Stylus'), findsOneWidget);
    expect(find.text('Lock'), findsNothing);
    expect(find.text('General'), findsOneWidget);
  });

  testWidgets('narrow: tap into a category and back', (tester) async {
    await _pump(tester, 360);
    expect(find.text('Lock'), findsNothing);
    await tester.tap(find.text('Annotation'));
    await tester.pump();
    expect(find.text('Stylus'), findsOneWidget);
    expect(find.text('General'), findsNothing);
    await tester.tap(find.text('All settings'));
    await tester.pump();
    expect(find.text('General'), findsOneWidget);
    expect(find.text('Stylus'), findsNothing);
  });
}
