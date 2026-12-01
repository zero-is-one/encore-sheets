import 'package:intl/intl.dart' show DateFormat;

import '../../core/l10n/l10n.dart';

/// When a snapshot was taken: "Today, 18:30", "Yesterday, 09:05", or the
/// date and time, in the user's language.
String snapshotTime(AppLocalizations l10n, DateTime t, {DateTime? now}) {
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

/// Why a snapshot was taken. The reason is saved in English in the
/// snapshot's file name (`Backups.snapshot`); known ones are shown in the
/// user's language, others as saved.
String snapshotReason(AppLocalizations l10n, String saved) => switch (saved) {
  'Automatic' => l10n.backupReasonAutomatic,
  'Before restore' => l10n.backupReasonBeforeRestore,
  'Before sync' => l10n.backupReasonBeforeSync,
  'Snapshot' => l10n.backupReasonSnapshot,
  _ => saved,
};
