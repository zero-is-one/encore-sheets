import 'package:encore_sheets/features/logbook/logbook_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/localized_app.dart';

Future<void> _pump(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(const LocalizedApp(home: LogbookScreen()));
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  for (final (name, size) in [
    ('landscape', const Size(1280, 800)),
    ('portrait', const Size(800, 1280)),
    ('narrow window', const Size(600, 900)),
  ]) {
    testWidgets('every tab lays out in $name', (tester) async {
      await _pump(tester, size);
      expect(find.text('Total time'), findsOneWidget);
      await tester.tap(find.text('Goals'));
      await tester.pumpAndSettle();
      expect(find.text('New goal'), findsOneWidget);
      await tester.tap(find.text('Reports'));
      await tester.pumpAndSettle();
      expect(find.text('Weekly lesson report'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('a goal opens to its results and editor', (tester) async {
    await _pump(tester, const Size(1280, 800));
    await tester.tap(find.text('Goals'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('All practice').first);
    await tester.pumpAndSettle();
    expect(find.text('Results · tap one to share it'), findsOneWidget);
    expect(find.text('At least'), findsOneWidget);
    await tester.tap(find.text('Goals').last);
    await tester.pumpAndSettle();
    expect(find.text('New goal'), findsOneWidget);
  });

  testWidgets('a report opens, and its arrow edits it', (tester) async {
    await _pump(tester, const Size(1280, 800));
    await tester.tap(find.text('Reports'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Weekly lesson report'));
    await tester.pumpAndSettle();
    expect(find.text('Share PDF'), findsOneWidget);
    expect(find.text('PERIOD'), findsOneWidget);
  });
}
