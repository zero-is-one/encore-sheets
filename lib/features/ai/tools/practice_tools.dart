import '../../logbook/logbook_math.dart';
import '../../logbook/logbook_models.dart';
import '../../logbook/practice_log.dart';
import '../ai_models.dart';
import 'tool_kit.dart';

/// The practice log, for an assistant the user lets use it
/// ([AiAssistant.practice]): time and opens per score and setlist over
/// recent days, and the goals with how far along they are.
abstract final class PracticeTools {
  static final all = [
    McpTool(
      name: 'get_practice',
      title: 'Get practice log',
      description:
          'Practice over the last days: minutes and opens per score and '
          'per setlist, minutes per day, and practice goals with progress. '
          'daily also lists what was played each day, for '
          'update_practice_log and delete_practice_log. Only while the user '
          'allows this assistant in Tools › Connect an AI.',
      properties: {
        'days': Schema.integer(
          'How many days back, default 30',
          min: 1,
          max: 365,
        ),
        'daily': Schema.flag,
      },
      readOnly: true,
      run: _practice,
    ),
  ];

  /// Throws unless the user lets [by] use the practice log.
  static void checkAllowed(AiAssistant by) {
    if (!by.practice) {
      throw ToolError(
        'The user has turned off the practice log for this assistant. '
        'They can allow it in Encore Sheets › Tools › Connect an AI.',
      );
    }
  }

  static Map<String, Object?> _practice(
    Map<String, Object?> args,
    AiAssistant by,
  ) {
    checkAllowed(by);
    final log = PracticeLog.shared;
    if (log.isSample) {
      return {
        'logging': log.enabled,
        'message': 'No practice has been recorded yet.',
      };
    }
    final days = args.integer('days', min: 1, max: 365) ?? 30;
    final logs = log.days(days: days);
    Map<String, Map<String, Object?>> tally(LogbookSubject subject) {
      final out = <String, Map<String, Object?>>{};
      final seconds = <String, int>{};
      for (final d in logs) {
        for (final e in d.entries(subject)) {
          final t = out[e.id] ??= {
            'id': _id(e.id),
            'title': e.title,
            'minutes': 0,
            'opens': 0,
          };
          final all = seconds[e.id] = (seconds[e.id] ?? 0) + e.seconds;
          t['minutes'] = toMinutes(all);
          t['opens'] = (t['opens']! as int) + e.views;
          t['last_played'] = day(d.date);
        }
      }
      return out;
    }

    List<Map<String, Object?>> ranked(LogbookSubject s) =>
        tally(s).values.toList()..sort(
          (a, b) => (b['minutes']! as int).compareTo(a['minutes']! as int),
        );
    final daily = args.flag('daily');
    List<Map<String, Object?>> entries(List<PlayEntry> of) => [
      for (final e in of)
        {
          'id': _id(e.id),
          'title': e.title,
          'minutes': e.minutes,
          'opens': e.views,
        },
    ];
    final all = log.days();
    return {
      'logging': log.enabled,
      'days': days,
      'per_day': [
        for (final d in logs)
          if (d.total(LogbookSubject.items, LogbookMeasure.time) > 0 ||
              (daily && (d.items.isNotEmpty || d.setlists.isNotEmpty)))
            {
              'date': day(d.date),
              'minutes': d.total(LogbookSubject.items, LogbookMeasure.time),
              if (daily) 'scores': entries(d.items),
              if (daily && d.setlists.isNotEmpty)
                'setlists': entries(d.setlists),
            },
      ],
      'scores': ranked(LogbookSubject.items),
      'setlists': ranked(LogbookSubject.setlists),
      'goals': [
        for (final (i, g) in log.goals.indexed)
          {
            'index': i,
            'for': g.targetTitle ?? 'All practice',
            'term': g.term.name,
            'target': g.target,
            'measure': g.measure == LogbookMeasure.time ? 'minutes' : 'opens',
            'this_term': goalHistory(g, all).lastOrNull?.amount ?? 0,
          },
      ],
    };
  }

  /// A log id ('s12', 'lspring') as the other tools give it.
  static Object _id(String id) {
    final rest = id.substring(1);
    return id.startsWith('s') ? int.tryParse(rest) ?? rest : rest;
  }
}
