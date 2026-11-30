import 'insights_models.dart';

const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];
const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

/// "Thu 27 Nov".
String formatDay(DateTime d) =>
    '${_weekdays[d.weekday - 1]} ${d.day} ${_months[d.month - 1]}';

/// "27 Nov".
String formatShortDay(DateTime d) => '${d.day} ${_months[d.month - 1]}';

/// "November".
String formatMonth(DateTime d) => const [
  'January', 'February', 'March', 'April', 'May', 'June', //
  'July', 'August', 'September', 'October', 'November', 'December',
][d.month - 1];

/// First day of the [term] that contains [day].
DateTime termStart(GoalTerm term, DateTime day) => switch (term) {
  GoalTerm.day => DateTime(day.year, day.month, day.day),
  GoalTerm.week => DateTime(day.year, day.month, day.day - (day.weekday - 1)),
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

/// What [goal] counts, summed over the logs from [from] up to [to].
int goalAmount(Goal goal, List<DayLog> logs, DateTime from, DateTime to) => logs
    .where((l) => !l.date.isBefore(from) && l.date.isBefore(to))
    .fold(
      0,
      (sum, l) => sum + l.total(goal.subject, goal.measure, id: goal.targetId),
    );

/// One term of a goal's results: when it started and how much was played.
typedef GoalResult = ({DateTime start, int amount});

/// [goal]'s results for each term the logs cover, oldest first; the last
/// is the current term. All-time goals have a single result.
List<GoalResult> goalHistory(Goal goal, List<DayLog> logs) {
  if (logs.isEmpty) return const [];
  final last = logs.last.date;
  var start = termStart(goal.term, logs.first.date);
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

/// Label for the term of [goal] that starts on [start] ("27 Nov",
/// "Week of 24 Nov", "November").
String termLabel(GoalTerm term, DateTime start) => switch (term) {
  GoalTerm.day => formatDay(start),
  GoalTerm.week => 'Week of ${formatShortDay(start)}',
  GoalTerm.month => formatMonth(start),
  GoalTerm.allTime => 'All time',
};

/// One row of a report: its period, and the time and views in it.
typedef ReportRow = ({String label, int minutes, int views});

/// [report]'s rows, newest period first.
List<ReportRow> reportRows(ReportTemplate report, List<DayLog> logs) {
  final term = switch (report.period) {
    ReportPeriod.day => GoalTerm.day,
    ReportPeriod.week => GoalTerm.week,
    ReportPeriod.month => GoalTerm.month,
  };
  final today = logs.isEmpty ? DateTime.now() : logs.last.date;
  var start = termStart(term, today);
  final rows = <ReportRow>[];
  for (var i = 0; i < report.span; i++) {
    final end = nextTerm(term, start);
    var minutes = 0;
    var views = 0;
    for (final l in logs) {
      if (l.date.isBefore(start) || !l.date.isBefore(end)) continue;
      for (final e in [
        if (report.items) ...l.items,
        if (report.setlists) ...l.setlists,
      ]) {
        if (report.targetId != null && e.id != report.targetId) continue;
        minutes += e.minutes;
        views += e.views;
      }
    }
    rows.add((label: termLabel(term, start), minutes: minutes, views: views));
    start = termStart(term, start.subtract(const Duration(days: 1)));
  }
  return rows;
}
