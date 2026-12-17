import 'package:intl/intl.dart' show DateFormat;

import '../../core/l10n/l10n.dart';

/// When a backup was made: "Today, 18:30", "Yesterday, 09:05", or the
/// date and time, in the user's language.
String backupTime(AppLocalizations l10n, DateTime t, {DateTime? now}) {
  final locale = l10n.localeName;
  final time = DateFormat.Hm(locale).format(t);
  final n = now ?? DateTime.now();
  final days = DateTime(
    n.year,
    n.month,
    n.day,
  ).difference(DateTime(t.year, t.month, t.day)).inDays;
  return switch (days) {
    0 => l10n.backupToday(time),
    1 => l10n.backupYesterday(time),
    _ => l10n.backupOnDate(DateFormat.yMd(locale).format(t), time),
  };
}

/// How far a backup last saved at [t] goes: "Backed up until 14:05",
/// "Backed up until yesterday, 18:40", or until the date and time.
String backupUntil(AppLocalizations l10n, DateTime t, {DateTime? now}) {
  final time = DateFormat.Hm(l10n.localeName).format(t);
  final n = now ?? DateTime.now();
  final today = DateTime(n.year, n.month, n.day);
  if (!t.isBefore(today)) return l10n.backupMenuUntil(time);
  return t.isBefore(DateTime(n.year, n.month, n.day - 1))
      ? l10n.backupMenuUntil(backupTime(l10n, t, now: n))
      : l10n.backupMenuUntilYesterday(time);
}

/// A folder by its last two names ("Documents › Encore Backups").
String folderLabel(String path) {
  final parts = path.split(RegExp(r'[/\\]')).where((s) => s.isNotEmpty);
  return parts.skip(parts.length < 2 ? 0 : parts.length - 2).join(' › ');
}
