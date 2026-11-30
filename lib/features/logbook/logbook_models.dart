/// Data behind Logbook: what was played each day, practice goals and
/// report templates. Prototype only: the logs are sample data (see
/// `logbook_sample_data.dart`), nothing is tracked or saved yet.
library;

/// What the analytics and goals count: items (scores and bookmarks) or
/// setlists.
enum LogbookSubject { items, setlists }

/// How playing is measured: minutes spent, or the number of views.
enum LogbookMeasure { time, views }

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

  int amount(LogbookMeasure m) => m == LogbookMeasure.time ? minutes : views;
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

  List<PlayEntry> entries(LogbookSubject s) =>
      s == LogbookSubject.items ? items : setlists;

  /// Total for the day, or for the one entry [id] if given.
  int total(LogbookSubject s, LogbookMeasure m, {String? id}) =>
      entries(s)
          .where((e) => id == null || e.id == id)
          .fold(0, (sum, e) => sum + e.amount(m));

  /// The day's entries, most played or viewed first.
  List<PlayEntry> ranked(LogbookSubject s, LogbookMeasure m) =>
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
    this.subject = LogbookSubject.items,
    this.targetId,
    this.targetTitle,
  });

  final int target;
  final LogbookMeasure measure;
  final GoalTerm term;
  final LogbookSubject subject;
  final String? targetId;
  final String? targetTitle;

  String get title => targetTitle ?? 'All practice';

  String get summary {
    final amount = measure == LogbookMeasure.time
        ? formatMinutes(target)
        : '$target views';
    return '${term.label} · $amount';
  }

  Goal copyWith({
    int? target,
    LogbookMeasure? measure,
    GoalTerm? term,
    ({LogbookSubject subject, String? id, String? title})? about,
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
String formatAmount(int value, LogbookMeasure m) =>
    m == LogbookMeasure.time ? formatMinutes(value) : '$value';
