import '../../../core/models/relative_time.dart';
import '../../logbook/logbook_models.dart';
import '../../logbook/practice_log.dart';
import '../ai_models.dart';
import '../ai_store.dart';
import 'backup_tools.dart';
import 'practice_tools.dart';
import 'tool_kit.dart';

/// Writing to the practice log, for an assistant the user lets use it
/// ([AiAssistant.practice]): practice done away from the app ("20 minutes
/// on the Bach this morning"), and practice goals.
abstract final class PracticeLogTools {
  /// How far back practice can be logged.
  static const maxDaysBack = 60;
  static const maxMinutes = 600;

  static final all = [
    const McpTool(
      name: 'turn_on_practice_logging',
      title: 'Turn on practice logging',
      description:
          'Turns on "Keep a practice log" in the Logbook: from then on the '
          'app records how long the user reads each score and setlist, and '
          'how often they open them. Only when the user asks for it or '
          'agrees to it. They can turn it off in the Logbook.',
      properties: {},
      run: _turnOn,
    ),
    McpTool(
      name: 'log_practice',
      title: 'Log practice',
      description:
          'Adds practice to the logbook, such as time the user practiced '
          'a score away from the app. Each entry adds minutes and one open '
          'to a score on a day (today unless date is given, up to '
          '$maxDaysBack days back), and to a setlist if given. Only when '
          'the user allows this assistant to use the practice log and '
          'logging is on (see turn_on_practice_logging). Tell the user what '
          'you logged.',
      properties: {
        'entries': {
          'type': 'array',
          'maxItems': 50,
          'items': {
            'type': 'object',
            'properties': {
              'score_id': Schema.scoreId,
              'minutes': Schema.integer('Minutes', min: 1, max: maxMinutes),
              'date': Schema.string('YYYY-MM-DD, default today'),
              'setlist_id': Schema.string('Setlist practiced, if any'),
            },
            'required': ['score_id', 'minutes'],
          },
        },
      },
      required: ['entries'],
      run: _log,
    ),
    McpTool(
      name: 'create_goal',
      title: 'Create practice goal',
      description:
          'Adds a practice goal: a least amount of minutes or opens per '
          'day, week, month or in all, for one score, one setlist, or all '
          'practice (neither given). See get_practice for the goals there '
          'and how far along they are.',
      properties: {
        'target': Schema.integer('Minutes or opens', min: 1, max: 100000),
        'measure': {
          'type': 'string',
          'enum': ['minutes', 'opens'],
        },
        'term': {
          'type': 'string',
          'enum': ['day', 'week', 'month', 'all_time'],
        },
        'score_id': Schema.scoreId,
        'setlist_id': Schema.string('Setlist id'),
      },
      required: ['target', 'measure', 'term'],
      run: _createGoal,
    ),
    McpTool(
      name: 'delete_goal',
      title: 'Delete practice goal',
      description:
          'Deletes a practice goal by its index in get_practice. Needs a '
          'recent backup: see get_backup_status.',
      properties: {
        'index': Schema.integer('From get_practice', min: 0),
        'skip_backup': Schema.skipBackup,
      },
      required: ['index'],
      destructive: true,
      run: _deleteGoal,
    ),
  ];

  static Map<String, Object?> _turnOn(
    Map<String, Object?> args,
    AiAssistant by,
  ) {
    PracticeTools.checkAllowed(by);
    final log = PracticeLog.shared;
    if (!log.enabled) {
      log.enabled = true;
      AiStore.shared.report(by, AiActivityKind.practiceLoggingOn);
    }
    return {'logging': true};
  }

  static Map<String, Object?> _log(Map<String, Object?> args, AiAssistant by) {
    PracticeTools.checkAllowed(by);
    final log = PracticeLog.shared;
    if (!log.enabled) {
      throw ToolError(
        'Practice logging is off, so nothing was logged. Ask the user '
        'whether to turn it on: if yes, call turn_on_practice_logging and '
        'then repeat this call.',
      );
    }
    final raw = args['entries'];
    if (raw is! List || raw.isEmpty) {
      throw ToolError('entries must list at least one entry');
    }
    // Check everything first: a mistake anywhere logs nothing.
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final entries =
        <
          ({
            int id,
            String title,
            int minutes,
            DateTime at,
            String? setlistId,
            String? setlistName,
          })
        >[];
    for (final (i, r) in raw.indexed) {
      if (r is! Map) throw ToolError('entries[$i] must be an object');
      final e = r.cast<String, Object?>();
      try {
        final s = e.score('score_id');
        final minutes = e.integer('minutes', min: 1, max: maxMinutes);
        if (minutes == null) throw ToolError('minutes is required');
        final at = _date(e.text('date'), today);
        final l = e['setlist_id'] == null ? null : e.setlist('setlist_id');
        entries.add((
          id: s.id,
          title: s.title,
          minutes: minutes,
          at: at,
          setlistId: l?.id,
          setlistName: l?.name,
        ));
      } on ToolError catch (x) {
        throw ToolError('entries[$i]: ${x.message}');
      }
    }
    for (final e in entries) {
      log.record(
        scoreId: e.id,
        title: e.title,
        seconds: e.minutes * 60,
        view: true,
        setlistId: e.setlistId,
        setlistTitle: e.setlistName,
        at: e.at,
      );
    }
    AiStore.shared.report(by, AiActivityKind.practiceLogged);
    return {
      'logged': [
        for (final e in entries)
          {
            'score_id': e.id,
            'title': e.title,
            'minutes': e.minutes,
            'date': day(e.at),
            if (e.setlistName != null) 'setlist': e.setlistName,
          },
      ],
    };
  }

