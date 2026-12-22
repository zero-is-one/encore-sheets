import 'package:encore_sheets/features/logbook/logbook_models.dart';
import 'package:encore_sheets/features/logbook/logbook_screen.dart';
import 'package:encore_sheets/features/logbook/practice_log.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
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

  testWidgets('Undo of a deleted goal or report leaves the open one open', (
    tester,
  ) async {
    final log = PracticeLog.shared;
    final (goals, reports) = ([...log.goals], [...log.reports]);
    addTearDown(() {
      log.goals
        ..clear()
        ..addAll(goals);
      log.reports
        ..clear()
        ..addAll(reports);
    });
    log.reports
      ..clear()
      ..addAll(const [
        ReportTemplate(name: 'A', period: ReportPeriod.week, span: 4),
        ReportTemplate(name: 'B', period: ReportPeriod.day, span: 7),
      ]);
    log.goals.clear();
    await _pump(tester, const Size(1280, 800));
    Future<void> tap(Finder f) async {
      await tester.tap(f);
      await tester.pumpAndSettle();
    }

    await tap(find.text('Reports'));
    await tap(find.byTooltip('Edit').first);
    await tap(find.byIcon(TablerIcons.trash));
    await tap(find.byTooltip('Edit').first);
    await tap(find.text('Undo'));
    await tester.enterText(find.byType(TextField), 'B2');
    await tester.pumpAndSettle();
    expect(
      [for (final r in log.reports) (r.name, r.period)],
      [('A', ReportPeriod.week), ('B2', ReportPeriod.day)],
    );

    // Two new goals, exactly alike.
    await tap(find.text('Goals'));
    await tap(find.text('New goal'));
    await tap(find.text('Goals').last);
    await tap(find.text('New goal'));
    final [first, second] = [...log.goals];
    await tap(find.byIcon(TablerIcons.trash));
    expect(log.goals.single, same(first));
    await tap(find.text('Undo'));
    expect(log.goals.last, same(second));
    expect(log.goals, hasLength(2));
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
