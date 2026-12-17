/// How often a checkpoint is kept.
enum CheckpointEvery {
  day,
  week,
  twoWeeks,
  month;

  /// Which day, week (from Monday), two weeks or month [t] is in, counted
  /// on this device's calendar.
  int periodOf(DateTime t) {
    final l = t.toLocal();
    final days =
        DateTime.utc(l.year, l.month, l.day).millisecondsSinceEpoch ~/
        Duration.millisecondsPerDay;
    // 1970 began on a Thursday.
    final week = (days + 3) ~/ 7;
    return switch (this) {
      day => days,
      CheckpointEvery.week => week,
      twoWeeks => week ~/ 2,
      month => l.year * 12 + l.month,
    };
  }

  /// How many of its unit (days, weeks, months) [keep] checkpoints go back.
  int reach(int keep) => this == twoWeeks ? keep * 2 : keep;
}

/// Which of a device's backups stay in a place. Each save adds one, and
/// the one before it goes, unless it was the last of its day, week, two
/// weeks or month: then it stays as a checkpoint. So there's one copy
/// that's always current, and older ones a steady step apart.
///
/// Periods without a backup don't count, so after a long break the copies
/// from before it stay.
abstract final class Checkpoints {
  /// The ones of [made] to keep: the newest, and [keep] checkpoints, one
  /// [every] day, week…; with [every] null, the ones just before it.
  static Set<DateTime> keep(
    Iterable<DateTime> made, {
    required CheckpointEvery? every,
    required int keep,
  }) {
    final all = made.toSet().toList()..sort((a, b) => b.compareTo(a));
    if (every == null) return all.take(keep + 1).toSet();
    final last = <int, DateTime>{};
    for (final t in all) {
      last.putIfAbsent(every.periodOf(t), () => t);
    }
    // The newest is the last of its own period.
    return last.values.take(keep + 1).toSet();
  }
}