  /// The day [text] names ("2026-12-11").
  static DateTime parseDay(String text) {
    final parsed = DateTime.tryParse(text);
    if (parsed == null || text.length != 10 || day(parsed) != text) {
      throw ToolError('date must be YYYY-MM-DD');
    }
    return parsed;
  }

  /// The day [text] names, [today] when null; within the
  /// last [maxDaysBack] days.
  static DateTime _date(String? text, DateTime today) {
    if (text == null || text.isEmpty) return today;
    final d = parseDay(text);
    // Midday, so the day stays the same whatever the clock does.
    final at = DateTime(d.year, d.month, d.day, 12);
    if (at.isAfter(today.add(const Duration(days: 1)))) {
      throw ToolError('date can\'t be in the future');
    }
    if (calendarDays(d, today) > maxDaysBack) {
      throw ToolError('date must be within the last $maxDaysBack days');
    }
    return at;
  }

  static Map<String, Object?> _createGoal(
    Map<String, Object?> args,
    AiAssistant by,
  ) {
    PracticeTools.checkAllowed(by);
    final target = args.integer('target', min: 1, max: 100000);
    if (target == null) throw ToolError('target is required');
    final measure = switch (args.text('measure')) {
      'minutes' => LogbookMeasure.time,
      'opens' => LogbookMeasure.views,
      _ => throw ToolError('measure must be minutes or opens'),
    };
    final term = switch (args.text('term')) {
      'day' => GoalTerm.day,
      'week' => GoalTerm.week,
      'month' => GoalTerm.month,
      'all_time' => GoalTerm.allTime,
      _ => throw ToolError('term must be day, week, month or all_time'),
    };
    if (args['score_id'] != null && args['setlist_id'] != null) {
      throw ToolError('Give score_id or setlist_id, not both');
    }
    final Goal goal;
    if (args['score_id'] != null) {
      final s = args.score('score_id');
      goal = Goal(
        target: target,
        measure: measure,
        term: term,
        targetId: 's${s.id}',
        targetTitle: s.title,
      );
    } else if (args['setlist_id'] != null) {
      final l = args.setlist('setlist_id');
      goal = Goal(
        target: target,
        measure: measure,
        term: term,
        subject: LogbookSubject.setlists,
        targetId: 'l${l.id}',
        targetTitle: l.name,
      );
    } else {
      goal = Goal(target: target, measure: measure, term: term);
    }
    final log = PracticeLog.shared;
    bool sameGoal(Goal g) =>
        g.target == goal.target &&
        g.measure == goal.measure &&
        g.term == goal.term &&
        g.targetId == goal.targetId;
    final same = log.goals.any(sameGoal);
    if (!same) {
      log.goals.add(goal);
      log.changed();
      AiStore.shared.report(by, AiActivityKind.goalsChanged);
    }
    return {
      'created': !same,
      if (same) 'message': 'That goal is already there.',
      'index': log.goals.indexWhere(sameGoal),
    };
  }

  static Map<String, Object?> _deleteGoal(
    Map<String, Object?> args,
    AiAssistant by,
  ) {
    PracticeTools.checkAllowed(by);
    final log = PracticeLog.shared;
    final i = args.integer('index', min: 0);
    if (i == null || i >= log.goals.length) {
      throw ToolError(
        'No goal with index ${args['index']}: there are '
        '${log.goals.length}. Use get_practice.',
      );
    }
    BackupTools.guard(args, by);
    final gone = log.goals.removeAt(i);
    log.changed();
    AiStore.shared.report(by, AiActivityKind.goalsChanged);
    return {
      'deleted': {
        'for': gone.targetTitle ?? 'All practice',
        'term': gone.term.name,
        'target': gone.target,
      },
      'goals_left': log.goals.length,
    };
  }
}
