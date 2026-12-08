import 'package:encore_sheets/features/logbook/practice_log.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final log = PracticeLog.shared;
  tearDown(() => log.enabled = false);

  int minutesToday() => log
      .days(days: 1)
      .single
      .items
      .where((e) => e.id == 's9001')
      .fold(0, (sum, e) => sum + e.minutes);

  test('is off by default and ignores visits while off', () {
    expect(log.enabled, isFalse);
    final before = log.days();
    log.record(scoreId: 9001, title: 'Etude', seconds: 600, view: true);
    // Still the untouched sample logs.
    expect(log.days(), same(before));
  });

  test('records visits once turned on', () {
    log.enabled = true;
    log.record(scoreId: 9001, title: 'Etude', seconds: 600, view: true);
    expect(minutesToday(), 10);
    final today = log.days(days: 1).single.items.single;
    expect(today.views, 1);
  });

  test('goals and reports see every day logged, not just 90', () {
    log.enabled = true;
    final now = DateTime.now();
    final old = DateTime(now.year, now.month, now.day - 200);
    log.record(scoreId: 9002, title: 'Old', seconds: 600, at: old);
    final days = log.days();
    expect(days.length, greaterThanOrEqualTo(201));
    expect(days.first.date.isAfter(old), isFalse);
    expect(days.any((d) => d.items.any((e) => e.id == 's9002')), isTrue);
  });
}
