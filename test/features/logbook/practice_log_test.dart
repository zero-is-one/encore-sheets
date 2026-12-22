import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/features/logbook/logbook_models.dart';
import 'package:encore_sheets/features/logbook/practice_log.dart';
import 'package:encore_sheets/l10n/app_localizations_en.dart';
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

  test('an entry can be changed or removed, and put back', () {
    log.enabled = true;
    final now = DateTime.now();
    int minutes(String id) => log
        .days(days: 1)
        .single
        .items
        .where((e) => e.id == id)
        .fold(0, (sum, e) => sum + e.minutes);
    log.record(scoreId: 9010, title: 'Waltz', seconds: 600);
    final undo = log.fix(now, 's9010', minutes: 25)!;
    expect(minutes('s9010'), 25);
    // Played on meanwhile: undo keeps that.
    log.record(scoreId: 9010, title: 'Waltz', seconds: 300);
    undo();
    expect(minutes('s9010'), 15);
    // The same minutes again are no change.
    expect(log.fix(now, 's9010', minutes: 15), isNull);

    final back = log.remove(now, 's9010')!;
    expect(minutes('s9010'), 0);
    back();
    expect(minutes('s9010'), 15);
    expect(log.remove(now, 's404'), isNull);
  });

  test('goals and reports use the name a score or setlist has now', () {
    Library.shared = Library.sample();
    final library = Library.shared;
    final l10n = AppLocalizationsEn();
    final score = library.scores.first;
    final setlist = library.setlists.first;
    final goal = Goal(
      target: 10,
      measure: LogbookMeasure.time,
      term: GoalTerm.day,
      targetId: 's${score.id}',
      targetTitle: score.title,
    );
    final report = ReportTemplate(
      name: 'Report',
      period: ReportPeriod.week,
      span: 4,
      targetId: 'l${setlist.id}',
      targetTitle: setlist.name,
    );
    library
      ..update(score.copyWith(title: 'Renamed'))
      ..saveSetlist(setlist.copyWith(name: 'Tour'));
    expect(goal.title(l10n), 'Renamed');
    expect(report.scope(l10n), 'Tour');
    // Gone: the name it had when it was picked.
    expect(targetTitleNow('s987654', 'Old'), 'Old');
    expect(targetTitleNow('lgone', 'Old set'), 'Old set');
  });
}
