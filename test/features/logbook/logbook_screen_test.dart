import 'package:encore_sheets/features/logbook/analytics/analytics_stats.dart';
import 'package:encore_sheets/features/logbook/analytics/analytics_tab.dart';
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

  testWidgets('the figures count sessions of under half a minute', (
    tester,
  ) async {
    await tester.pumpWidget(
      LocalizedApp(
        home: Scaffold(
          body: AnalyticsTab(
            logs: [
              for (var day = 1; day <= 5; day++)
                DayLog(
                  date: DateTime(2025, 11, day),
                  items: [
                    if (day <= 3)
                      const PlayEntry(
                        id: 's1',
                        title: 'Waltz',
                        seconds: 25,
                        views: 1,
                      ),
                  ],
                  setlists: const [],
                ),
            ],
          ),
        ),
      ),
    );
    final stats = find.byType(AnalyticsStats);
    Finder figure(String text) =>
        find.descendant(of: stats, matching: find.text(text));
    expect(figure('1m'), findsOneWidget);
    expect(figure('3 of 5'), findsOneWidget);
  });

  for (final (width, rows) in [(820.0, 1), (380.0, 2)]) {
    testWidgets('the streak is a fourth figure, $width wide', (tester) async {
      tester.view.physicalSize = Size(width, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      DayLog day(int d, int minutes) => DayLog(
        date: DateTime(2025, 11, d),
        items: [
          if (minutes > 0)
            PlayEntry(id: 's1', title: 'Waltz', minutes: minutes, views: 1),
        ],
        setlists: const [],
      );
      await tester.pumpWidget(
        LocalizedApp(
          home: LogbookScreen(
            logs: [
              day(1, 0),
              for (var d = 2; d <= 7; d++) day(d, 20),
              day(8, 0),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('6 days'), findsOneWidget);
      expect(find.text('so far'), findsOneWidget);
      // Setlists or views charted: still the same streak.
      await tester.tap(find.text('Setlists'));
      await tester.pumpAndSettle();
      expect(find.text('6 days'), findsOneWidget);
      double top(String label) => tester.getTopLeft(find.text(label)).dy;
      expect(top('Days in a row') == top('Total time'), rows == 1);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('no streak shows while the log is off', (tester) async {
    addTearDown(() => PracticeLog.shared.enabled = false);
    await _pump(tester, const Size(1280, 800));
    expect(find.text('Days in a row'), findsNothing);
    await tester.tap(find.text('Keep a practice log'));
    await tester.pumpAndSettle();
    expect(find.text('Days in a row'), findsOneWidget);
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
