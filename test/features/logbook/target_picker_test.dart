import 'package:encore_sheets/features/logbook/logbook_models.dart';
import 'package:encore_sheets/features/logbook/widgets/target_picker.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/localized_app.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  Future<List<String?>> pump(WidgetTester tester, int targets) async {
    final picked = <String?>[];
    await tester.pumpWidget(
      LocalizedApp(
        home: Scaffold(
          body: TargetPicker(
            label: 'About',
            allLabel: 'All practice',
            targets: [
              for (var i = 0; i < targets; i++)
                (subject: LogbookSubject.items, id: 's$i', title: 'Étude $i'),
            ],
            onPicked: (t) => picked.add(t?.id),
          ),
        ),
      ),
    );
    await tester.tap(find.text('About'));
    await tester.pumpAndSettle();
    return picked;
  }

  testWidgets('a large library: a list to search, built as it scrolls', (
    tester,
  ) async {
    final picked = await pump(tester, 3000);
    expect(find.byType(TargetRow).evaluate().length, lessThan(40));
    await tester.enterText(find.byType(TextField), 'etude 2999');
    await tester.pump();
    await tester.tap(find.text('Étude 2999'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('About'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('All practice'));
    await tester.pumpAndSettle();
    expect(picked, ['s2999', null]);
  });

  testWidgets('a small one: a plain menu', (tester) async {
    final picked = await pump(tester, 3);
    expect(find.byType(TextField), findsNothing);
    await tester.tap(find.text('Étude 1'));
    await tester.pumpAndSettle();
    expect(picked, ['s1']);
  });
}
