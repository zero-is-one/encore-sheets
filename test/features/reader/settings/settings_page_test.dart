import 'package:encore_sheets/features/reader/settings/settings_split_view.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/localized_app.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets('an open page replaces the rows; back closes it', (tester) async {
    var closed = false;
    await tester.pumpWidget(
      LocalizedApp(
        home: Scaffold(
          body: SizedBox(
            width: 600,
            child: SingleChildScrollView(
              child: SettingsSplitView(
                sections: const [
                  SettingsSection(
                    icon: TablerIcons.brush,
                    title: 'Annotation',
                    rows: [Text('Stylus row')],
                  ),
                ],
                page: (title: 'Stylus', body: const Text('Pressure')),
                onClosePage: () => closed = true,
                onClose: () {},
              ),
            ),
          ),
        ),
      ),
    );
    expect(find.text('Pressure'), findsOneWidget);
    expect(find.text('Stylus row'), findsNothing);
    // The back row is named after the category.
    await tester.tap(find.text('Annotation').last);
    expect(closed, isTrue);
  });
}
