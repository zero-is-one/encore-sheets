/// Which of a device's cloud backups are kept: the newest [newest], the
/// last one of each of the [weeks] weeks before the newest, and the last
/// one of each of the [months] months before it. A library that was
/// emptied, or rebuilt from its PDFs, can so be backed up for a long time
/// before the last good copy goes.
///
/// Weeks (from Monday) and months without a backup don't count, so after a
/// long break the copies from before it stay. Both are in UTC, like the
/// file names, so a change of time zone moves no backup to another week.
abstract final class CloudBackupRetention {
  static const newest = 3;
  static const weeks = 4;
  static const months = 6;

  /// The most that are kept for one device.
  static const most = newest + weeks + months;

  /// The ones of [made] to keep.
  static Set<DateTime> keep(Iterable<DateTime> made) {
    final all = made.toSet().toList()..sort((a, b) => b.compareTo(a));
    return {
      ...all.take(newest),
      ..._lastOfEach(all, _week, weeks),
      ..._lastOfEach(all, _month, months),
    };
  }

  /// The last of each of the [count] periods before the one of the newest
  /// (which the newest is the last of). [all] is newest first.
  static Iterable<DateTime> _lastOfEach(
    List<DateTime> all,
    int Function(DateTime) period,
    int count,
  ) {
    final last = <int, DateTime>{};
    for (final t in all) {
      last.putIfAbsent(period(t), () => t);
    }
    return last.values.skip(1).take(count);
  }

  /// Weeks since the one 1970 began in (on a Thursday).
  static int _week(DateTime t) =>
      (t.millisecondsSinceEpoch ~/ Duration.millisecondsPerDay + 3) ~/ 7;

  static int _month(DateTime t) {
    final u = t.toUtc();
    return u.year * 12 + u.month;
  }
}
