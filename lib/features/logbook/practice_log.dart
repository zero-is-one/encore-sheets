import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/storage/app_storage.dart';
import 'logbook_models.dart';
import 'logbook_sample_data.dart';

/// How many days the Analytics tab charts. Goals and reports see every
/// day logged.
const logbookChartDays = 90;

/// Seconds and opens of one score or setlist on one day.
class _Tally {
  _Tally(this.title, {this.seconds = 0, this.views = 0});

  String title;
  int seconds;
  int views;
}

/// What was played each day, and the goals and report templates, saved to
/// `logbook.json`. The reader [record]s every visit. Without saved storage
/// (tests) it starts with the sample logs. Off until the player turns it on
/// ([enabled]); until then nothing is recorded.
class PracticeLog extends ChangeNotifier {
  PracticeLog._();

  static final shared = PracticeLog._().._load();

  /// Reads `logbook.json` again (after a restore).
  void reload() {
    _enabled = false;
    _days.clear();
    goals.clear();
    reports.clear();
    _load();
    notifyListeners();
  }

  /// By day ('2026-11-30'), then by id ('s12' for a score, 'lspring' for a
  /// setlist).
  final Map<String, Map<String, _Tally>> _days = {};
  final List<Goal> goals = [];
  final List<ReportTemplate> reports = [];
  bool _sample = false;
  bool _enabled = false;

  /// Whether the reader's visits are recorded. Off by default, also for
  /// logbooks saved before this setting existed.
  bool get enabled => _enabled;

  /// Shows made-up days (nothing saved yet, or no storage): not the
  /// player's own practice.
  bool get isSample => _sample;
  set enabled(bool on) {
    if (on == _enabled) return;
    _enabled = on;
    changed();
  }

