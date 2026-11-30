import '../l10n/l10n.dart';

/// "Just now", "1h ago", "Yesterday", "3 days ago", "Last week"… for [t]
/// against [now] (default: the clock), in [l10n]'s language. "Never" for
/// null.
String relativeTime(AppLocalizations l10n, DateTime? t, {DateTime? now}) {
  if (t == null) return l10n.timeNever;
  final n = now ?? DateTime.now();
  final d = n.difference(t);
  if (d.inMinutes < 1) return l10n.timeJustNow;
  if (d.inMinutes < 60) return l10n.timeMinutesAgo(d.inMinutes);
  final today = DateTime(n.year, n.month, n.day);
  final day = DateTime(t.year, t.month, t.day);
  final days = today.difference(day).inDays;
  if (days == 0) return l10n.timeHoursAgo(d.inHours);
  if (days == 1) return l10n.timeYesterday;
  if (days < 7) return l10n.timeDaysAgo(days);
  if (days < 14) return l10n.timeLastWeek;
  if (days < 30) return l10n.timeWeeksAgo(days ~/ 7);
  if (days < 60) return l10n.timeLastMonth;
  return l10n.timeMonthsAgo(days ~/ 30);
}
