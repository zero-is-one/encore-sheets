import 'dart:convert';

import 'package:encore_sheets/core/csv_file.dart';
import 'package:encore_sheets/core/l10n/l10n.dart';
import 'package:encore_sheets/features/logbook/export/practice_csv.dart';
import 'package:encore_sheets/features/logbook/logbook_models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

/// Ids no score in the library has, so the logged titles stay.
PlayEntry _score(String title, int seconds, {int views = 1}) => PlayEntry(
  id: 's9${title.length}',
  title: title,
  seconds: seconds,
  views: views,
);

final _logs = [
  // A Saturday, then nothing until the Tuesday ten days later.
  DayLog(
    date: DateTime(2026, 11, 28),
    items: [_score('Waltz', 100)],
    setlists: const [],
  ),
  for (var d = 29; d < 38; d++)
    DayLog(date: DateTime(2026, 11, d), items: const [], setlists: const []),
  DayLog(
    date: DateTime(2026, 12, 8),
    items: [_score('Air', 80), _score('Minuet', 600, views: 2)],
    setlists: const [
      PlayEntry(id: 'lgone', title: 'Recital', seconds: 680, views: 1),
    ],
  ),
];

void main() {
  setUpAll(initializeDateFormatting);
  final l10n = lookupAppLocalizations(const Locale('en'));

  CsvFile make({
    DateTime? from,
    bool totals = false,
    ReportPeriod period = ReportPeriod.week,
    bool setlists = false,
  }) => practiceCsv(
    l10n,
    CsvChoice(
      from: from ?? DateTime(2026),
      to: DateTime(2026, 12, 25),
      totals: totals,
      period: period,
      setlists: setlists,
    ),
    _logs,
    firstWeekday: DateTime.sunday,
  );

  test('every entry: newest day first, most played first', () {
    final file = make();
    expect(file.name, 'Practice log 2026-01-01 to 2026-12-25');
    expect(file.columns, ['Date', 'Score', 'Composer', 'Minutes', 'Views']);
    expect(file.rows, [
      ['2026-12-08', 'Minuet', '', 10, 2],
      ['2026-12-08', 'Air', '', 1, 1],
      ['2026-11-28', 'Waltz', '', 2, 1],
    ]);
  });

  test('only the days chosen', () {
    expect(make(from: DateTime(2026, 11, 29)).rows, hasLength(2));
    expect(make(from: DateTime(2026, 12, 9)).rows, isEmpty);
    expect(make(from: DateTime(2026, 12, 9), totals: true).rows, isEmpty);
  });

  test('a setlist never shares a minutes column with scores', () {
    final file = make(setlists: true);
    expect(file.columns.sublist(4, 6), ['Score minutes', 'Setlist minutes']);
    expect(file.rows[0].sublist(1), ['Score', 'Minuet', '', 10, '', 2]);
    expect(file.rows[2].sublist(1), ['Setlist', 'Recital', '', '', 11, 1]);
  });

  test('totals add up seconds, and keep the weeks without playing', () {
    expect(make(totals: true).rows, [
      ['2026-12-20', 0, 0],
      ['2026-12-13', 0, 0],
      ['2026-12-06', 11, 3],
      ['2026-11-29', 0, 0],
      ['2026-11-22', 2, 1],
    ]);
    expect(
      make(totals: true, period: ReportPeriod.month, setlists: true).rows,
      [
        ['2026-12', 11, 3, 11, 1],
        ['2026-11', 2, 1, 0, 0],
      ],
    );
  });

  test('a title is quoted when it must be, and never a formula', () {
    const file = CsvFile(
      name: 'x',
      columns: ['Score', 'Minutes'],
      rows: [
        ['Für "Elise", easy', 5],
        ['=1+1', 6],
        ['a;b', 7],
      ],
    );
    expect(
      utf8.decode(file.bytes(separator: ',').sublist(3)),
      'Score,Minutes\r\n"Für ""Elise"", easy",5\r\n\'=1+1,6\r\na;b,7\r\n',
    );
    expect(file.bytes().take(3), [0xEF, 0xBB, 0xBF]);
    expect(utf8.decode(file.bytes(separator: ';')), contains('"a;b";7'));
  });

  test('semicolons where numbers have a decimal comma', () {
    for (final (region, separator) in [
      (const Locale('en', 'US'), ','),
      (const Locale('de', 'DE'), ';'),
      (const Locale('de', 'CH'), ','),
      (const Locale('en', 'DE'), ';'),
      (const Locale('en', 'NL'), ';'),
      (const Locale('en', 'SE'), ';'),
      (const Locale('en', 'GB'), ','),
      (const Locale('es', 'ES'), ';'),
      (const Locale('es', 'AR'), ';'),
      (const Locale('es', 'GT'), ','),
      (const Locale('es', 'PE'), ','),
      (const Locale('es', 'DO'), ','),
      (const Locale('es', 'MX'), ','),
      (const Locale('pt', 'BR'), ';'),
      (const Locale('fr', 'CA'), ';'),
      (const Locale('xx'), ','),
    ]) {
      expect(localCsvSeparator(region), separator, reason: '$region');
    }
  });
}
