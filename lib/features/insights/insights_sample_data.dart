import 'dart:math';

import '../../core/sample_data/sample_library.dart';
import 'insights_models.dart';

/// How many days the analytics keep.
const insightsDays = 90;

/// Ninety days of made-up playing, oldest first, ending today. Seeded, so
/// it's the same on every open.
final List<DayLog> sampleDayLogs = _buildLogs();

List<DayLog> _buildLogs() {
  final rnd = Random(7);
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  // A handful of pieces in rotation, the first ones played most.
  final rotation = sampleScores.take(8).toList();
  return [
    for (var i = insightsDays - 1; i >= 0; i--)
      _day(today.subtract(Duration(days: i)), rotation, rnd),
  ];
}

DayLog _day(DateTime date, List<Score> rotation, Random rnd) {
  // About one day in five off, and lighter weekends.
  final off = rnd.nextDouble() < 0.2;
  final weekend = date.weekday >= DateTime.saturday;
  final items = <PlayEntry>[];
  if (!off) {
    final count = 1 + rnd.nextInt(weekend ? 2 : 4);
    final picked = <int>{};
    while (picked.length < count) {
      // Weighted toward the start of the rotation.
      picked.add((pow(rnd.nextDouble(), 1.6) * rotation.length).floor());
    }
    for (final i in picked) {
      final s = rotation[i];
      items.add(
        PlayEntry(
          id: 's${s.id}',
          title: s.title,
          minutes: 5 + rnd.nextInt(weekend ? 20 : 40),
          views: 1 + rnd.nextInt(4),
        ),
      );
    }
  }
  final setlists = <PlayEntry>[];
  if (!off && rnd.nextDouble() < 0.35) {
    final l = sampleSetlists[rnd.nextInt(sampleSetlists.length)];
    setlists.add(
      PlayEntry(
        id: 'l${l.id}',
        title: l.name,
        minutes: 15 + rnd.nextInt(30),
        views: 1 + rnd.nextInt(2),
      ),
    );
  }
  return DayLog(date: date, items: items, setlists: setlists);
}

/// Every item and setlist a goal or report can be about, by subject.
List<({InsightsSubject subject, String id, String title})> insightsTargets() =>
    [
      for (final s in sampleScores.take(8))
        (subject: InsightsSubject.items, id: 's${s.id}', title: s.title),
      for (final l in sampleSetlists)
        (subject: InsightsSubject.setlists, id: 'l${l.id}', title: l.name),
    ];

List<Goal> sampleGoals() {
  final first = sampleScores.first;
  final setlist = sampleSetlists.first;
  return [
    const Goal(target: 30, measure: InsightsMeasure.time, term: GoalTerm.day),
    const Goal(target: 300, measure: InsightsMeasure.time, term: GoalTerm.week),
    Goal(
      target: 10,
      measure: InsightsMeasure.views,
      term: GoalTerm.week,
      targetId: 's${first.id}',
      targetTitle: first.title,
    ),
    Goal(
      target: 4,
      measure: InsightsMeasure.views,
      term: GoalTerm.month,
      subject: InsightsSubject.setlists,
      targetId: 'l${setlist.id}',
      targetTitle: setlist.name,
    ),
    const Goal(
      target: 3000,
      measure: InsightsMeasure.time,
      term: GoalTerm.allTime,
    ),
  ];
}

const sampleReports = [
  ReportTemplate(
    name: 'Weekly lesson report',
    period: ReportPeriod.week,
    span: 4,
  ),
  ReportTemplate(
    name: 'Monthly overview',
    period: ReportPeriod.month,
    span: 3,
    setlists: true,
  ),
];
