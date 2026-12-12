import '../../logbook/logbook_math.dart';
import '../../logbook/logbook_models.dart';
import '../../logbook/practice_log.dart';
import '../ai_models.dart';
import 'tool_kit.dart';

/// The practice log, for an assistant the user has allowed to read it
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
          'Only when the user allows this assistant in Tools › AI '
          'connections.',
      properties: {
        'days': Schema.integer(
          'How many days back, default 30',
          min: 1,
          max: 365,
        ),
      },
      readOnly: true,
      run: _practice,
    ),
  ];

  /// Throws unless the user lets [by] use the practice log.
  static void checkAllowed(AiAssistant by) {
    if (!by.practice) {
      throw ToolError(
        'The user hasn’t let this assistant use the practice log. They '
        'can allow it in Encore Sheets › Tools › Connect an AI.',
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
      for (final d in logs) {
        for (final e in d.entries(subject)) {
          final t = out[e.id] ??= {
            'id': _id(e.id),
            'title': e.title,
            'minutes': 0,
            'opens': 0,
          };
          t['minutes'] = (t['minutes']! as int) + e.minutes;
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
    final all = log.days();
    return {
      'logging': log.enabled,
      'days': days,
      'per_day': [
        for (final d in logs)
          if (d.total(LogbookSubject.items, LogbookMeasure.time) > 0)
            {
              'date': day(d.date),
              'minutes': d.total(LogbookSubject.items, LogbookMeasure.time),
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
