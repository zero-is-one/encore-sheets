import '../../logbook/practice_log.dart';
import '../ai_models.dart';
import '../ai_store.dart';
import 'backup_tools.dart';
import 'practice_log_tools.dart';
import 'practice_tools.dart';
import 'tool_kit.dart';

/// Correcting and deleting what's in the practice log, for an assistant the
/// user lets use it. Entries are a score's or a setlist's total for a day.
abstract final class PracticeEditTools {
  static const maxEntries = 500;

  static final all = [
    McpTool(
      name: 'update_practice_log',
      title: 'Update practice log',
      description:
          'Corrects entries of the practice log: the minutes or opens of a '
          'score or setlist in all on a day, as get_practice with daily '
          'lists them. A setlist\'s minutes are counted apart from its '
          'scores\'. To add practice, use log_practice. Needs a recent '
          'backup: see get_backup_status.',
      properties: {
        'changes': {
          'type': 'array',
          'maxItems': maxEntries,
          'items': {
            'type': 'object',
            'properties': {
              'date': Schema.string('YYYY-MM-DD'),
              'score_id': Schema.scoreId,
              'setlist_id': Schema.string('Instead of score_id'),
              'minutes': Schema.integer('In all that day', min: 0, max: 1440),
              'opens': Schema.integer('In all that day', min: 0, max: 10000),
            },
            'required': ['date'],
          },
        },
        'skip_backup': Schema.skipBackup,
      },
      required: ['changes'],
      destructive: true,
      run: _update,
    ),
    McpTool(
      name: 'delete_practice_log',
      title: 'Delete from practice log',
      description:
          'Deletes from the practice log: a score or setlist on a date, on '
          'every day (no date), or everything on a date (no score_id or '
          'setlist_id). It can\'t be undone: confirm with the user first. '
          'Needs a recent backup: see get_backup_status.',
      properties: {
        'entries': {
          'type': 'array',
          'maxItems': maxEntries,
          'items': {
            'type': 'object',
            'properties': {
              'date': Schema.string('YYYY-MM-DD'),
              'score_id': Schema.scoreId,
              'setlist_id': Schema.string('Instead of score_id'),
            },
          },
        },
        'skip_backup': Schema.skipBackup,
      },
      required: ['entries'],
      destructive: true,
      run: _delete,
    ),
  ];

  /// The log's id for what [m] names. It may have left the library since:
  /// its practice is still logged.
  static String? _id(Map<String, Object?> m) {
    final score = m.integer('score_id');
    final setlist = m.text('setlist_id');
    if (score != null && setlist != null) {
      throw ToolError('Give score_id or setlist_id, not both');
    }
    if (score != null) return 's$score';
    return setlist == null ? null : 'l$setlist';
  }

  static DateTime? _date(Map<String, Object?> m) {
    final text = m.text('date');
    return text == null ? null : PracticeLogTools.parseDay(text);
  }

  static Map<String, Object?> _update(
    Map<String, Object?> args,
    AiAssistant by,
  ) {
    PracticeTools.checkAllowed(by);
    final log = PracticeLog.shared;
    // Check everything first: a mistake anywhere changes nothing.
    final changes = args.each('changes', max: maxEntries, (m) {
      final date = _date(m) ?? (throw ToolError('date is required'));
      final id = _id(m) ?? (throw ToolError('Give score_id or setlist_id'));
      final minutes = m.integer('minutes', min: 0, max: 1440);
      final opens = m.integer('opens', min: 0, max: 10000);
      if (minutes == null && opens == null) {
        throw ToolError('Give minutes or opens');
      }
      if (!log.played(date, id)) {
        throw ToolError(
          'Nothing is logged for it on ${day(date)}. Use get_practice with '
          'daily.',
        );
      }
      return (date: date, id: id, minutes: minutes, opens: opens);
    });
    BackupTools.guard(args, by);
    for (final c in changes) {
      log.correct(c.date, c.id, minutes: c.minutes, views: c.opens);
    }
    log.changed();
    AiStore.shared.report(by, AiActivityKind.practiceLogChanged);
    return {'changed': changes.length};
  }

  static Map<String, Object?> _delete(
    Map<String, Object?> args,
    AiAssistant by,
  ) {
    PracticeTools.checkAllowed(by);
    final entries = args.each('entries', max: maxEntries, (m) {
      final date = _date(m);
      final id = _id(m);
      if (date == null && id == null) {
        throw ToolError('Give date, score_id or setlist_id');
      }
      return (date: date, id: id);
    });
    BackupTools.guard(args, by);
    final log = PracticeLog.shared;
    var gone = 0;
    for (final e in entries) {
      gone += log.erase(date: e.date, id: e.id);
    }
    if (gone > 0) {
      log.changed();
      AiStore.shared.report(by, AiActivityKind.practiceLogChanged);
    }
    return {
      'deleted': gone,
      if (gone == 0) 'message': 'Nothing was logged for those.',
    };
  }
}
