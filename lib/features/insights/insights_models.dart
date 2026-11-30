/// Data behind Insights: what was played each day, practice goals and
/// report templates. Prototype only: the logs are sample data (see
/// `insights_sample_data.dart`), nothing is tracked or saved yet.
library;

/// What the analytics and goals count: items (scores and bookmarks) or
/// setlists.
enum InsightsSubject { items, setlists }

/// How playing is measured: minutes spent, or the number of views.
enum InsightsMeasure { time, views }

/// One item or setlist played on a day.
class PlayEntry {
  const PlayEntry({
    required this.id,
    required this.title,
    required this.minutes,
    required this.views,
  });

  /// Score or setlist id, prefixed `s` for scores and `l` for setlists.
  final String id;
  final String title;
  final int minutes;
  final int views;

  int amount(InsightsMeasure m) => m == InsightsMeasure.time ? minutes : views;
}

/// Everything played on one [date].
class DayLog {
  const DayLog({
    required this.date,
    required this.items,
    required this.setlists,
  });

  final DateTime date;
  final List<PlayEntry> items;
  final List<PlayEntry> setlists;

  List<PlayEntry> entries(InsightsSubject s) =>
      s == InsightsSubject.items ? items : setlists;

  /// Total for the day, or for the one entry [id] if given.
  int total(InsightsSubject s, InsightsMeasure m, {String? id}) =>
      entries(s)
          .where((e) => id == null || e.id == id)
          .fold(0, (sum, e) => sum + e.amount(m));

  /// The day's entries, most played or viewed first.
  List<PlayEntry> ranked(InsightsSubject s, InsightsMeasure m) =>
      [...entries(s)]..sort((a, b) => b.amount(m).compareTo(a.amount(m)));
}

/// The span a goal is counted over.
enum GoalTerm {
  day('Daily', 'today', 'yesterday'),
  week('Weekly', 'this week', 'last week'),
  month('Monthly', 'this month', 'last month'),
  allTime('All time', 'so far', '');

  const GoalTerm(this.label, this.current, this.previous);

  final String label;
  final String current;
  final String previous;
}

/// A minimum amount of playing per [term], for one item or setlist
/// ([targetId]) or for everything when it's null.
class Goal {
  const Goal({
    required this.target,
    required this.measure,
    required this.term,
    this.subject = InsightsSubject.items,
    this.targetId,
    this.targetTitle,
  });

  final int target;
  final InsightsMeasure measure;
  final GoalTerm term;
  final InsightsSubject subject;
  final String? targetId;
  final String? targetTitle;

  String get title => targetTitle ?? 'All practice';

  String get summary {
    final amount = measure == InsightsMeasure.time
        ? formatMinutes(target)
        : '$target views';
    return '${term.label} · $amount';
  }

  Goal copyWith({
    int? target,
    InsightsMeasure? measure,
    GoalTerm? term,
    ({InsightsSubject subject, String? id, String? title})? about,
  }) => Goal(
    target: target ?? this.target,
    measure: measure ?? this.measure,
    term: term ?? this.term,
    subject: about?.subject ?? subject,
    targetId: about == null ? targetId : about.id,
    targetTitle: about == null ? targetTitle : about.title,
  );
}

/// How a report groups its rows.
enum ReportPeriod {
  day('Daily', 'day'),
  week('Weekly', 'week'),
  month('Monthly', 'month');

  const ReportPeriod(this.label, this.unit);

  final String label;
  final String unit;
}

/// A saved report: what it covers, grouped by [period], going back [span]
/// periods.
class ReportTemplate {
  const ReportTemplate({
    required this.name,
    required this.period,
    required this.span,
    this.items = true,
    this.setlists = false,
    this.targetId,
    this.targetTitle,
  });

  final String name;
  final ReportPeriod period;
  final int span;
  final bool items;
  final bool setlists;

  /// One item or setlist only; otherwise everything in [items]/[setlists].
  final String? targetId;
  final String? targetTitle;

  String get scope {
    if (targetTitle != null) return targetTitle!;
    if (items && setlists) return 'All items and setlists';
    return setlists ? 'All setlists' : 'All items';
  }

  String get summary =>
      '${period.label} · last $span ${period.unit}${span == 1 ? '' : 's'}';

  ReportTemplate copyWith({
    String? name,
    ReportPeriod? period,
    int? span,
    bool? items,
    bool? setlists,
    ({String? id, String? title})? target,
  }) => ReportTemplate(
    name: name ?? this.name,
    period: period ?? this.period,
    span: span ?? this.span,
    items: items ?? this.items,
    setlists: setlists ?? this.setlists,
    targetId: target == null ? targetId : target.id,
    targetTitle: target == null ? targetTitle : target.title,
  );
}

/// "1h 12m", "38m", "2h".
String formatMinutes(int minutes) {
  final h = minutes ~/ 60;
  final m = minutes % 60;
  if (h == 0) return '${m}m';
  return m == 0 ? '${h}h' : '${h}h ${m}m';
}

/// [value] as time or as a view count.
String formatAmount(int value, InsightsMeasure m) =>
    m == InsightsMeasure.time ? formatMinutes(value) : '$value';
