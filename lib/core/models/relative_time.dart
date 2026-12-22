import '../l10n/l10n.dart';

/// Midnights between [from] and [to]: 1 from yesterday to today. Counted on
/// the calendar, as the day the clocks go forward has only 23 hours.
int calendarDays(DateTime from, DateTime to) => DateTime.utc(
  to.year,
  to.month,
  to.day,
).difference(DateTime.utc(from.year, from.month, from.day)).inDays;

/// "Just now", "1h ago", "Yesterday", "3 days ago", "Last week"… for [t]
/// against [now] (default: the clock), in [l10n]'s language. "Never" for
/// null.
String relativeTime(AppLocalizations l10n, DateTime? t, {DateTime? now}) {
  if (t == null) return l10n.timeNever;
  final n = now ?? DateTime.now();
  final d = n.difference(t);
  if (d.inMinutes < 1) return l10n.timeJustNow;
  if (d.inMinutes < 60) return l10n.timeMinutesAgo(d.inMinutes);
  final days = calendarDays(t, n);
  if (days == 0) return l10n.timeHoursAgo(d.inHours);
  if (days == 1) return l10n.timeYesterday;
  if (days < 7) return l10n.timeDaysAgo(days);
  if (days < 14) return l10n.timeLastWeek;
  if (days < 30) return l10n.timeWeeksAgo(days ~/ 7);
  if (days < 60) return l10n.timeLastMonth;
  return l10n.timeMonthsAgo(days ~/ 30);
}
