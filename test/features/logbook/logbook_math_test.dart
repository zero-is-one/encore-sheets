import 'package:encore_sheets/core/l10n/l10n.dart';
import 'package:encore_sheets/features/logbook/logbook_math.dart';
import 'package:encore_sheets/features/logbook/logbook_models.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

final _l10n = lookupAppLocalizations(const Locale('en'));

PlayEntry _e(String id, int minutes, [int views = 1]) =>
    PlayEntry(id: id, title: id, minutes: minutes, views: views);

/// Mon 3 Nov to Sun 16 Nov 2025: 10 minutes of s1 a day, plus 20 of s2 on
/// the 10th.
final _logs = [
  for (var d = 3; d <= 16; d++)
    DayLog(
      date: DateTime(2025, 11, d),
      items: [_e('s1', 10), if (d == 10) _e('s2', 20, 3)],
      setlists: const [],
    ),
];

void main() {
  setUpAll(initializeDateFormatting);

  test('a report looks back no further than its period allows', () {
    const daily = ReportTemplate(name: '', period: ReportPeriod.day, span: 90);
    expect(daily.copyWith(period: ReportPeriod.month).span, 24);
    expect(daily.copyWith(span: 200).span, 90);
  });

  test('weeks start as they do in the region, whatever the language', () {
    int first(String language, [String? country]) =>
        localFirstWeekday(Locale(language, country));
    expect(first('en', 'US'), DateTime.sunday);
    expect(first('en'), DateTime.sunday);
    expect(first('en', 'GB'), DateTime.monday);
    expect(first('de', 'DE'), DateTime.monday);
    for (final country in ['DE', 'NL', 'SE', 'FR']) {
      expect(first('en', country), DateTime.monday, reason: country);
    }
    expect(first('en', 'IL'), DateTime.sunday);
    expect(first('en', 'IS'), DateTime.sunday);
    expect(first('de', 'US'), DateTime.sunday);
    expect(first('en', 'EG'), DateTime.saturday);
  });

  group('the practice streak', () {
    /// A day per entry, in minutes of s1, ending on Nov 30.
    PracticeStreak streak(List<int> minutes) => practiceStreak([
      for (final (i, m) in minutes.indexed)
        DayLog(
          date: DateTime(2025, 11, 30 - minutes.length + 1 + i),
          items: [if (m > 0) _e('s1', m)],
          setlists: const [],
        ),
    ]);

    test('counts back from today to the first day off', () {
      expect(streak([20, 0, 20, 5, 10]), (days: 3, today: true));
    });

    test('goes on while today has no practice yet', () {
      expect(streak([0, 20, 20, 0]), (days: 2, today: false));
      expect(streak([0, 20, 20, 2]), (days: 2, today: false));
    });

    test('ends after a whole day off, or one too short', () {
      expect(streak([20, 20, 0, 0]), (days: 0, today: false));
      expect(streak([20, 4, 10]), (days: 1, today: true));
      expect(streak([]), (days: 0, today: false));
    });

    test('adds up the scores of a day, and not the setlists', () {
      DayLog day(int d, List<PlayEntry> items, List<PlayEntry> setlists) =>
          DayLog(date: DateTime(2025, 11, d), items: items, setlists: setlists);
      expect(
        practiceStreak([
          day(1, [_e('s1', 3)], [_e('l1', 3)]),
          day(2, [_e('s1', 3), _e('s2', 2)], const []),
        ]),
        (days: 1, today: true),
      );
    });
  });

  test('formats minutes', () {
    expect(formatMinutes(_l10n, 38), '38m');
    expect(formatMinutes(_l10n, 120), '2h');
    expect(formatMinutes(_l10n, 72), '1h 12m');
  });

  test('terms start on the day, the Monday and the 1st', () {
    final thu = DateTime(2025, 11, 13);
    expect(termStart(GoalTerm.day, thu), DateTime(2025, 11, 13));
    expect(
      termStart(GoalTerm.week, thu, firstWeekday: DateTime.monday),
      DateTime(2025, 11, 10),
    );
    expect(termStart(GoalTerm.month, thu), DateTime(2025, 11));
  });

  test('weeks can start on Sunday', () {
    final thu = DateTime(2025, 11, 13);
    final sun = DateTime(2025, 11, 16);
    expect(
      termStart(GoalTerm.week, thu, firstWeekday: DateTime.sunday),
      DateTime(2025, 11, 9),
    );
    expect(termStart(GoalTerm.week, sun, firstWeekday: DateTime.sunday), sun);
  });

  test('a weekly goal has one result per week, newest last', () {
    const goal = Goal(
      target: 60,
      measure: LogbookMeasure.time,
      term: GoalTerm.week,
    );
    final h = goalHistory(goal, _logs, firstWeekday: DateTime.monday);
    expect(h.map((r) => r.amount), [70, 90]);
    expect(goalFraction(goal, h.last.amount), 1);
  });

  test('a goal for one item counts only that item', () {
    const goal = Goal(
      target: 6,
      measure: LogbookMeasure.views,
      term: GoalTerm.day,
      targetId: 's2',
      targetTitle: 's2',
    );
    final h = goalHistory(goal, _logs);
    expect(h.length, 14);
    expect(h.map((r) => r.amount).reduce((a, b) => a + b), 3);
    expect(goalFraction(goal, 3), 0.5);
  });

  test('day entries rank most played first', () {
    final day = _logs[7];
    expect(
      day.ranked(LogbookSubject.items, LogbookMeasure.time).first.id,
      's2',
    );
    expect(day.total(LogbookSubject.items, LogbookMeasure.time), 30);
  });

  test('short reads add up', () {
    final logs = [
      for (var d = 10; d <= 11; d++)
        DayLog(
          date: DateTime(2025, 11, d),
          items: [
            for (var i = 0; i < 10; i++)
              PlayEntry(id: 's$i', title: '', seconds: 25, views: 1),
          ],
          setlists: const [],
        ),
    ];
    expect(logs.first.total(LogbookSubject.items, LogbookMeasure.time), 4);
    const goal = Goal(
      target: 60,
      measure: LogbookMeasure.time,
      term: GoalTerm.week,
    );
    expect(goalHistory(goal, logs).single.amount, 8);
    final rows = reportRows(
      _l10n,
      const ReportTemplate(name: 'r', period: ReportPeriod.day, span: 2),
      logs,
    );
    expect([for (final r in rows) r.minutes], [4, 4]);
    expect(reportMinutes(rows), 8);
  });

  test('report rows go back from the newest period', () {
    const report = ReportTemplate(
      name: 'r',
      period: ReportPeriod.week,
      span: 3,
    );
    final rows = reportRows(
      _l10n,
      report,
      _logs,
      firstWeekday: DateTime.monday,
    );
    expect(rows.map((r) => r.minutes), [90, 70, 0]);
    expect(rows.first.label, 'Week of Nov 10');
  });

  test('months of another year are named with their year', () {
    final year = DateTime.now().year;
    final rows = reportRows(
      _l10n,
      const ReportTemplate(name: 'r', period: ReportPeriod.month, span: 14),
      [
        DayLog(
          date: DateTime(year, 2, 10),
          items: [_e('s1', 10)],
          setlists: const [],
        ),
      ],
    );
    expect(rows.first.label, 'February');
    expect(rows[2].label, 'December ${year - 1}');
    expect(rows.map((r) => r.label).toSet(), hasLength(14));
  });

  test('a daily report has every day, also when the clocks change', () {
    const report = ReportTemplate(
      name: 'r',
      period: ReportPeriod.day,
      span: 365,
    );
    final rows = reportRows(_l10n, report, [
      for (var d = 0; d < 365; d++)
        DayLog(
          date: DateTime(2025, 1, 1 + d),
          items: [_e('s1', 1)],
          setlists: const [],
        ),
    ], firstWeekday: DateTime.monday);
    expect(rows.map((r) => r.minutes), everyElement(1));
  });

  test('a report of items and setlists counts setlist playing once', () {
    final rows = reportRows(
      _l10n,
      const ReportTemplate(
        name: 'r',
        period: ReportPeriod.day,
        span: 1,
        setlists: true,
      ),
      [
        DayLog(
          date: DateTime(2025, 11, 12),
          items: [_e('s1', 10)],
          setlists: [_e('l1', 10)],
        ),
      ],
      firstWeekday: DateTime.monday,
    );
    expect(rows.single.minutes, 10);
  });
}
