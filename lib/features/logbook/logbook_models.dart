/// Data behind Logbook: what was played each day, practice goals and
/// report templates, recorded and saved by `PracticeLog` (the sample data
/// in `logbook_sample_data.dart` is for tests).
library;

import 'package:intl/intl.dart';

import '../../core/l10n/l10n.dart';
import '../../core/library/library.dart';

/// What the analytics and goals count: items (scores and bookmarks) or
/// setlists.
enum LogbookSubject { items, setlists }

/// How playing is measured: minutes spent, or the number of views.
enum LogbookMeasure { time, views }

/// [seconds] to the nearest minute. Times are added up in seconds and
/// rounded only to be shown, so short reads count too.
int toMinutes(int seconds) => (seconds / 60).round();

/// One item or setlist played on a day.
class PlayEntry {
  const PlayEntry({
    required this.id,
    required this.title,
    required this.views,
    int minutes = 0,
    int? seconds,
  }) : seconds = seconds ?? minutes * 60;

  /// Score or setlist id, prefixed `s` for scores and `l` for setlists.
  final String id;
  final String title;
  final int seconds;
  final int views;

  int get minutes => toMinutes(seconds);

  int amount(LogbookMeasure m) => m == LogbookMeasure.time ? minutes : views;

  /// Like [amount], with time in seconds, for adding up.
  int exact(LogbookMeasure m) => m == LogbookMeasure.time ? seconds : views;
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
  int total(LogbookSubject s, LogbookMeasure m, {String? id}) {
    final all = exactTotal(s, m, id: id);
    return m == LogbookMeasure.time ? toMinutes(all) : all;
  }

  /// Like [total], with time in seconds, for adding up days.
  int exactTotal(LogbookSubject s, LogbookMeasure m, {String? id}) =>
      entries(s)
          .where((e) => id == null || e.id == id)
          .fold(0, (sum, e) => sum + e.exact(m));

  /// The day's entries, most played or viewed first.
  List<PlayEntry> ranked(LogbookSubject s, LogbookMeasure m) =>
      [...entries(s)]..sort((a, b) => b.exact(m).compareTo(a.exact(m)));
}

/// The span a goal is counted over.
enum GoalTerm {
  day,
  week,
  month,
  allTime;

  /// "Daily", "Weekly", "Monthly", "All time".
  String label(AppLocalizations l10n) => switch (this) {
    day => l10n.logbookDaily,
    week => l10n.logbookWeekly,
    month => l10n.logbookMonthly,
    allTime => l10n.logbookAllTime,
  };

  /// The term before the current one ("yesterday", "last week"); empty
  /// for all time.
  String previous(AppLocalizations l10n) => switch (this) {
    day => l10n.logbookPreviousDay,
    week => l10n.logbookPreviousWeek,
    month => l10n.logbookPreviousMonth,
    allTime => '',
  };
}

/// What the score ('s12') or setlist ('lspring') [id] is called now;
/// [saved], its name when it was picked, once it's gone.
String? targetTitleNow(String? id, String? saved) {
  if (id == null || id.isEmpty) return saved;
  final rest = id.substring(1);
  final now = id.startsWith('l')
      ? Library.shared.setlistById(rest)?.name
      : switch (int.tryParse(rest)) {
          final score? => Library.shared.tryById(score)?.title,
          null => null,
        };
  return now ?? saved;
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

  /// Its name when it was picked (see [targetTitleNow]).
  final String? targetTitle;

  String title(AppLocalizations l10n) =>
      targetTitleNow(targetId, targetTitle) ?? l10n.logbookAllPractice;

  /// "Daily · 20m".
  String summary(AppLocalizations l10n) {
    final amount = measure == LogbookMeasure.time
        ? formatMinutes(l10n, target)
        : l10n.logbookViewCount(target);
    return l10n.logbookGoalSummary(term.label(l10n), amount);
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
  day,
  week,
  month;

  /// The most of them a report looks back.
  int get maxSpan => switch (this) {
    day => 90,
    week => 52,
    month => 24,
  };

  /// "Day", "Week", "Month".
  String label(AppLocalizations l10n) => switch (this) {
    day => l10n.logbookDay,
    week => l10n.logbookWeek,
    month => l10n.logbookMonth,
  };

  /// "Average per week".
  String averageLabel(AppLocalizations l10n) => switch (this) {
    day => l10n.logbookAveragePerDay,
    week => l10n.logbookAveragePerWeek,
    month => l10n.logbookAveragePerMonth,
  };

  /// "4 weeks".
  String span(AppLocalizations l10n, int count) => switch (this) {
    day => l10n.logbookSpanDays(count),
    week => l10n.logbookSpanWeeks(count),
    month => l10n.logbookSpanMonths(count),
  };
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

  String scope(AppLocalizations l10n) {
    if (targetTitleNow(targetId, targetTitle) case final title?) return title;
    if (items && setlists) return l10n.logbookAllItemsAndSetlists;
    return setlists ? l10n.logbookAllSetlists : l10n.logbookAllItems;
  }

  /// "Weekly · last 4 weeks".
  String summary(AppLocalizations l10n) => switch (period) {
    ReportPeriod.day => l10n.logbookReportSummaryDay(span),
    ReportPeriod.week => l10n.logbookReportSummaryWeek(span),
    ReportPeriod.month => l10n.logbookReportSummaryMonth(span),
  };

  /// "All items · Weekly · last 4 weeks".
  String subtitle(AppLocalizations l10n) =>
      l10n.logbookReportSubtitle(scope(l10n), summary(l10n));

  ReportTemplate copyWith({
    String? name,
    ReportPeriod? period,
    int? span,
    bool? items,
    bool? setlists,
    ({String? id, String? title})? target,
  }) {
    final of = period ?? this.period;
    return ReportTemplate(
      name: name ?? this.name,
      period: of,
      span: (span ?? this.span).clamp(1, of.maxSpan),
      items: items ?? this.items,
      setlists: setlists ?? this.setlists,
      targetId: target == null ? targetId : target.id,
      targetTitle: target == null ? targetTitle : target.title,
    );
  }
}

/// "1h 12m", "38m", "2h".
String formatMinutes(AppLocalizations l10n, int minutes) {
  final h = minutes ~/ 60;
  final m = minutes % 60;
  if (h == 0) return l10n.logbookMinutes(m);
  return m == 0 ? l10n.logbookHours(h) : l10n.logbookHoursMinutes(h, m);
}

/// [value] as time or as a bare view count.
String formatAmount(AppLocalizations l10n, int value, LogbookMeasure m) =>
    m == LogbookMeasure.time
    ? formatMinutes(l10n, value)
    : NumberFormat.decimalPattern(l10n.localeName).format(value);
