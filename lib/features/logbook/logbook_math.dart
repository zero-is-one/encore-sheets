import 'dart:ui' show Locale, PlatformDispatcher;

import 'package:intl/date_symbol_data_local.dart' show dateTimeSymbolMap;
import 'package:intl/intl.dart';

import '../../core/l10n/l10n.dart';
import 'logbook_models.dart';

/// "Thu, Nov 27" (in English).
String formatDay(AppLocalizations l10n, DateTime d) =>
    DateFormat.MMMEd(l10n.localeName).format(d);

/// "Nov 27" (in English).
String formatShortDay(AppLocalizations l10n, DateTime d) =>
    DateFormat.MMMd(l10n.localeName).format(d);

/// "November", or "November 2025" when that isn't this year.
String formatMonth(AppLocalizations l10n, DateTime d) =>
    (d.year == DateTime.now().year
            ? DateFormat.MMMM(l10n.localeName)
            : DateFormat.yMMMM(l10n.localeName))
        .format(d);

/// "Nov": a month name for a narrow label.
String formatShortMonth(AppLocalizations l10n, DateTime d) =>
    DateFormat.MMM(l10n.localeName).format(d);

/// The day weeks start on where the player is, as a [DateTime.weekday]:
/// Sunday in the US, Monday in most of Europe. Read from the device's
/// region, since the app's language alone can't tell (English is shown
/// in both).
int localFirstWeekday([Locale? device]) {
  final locale = device ?? PlatformDispatcher.instance.locale;
  final symbols = dateTimeSymbolMap();
  final country = locale.countryCode ?? '';
  var s = symbols['${locale.languageCode}_$country'];
  if (s == null) {
    // A language intl doesn't know in this country (English in Germany):
    // its own weeks are those of where it's spoken most.
    if (country.isNotEmpty) return _firstWeekdayIn(country);
    s = symbols[locale.languageCode];
  }
  // intl counts from Monday = 0.
  return (s?.FIRSTDAYOFWEEK ?? 0) + 1;
}

/// The day weeks start on in [country], from Unicode CLDR's week data:
/// Monday where it names no other.
int _firstWeekdayIn(String country) {
  const sunday =
      'AG AS BD BR BS BT BW BZ CA CO DM DO ET GT GU HK HN ID IL IN IS JM JP '
      'KE KH KR LA MH MM MO MT MX MZ NI NP PA PE PH PK PR PT PY SA SG SV TH TT '
      'TW UM US VE VI WS YE ZA ZW';
  const saturday = 'AF BH DJ DZ EG IQ IR JO KW LY OM QA SD SY';
  if (sunday.split(' ').contains(country)) return DateTime.sunday;
  if (saturday.split(' ').contains(country)) return DateTime.saturday;
  return country == 'MV' ? DateTime.friday : DateTime.monday;
}

/// First day of the [term] that contains [day]. Weeks start on
/// [firstWeekday], by default the device's ([localFirstWeekday]).
DateTime termStart(GoalTerm term, DateTime day, {int? firstWeekday}) =>
    switch (term) {
      GoalTerm.day => DateTime(day.year, day.month, day.day),
      GoalTerm.week => DateTime(
        day.year,
        day.month,
        day.day - (day.weekday - (firstWeekday ?? localFirstWeekday())) % 7,
      ),
      GoalTerm.month => DateTime(day.year, day.month),
      GoalTerm.allTime => DateTime(1970),
    };

/// First day of the term after the one starting on [start].
DateTime nextTerm(GoalTerm term, DateTime start) => switch (term) {
  GoalTerm.day => DateTime(start.year, start.month, start.day + 1),
  GoalTerm.week => DateTime(start.year, start.month, start.day + 7),
  GoalTerm.month => DateTime(start.year, start.month + 1),
  GoalTerm.allTime => DateTime(9999),
};

/// The least reading in a day, in minutes as shown, that makes it a day of
/// practice in a [practiceStreak]: opening a score to look something up
/// doesn't count.
const streakMinutes = 5;

/// How many days in a row had practice, and whether today is one of them.
typedef PracticeStreak = ({int days, bool today});

