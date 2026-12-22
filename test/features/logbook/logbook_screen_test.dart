import 'package:encore_sheets/features/logbook/logbook_screen.dart';
import 'package:encore_sheets/features/logbook/practice_log.dart';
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

  testWidgets('the log starts off, and its switch turns it on', (tester) async {
    addTearDown(() => PracticeLog.shared.enabled = false);
    await _pump(tester, const Size(1280, 800));
    expect(PracticeLog.shared.enabled, isFalse);
    expect(find.textContaining('nothing is being recorded'), findsOneWidget);
    await tester.tap(find.text('Keep a practice log'));
    await tester.pumpAndSettle();
    expect(PracticeLog.shared.enabled, isTrue);
    expect(find.textContaining('nothing is being recorded'), findsNothing);
  });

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

  testWidgets('the pencil on an entry changes its minutes, with Undo', (
    tester,
  ) async {
    final log = PracticeLog.shared..enabled = true;
    addTearDown(() => log.enabled = false);
    int minutes() => log
        .days(days: 1)
        .single
        .items
        .where((e) => e.id == 's9020')
        .fold(0, (sum, e) => sum + e.minutes);
    log.record(scoreId: 9020, title: 'Gavotte', seconds: 600);
    await _pump(tester, const Size(1280, 1600));
    await tester.tap(find.byTooltip('Edit Gavotte'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '42');
    await tester.tap(find.text('Save'));
    await tester.pump();
    expect(minutes(), 42);
    expect(find.text('Entry changed'), findsOneWidget);
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(minutes(), 10);

    await tester.tap(find.byTooltip('Edit Gavotte'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remove'));
    await tester.pumpAndSettle(const Duration(seconds: 1));
    expect(minutes(), 0);
    expect(find.byTooltip('Edit Gavotte'), findsNothing);
    await tester.pump(const Duration(seconds: 20));
  });
}