  static String _key(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  /// Adds [seconds] of reading (and an open, with [view]) of score
  /// [scoreId] today, and the same to setlist [setlistId] if given. Reads
  /// shorter than 5 seconds count only as an open. Does nothing while the
  /// log is off ([enabled]).
  void record({
    required int scoreId,
    required String title,
    int seconds = 0,
    bool view = false,
    String? setlistId,
    String? setlistTitle,
    DateTime? at,
  }) {
    if (!_enabled) return;
    var all = false;
    if (_sample) {
      _days.clear();
      _sample = false;
      all = true;
    }
    final key = _key(at ?? DateTime.now());
    final day = _days.putIfAbsent(key, () => {});
    var dirty = false;
    void add(String id, String name) {
      final had = day[id];
      final t = had ?? (day[id] = _Tally(name));
      if (had == null || t.title != name) dirty = true;
      t.title = name;
      if (seconds >= 5) {
        t.seconds += seconds;
        dirty = true;
      }
      if (view) {
        t.views++;
        dirty = true;
      }
    }

    add('s$scoreId', title);
    if (setlistId != null) add('l$setlistId', setlistTitle ?? 'Setlist');
    // Nothing new (a read too short to count): nothing to save.
    if (!dirty && !all) return;
    if (all) {
      changed();
      return;
    }
    // Only today's row is saved again, built when the save happens.
    AppStorage.writeParts(
      'logbook',
      whole: _toJson,
      part: (d) => _dayJson(_days[d]),
      keys: [key],
    );
    notifyListeners();
  }

  /// Whether [id] ('s12', 'lspring') was played on [date].
  bool played(DateTime date, String id) =>
      !_sample && (_days[_key(date)]?.containsKey(id) ?? false);

  /// Corrects what's logged for [id] on [date]: its [minutes] or [views] in
  /// all that day (null: as they are). Also while the log is off. Nothing
  /// logged stays nothing. Call [changed] when done.
  void correct(DateTime date, String id, {int? minutes, int? views}) {
    if (_sample) return;
    final t = _days[_key(date)]?[id];
    if (t == null) return;
    if (minutes != null) t.seconds = minutes * 60;
    if (views != null) t.views = views;
  }

  /// Takes out what's logged on [date] (null: on any day) for [id] (null:
  /// for everything). Returns how many entries went. Call [changed] when
  /// done.
  int erase({DateTime? date, String? id}) {
    if (_sample) return 0;
    var gone = 0;
    for (final key in date == null ? [..._days.keys] : [_key(date)]) {
      final day = _days[key];
      if (day == null) continue;
      final had = day.length;
      id == null ? day.clear() : day.remove(id);
      gone += had - day.length;
      if (day.isEmpty) _days.remove(key);
    }
    return gone;
  }

  /// The player's own correction of an entry (the Logbook's pencil): its
  /// [minutes] or [views] that day, saved. Returns what undoes it, which
  /// keeps anything played since; null when nothing changed.
  VoidCallback? fix(DateTime date, String id, {int? minutes, int? views}) {
    final t = _sample ? null : _days[_key(date)]?[id];
    if (t == null) return null;
    final (seconds, opens) = (t.seconds, t.views);
    // Shown rounded: the same minutes again keep the seconds.
    final same = minutes == null || minutes == (seconds / 60).round();
    correct(date, id, minutes: same ? null : minutes, views: views);
    final (lessSeconds, lessViews) = (seconds - t.seconds, opens - t.views);
    if (lessSeconds == 0 && lessViews == 0) return null;
    changed();
    return () => _putBack(date, id, t.title, lessSeconds, lessViews);
  }

  /// Takes out what's logged for [id] on [date], and saves. Returns what
  /// undoes it, as [fix] does.
  VoidCallback? remove(DateTime date, String id) {
    final t = _sample ? null : _days[_key(date)]?[id];
    if (t == null) return null;
    erase(date: date, id: id);
    changed();
    return () => _putBack(date, id, t.title, t.seconds, t.views);
  }

  void _putBack(
    DateTime date,
    String id,
    String title,
    int seconds,
    int views,
  ) {
    final day = _days.putIfAbsent(_key(date), () => {});
    final t = day.putIfAbsent(id, () => _Tally(title));
    t
      ..seconds = math.max(0, t.seconds + seconds)
      ..views = math.max(0, t.views + views);
    changed();
  }

  /// The last [days] days, oldest first, ending today: by default every
  /// day since the first one logged (at least [logbookChartDays]).
  List<DayLog> days({int? days}) {
    if (_sample) return sampleDayLogs;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final count = days ?? _daysSinceFirst(today);
    return [
      for (var i = count - 1; i >= 0; i--)
        // Calendar days, so a clock change never skips or repeats one.
        _dayLog(DateTime(today.year, today.month, today.day - i)),
    ];
  }

  int _daysSinceFirst(DateTime today) {
    var first = today;
    for (final k in _days.keys) {
      final d = DateTime.tryParse(k);
      if (d != null && d.isBefore(first)) first = d;
    }
    final since = DateTime.utc(
      today.year,
      today.month,
      today.day,
    ).difference(DateTime.utc(first.year, first.month, first.day)).inDays;
    return since + 1 < logbookChartDays ? logbookChartDays : since + 1;
  }

  DayLog _dayLog(DateTime date) {
    final d = _days[_key(date)] ?? const <String, _Tally>{};
    PlayEntry entry(MapEntry<String, _Tally> e) => PlayEntry(
      id: e.key,
      title: e.value.title,
      minutes: (e.value.seconds / 60).round(),
      views: e.value.views,
    );
    return DayLog(
      date: date,
      items: [
        for (final e in d.entries)
          if (e.key.startsWith('s')) entry(e),
      ],
      setlists: [
        for (final e in d.entries)
          if (e.key.startsWith('l')) entry(e),
      ],
    );
  }

  /// Saves and notifies (also after editing [goals] or [reports]).
  void changed() {
    AppStorage.write('logbook', _toJson());
    notifyListeners();
  }

  void _load() {
    if (!AppStorage.persistent) {
      _sample = true;
      goals.addAll(sampleGoals());
      reports.addAll(sampleReports);
      return;
    }
    final j = AppStorage.read('logbook');
    if (j == null) {
      // A first goal to start from.
      goals.add(
        const Goal(
          target: 30,
          measure: LogbookMeasure.time,
          term: GoalTerm.day,
        ),
      );
      reports.add(sampleReports.first);
      return;
    }
    _enabled = j['enabled'] as bool? ?? false;
    for (final e in ((j['days'] as Map?) ?? const {}).entries) {
      _days[e.key as String] = {
        for (final t in (e.value as Map).entries)
          if (t.value case final Map<Object?, Object?> v)
            t.key as String: _Tally(
              v['t'] as String? ?? '',
              seconds: v['s'] as int? ?? 0,
              views: v['v'] as int? ?? 0,
            ),
      };
    }
    goals.addAll([
      for (final g in (j['goals'] as List?) ?? const [])
        _goal((g as Map).cast()),
    ]);
    reports.addAll([
      for (final r in (j['reports'] as List?) ?? const [])
        _report((r as Map).cast()),
    ]);
  }

  static Map<String, Object?>? _dayJson(Map<String, _Tally>? day) => day == null
      ? null
      : {
          for (final t in day.entries)
            t.key: {
              't': t.value.title,
              's': t.value.seconds,
              'v': t.value.views,
            },
        };

  Map<String, Object?> _toJson() => {
    'enabled': _enabled,
    'days': {for (final d in _days.entries) d.key: _dayJson(d.value)},
    'goals': [
      for (final g in goals)
        {
          'target': g.target,
          'measure': g.measure.name,
          'term': g.term.name,
          'subject': g.subject.name,
          'id': g.targetId,
          'title': g.targetTitle,
        },
    ],
    'reports': [
      for (final r in reports)
        {
          'name': r.name,
          'period': r.period.name,
          'span': r.span,
          'items': r.items,
          'setlists': r.setlists,
          'id': r.targetId,
          'title': r.targetTitle,
        },
    ],
  };

  static Goal _goal(Map<String, Object?> j) => Goal(
    target: j['target'] as int? ?? 30,
    measure:
        LogbookMeasure.values.asNameMap()[j['measure']] ?? LogbookMeasure.time,
    term: GoalTerm.values.asNameMap()[j['term']] ?? GoalTerm.day,
    subject:
        LogbookSubject.values.asNameMap()[j['subject']] ?? LogbookSubject.items,
    targetId: j['id'] as String?,
    targetTitle: j['title'] as String?,
  );

  static ReportTemplate _report(Map<String, Object?> j) => ReportTemplate(
    name: j['name'] as String? ?? 'Report',
    period: ReportPeriod.values.asNameMap()[j['period']] ?? ReportPeriod.week,
    span: j['span'] as int? ?? 4,
    items: j['items'] as bool? ?? true,
    setlists: j['setlists'] as bool? ?? false,
    targetId: j['id'] as String?,
    targetTitle: j['title'] as String?,
    // One saved with more than its period allows is brought within it.
  ).copyWith();
}