/// The streak at the end of [logs] (every day, oldest first, ending today).
/// It counts all scores together; a setlist's time is its scores' too. A
/// today without practice yet doesn't end it: it then runs to yesterday.
PracticeStreak practiceStreak(List<DayLog> logs) {
  bool practiced(DayLog l) =>
      l.total(LogbookSubject.items, LogbookMeasure.time) >= streakMinutes;
  if (logs.isEmpty) return (days: 0, today: false);
  final today = practiced(logs.last);
  final before = logs.reversed.skip(1).takeWhile(practiced).length;
  return (days: before + (today ? 1 : 0), today: today);
}

/// What [goal] counts, summed over the logs from [from] up to [to].
int goalAmount(Goal goal, List<DayLog> logs, DateTime from, DateTime to) {
  final all = logs
      .where((l) => !l.date.isBefore(from) && l.date.isBefore(to))
      .fold(
        0,
        (sum, l) =>
            sum + l.exactTotal(goal.subject, goal.measure, id: goal.targetId),
      );
  return goal.measure == LogbookMeasure.time ? toMinutes(all) : all;
}

/// One term of a goal's results: when it started and how much was played.
typedef GoalResult = ({DateTime start, int amount});

/// [goal]'s results for each term the logs cover, oldest first; the last
/// is the current term. All-time goals have a single result.
List<GoalResult> goalHistory(
  Goal goal,
  List<DayLog> logs, {
  int? firstWeekday,
}) {
  if (logs.isEmpty) return const [];
  final last = logs.last.date;
  var start = termStart(goal.term, logs.first.date, firstWeekday: firstWeekday);
  final out = <GoalResult>[];
  while (!start.isAfter(last)) {
    final end = nextTerm(goal.term, start);
    out.add((start: start, amount: goalAmount(goal, logs, start, end)));
    start = end;
  }
  return out;
}

/// Share of [goal] reached by [amount], from 0 to 1.
double goalFraction(Goal goal, int amount) =>
    goal.target <= 0 ? 0 : (amount / goal.target).clamp(0, 1).toDouble();

/// Label for the term of [goal] that starts on [start] ("Thu, Nov 27",
/// "Week of Nov 24", "November").
String termLabel(AppLocalizations l10n, GoalTerm term, DateTime start) =>
    switch (term) {
      GoalTerm.day => formatDay(l10n, start),
      GoalTerm.week => l10n.logbookWeekOf(formatShortDay(l10n, start)),
      GoalTerm.month => formatMonth(l10n, start),
      GoalTerm.allTime => l10n.logbookAllTime,
    };

/// One row of a report: its period, and the time and views in it.
typedef ReportRow = ({String label, int seconds, int minutes, int views});

/// The time in all of [rows], in minutes.
int reportMinutes(List<ReportRow> rows) =>
    toMinutes(rows.fold(0, (s, r) => s + r.seconds));

/// [report]'s rows, newest period first.
List<ReportRow> reportRows(
  AppLocalizations l10n,
  ReportTemplate report,
  List<DayLog> logs, {
  int? firstWeekday,
}) {
  final week = firstWeekday ?? localFirstWeekday();
  final term = switch (report.period) {
    ReportPeriod.day => GoalTerm.day,
    ReportPeriod.week => GoalTerm.week,
    ReportPeriod.month => GoalTerm.month,
  };
  final today = logs.isEmpty ? DateTime.now() : logs.last.date;
  var start = termStart(term, today, firstWeekday: week);
  final rows = <ReportRow>[];
  for (var i = 0; i < report.span; i++) {
    final end = nextTerm(term, start);
    var seconds = 0;
    var views = 0;
    for (final l in logs) {
      if (l.date.isBefore(start) || !l.date.isBefore(end)) continue;
      for (final e in [
        if (report.items) ...l.items,
        // A setlist's time is its scores' too: counted once. One item or
        // setlist is looked for in both.
        if (report.setlists && (!report.items || report.targetId != null))
          ...l.setlists,
      ]) {
        if (report.targetId != null && e.id != report.targetId) continue;
        seconds += e.seconds;
        views += e.views;
      }
    }
    rows.add((
      label: termLabel(l10n, term, start),
      seconds: seconds,
      minutes: toMinutes(seconds),
      views: views,
    ));
    start = termStart(
      term,
      // By the calendar: the day before isn't 24 hours long when the
      // clocks change.
      DateTime(start.year, start.month, start.day - 1),
      firstWeekday: week,
    );
  }
  return rows;
}
