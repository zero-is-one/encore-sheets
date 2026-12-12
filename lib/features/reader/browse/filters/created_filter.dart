/// The Created filter: a score or setlist added today, within the last
/// [days], or between two dates ([from]–[to], whole days, both included).
class CreatedFilter {
  const CreatedFilter.lastDays(int this.days) : from = null, to = null;

  CreatedFilter.between(DateTime from, DateTime to)
    : days = null,
      from = _day(from.isAfter(to) ? to : from),
      to = _day(from.isAfter(to) ? from : to);

  /// The quick choices offered beside a custom range.
  static const presets = [
    today,
    CreatedFilter.lastDays(7),
    CreatedFilter.lastDays(30),
  ];

  /// Added since midnight today.
  static const today = CreatedFilter.lastDays(0);

  /// Added within this many days of now; 0 means since midnight today
  /// (null: a custom range).
  final int? days;

  /// First and last day of a custom range (midnight, local time).
  final DateTime? from;
  final DateTime? to;

  bool get isRange => days == null;

  /// Whether something added at [at] matches. Never matches an unknown
  /// date.
  bool matches(DateTime? at, {required DateTime now}) {
    if (at == null) return false;
    if (days case final d?) {
      if (d == 0) return !at.isAfter(now) && !at.isBefore(_day(now));
      return !at.isAfter(now) && now.difference(at) <= Duration(days: d);
    }
    final end = DateTime(to!.year, to!.month, to!.day + 1);
    return !at.isBefore(from!) && at.isBefore(end);
  }

  @override
  bool operator ==(Object other) =>
      other is CreatedFilter &&
      other.days == days &&
      other.from == from &&
      other.to == to;

  @override
  int get hashCode => Object.hash(days, from, to);
}

DateTime _day(DateTime t) => DateTime(t.year, t.month, t.day);
