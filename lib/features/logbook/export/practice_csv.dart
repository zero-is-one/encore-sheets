/// The practice log as a spreadsheet: which rows, over which days, and the
/// CSV file they make.
library;

import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' show Locale, PlatformDispatcher;

import 'package:intl/intl.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/library/library.dart';
import '../logbook_math.dart';
import '../logbook_models.dart';

/// The quick choices of days, counted back from today.
enum CsvSpan { days30, days90, thisYear, all }

/// What goes in the file. [from] and [to] are days, both included.
class CsvChoice {
  const CsvChoice({
    required this.from,
    required this.to,
    this.totals = false,
    this.period = ReportPeriod.week,
    this.setlists = false,
  });

  final DateTime from;
  final DateTime to;

  /// A row for each [period] instead of one for each entry.
  final bool totals;
  final ReportPeriod period;

  /// Setlists too, their minutes apart from the scores'.
  final bool setlists;

  CsvChoice copyWith({
    DateTime? from,
    DateTime? to,
    bool? totals,
    ReportPeriod? period,
    bool? setlists,
  }) => CsvChoice(
    from: from ?? this.from,
    to: to ?? this.to,
    totals: totals ?? this.totals,
    period: period ?? this.period,
    setlists: setlists ?? this.setlists,
  );
}

/// The first day of [span] when today is [today] and playing was first
/// logged on [first].
DateTime csvSpanStart(CsvSpan span, DateTime today, DateTime first) =>
    switch (span) {
      CsvSpan.days30 => DateTime(today.year, today.month, today.day - 29),
      CsvSpan.days90 => DateTime(today.year, today.month, today.day - 89),
      CsvSpan.thisYear => DateTime(today.year),
      CsvSpan.all => first,
    };

/// The first day in [logs] (oldest first) with anything played, if any.
DateTime? firstPlayedDay(List<DayLog> logs) => logs
    .where((l) => l.items.isNotEmpty || l.setlists.isNotEmpty)
    .firstOrNull
    ?.date;

/// The rows of the file: text and whole numbers, under [columns].
class PracticeCsv {
  const PracticeCsv({
    required this.name,
    required this.columns,
    required this.rows,
  });

  /// The file's name, without ".csv".
  final String name;
  final List<String> columns;
  final List<List<Object>> rows;

  /// The file: UTF-8 with the mark that makes Excel read accents right.
  /// Fields are parted by [separator], by default the one spreadsheets
  /// expect where the player is ([localCsvSeparator]).
  Uint8List bytes({String? separator}) {
    final sep = separator ?? localCsvSeparator();
    String line(List<Object> cells) =>
        cells.map((c) => _field(c, sep)).join(sep);
    final text = [columns, ...rows].map(line).join('\r\n');
    return utf8.encode('﻿$text\r\n');
  }

  static String _field(Object cell, String separator) {
    if (cell is int) return '$cell';
    var s = '$cell';
    // A title such as "=1+1" is text, not a formula to run.
    if (s.startsWith(RegExp(r'[=+\-@\t\r]'))) s = "'$s";
    return s.contains(RegExp('["\r\n]')) || s.contains(separator)
        ? '"${s.replaceAll('"', '""')}"'
        : s;
  }
}

/// Countries that write numbers with a decimal comma.
const _decimalComma = {
  // Europe.
  'AD', 'AL', 'AT', 'AX', 'BA', 'BE', 'BG', 'BY', 'CY', 'CZ', 'DE', 'DK', //
  'EE', 'ES', 'FI', 'FO', 'FR', 'GL', 'GR', 'HR', 'HU', 'IS', 'IT', 'LT',
  'LU', 'LV', 'MC', 'MD', 'ME', 'MK', 'NL', 'NO', 'PL', 'PT', 'RO', 'RS',
  'RU', 'SE', 'SI', 'SJ', 'SK', 'SM', 'TR', 'UA', 'VA', 'XK',
  // The Americas.
  'AR', 'AW', 'BL', 'BO', 'BQ', 'BR', 'CL', 'CO', 'CR', 'CW', 'EC', 'GF',
  'GP', 'MF', 'MQ', 'PM', 'PY', 'SR', 'SX', 'UY', 'VE',
  // Africa.
  'AO', 'BF', 'BI', 'BJ', 'CD', 'CF', 'CG', 'CI', 'CM', 'CV', 'DJ', 'DZ',
  'GA', 'GN', 'GQ', 'GW', 'KM', 'LY', 'MA', 'MG', 'ML', 'MR', 'MZ', 'NE',
  'RE', 'RW', 'SN', 'ST', 'TD', 'TG', 'TN', 'YT', 'ZA',
  // Asia and the Pacific.
  'AM', 'AZ', 'BN', 'GE', 'ID', 'KG', 'KZ', 'NC', 'PF', 'TJ', 'TL', 'TM',
  'UZ', 'VN', 'WF',
};

/// A semicolon where numbers are written with a decimal comma (Excel
/// expects it there), otherwise a comma. Read from the device's [region],
/// as the app's language alone can't tell: English in Germany has a comma,
/// Spanish in Peru a point.
String localCsvSeparator([Locale? region]) {
  final device = region ?? PlatformDispatcher.instance.locale;
  final country = device.countryCode ?? '';
  if (country.isNotEmpty &&
      !NumberFormat.localeExists('${device.languageCode}_$country')) {
    return _decimalComma.contains(country) ? ';' : ',';
  }
  final locale = Intl.verifiedLocale(
    device.toLanguageTag(),
    NumberFormat.localeExists,
    onFailure: (_) => 'en',
  );
  return NumberFormat.decimalPattern(locale).symbols.DECIMAL_SEP == ','
      ? ';'
      : ',';
}

/// "2026-12-25": sorts right, and every spreadsheet reads it as a day.
String _isoDay(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-'
    '${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';

/// The file for [choice] over [logs] (oldest first), newest rows first. No
/// rows when nothing was played on those days.
PracticeCsv practiceCsv(
  AppLocalizations l10n,
  CsvChoice choice,
  List<DayLog> logs, {
  int? firstWeekday,
}) {
  final days = [
    for (final l in logs)
      if (!l.date.isBefore(choice.from) && !l.date.isAfter(choice.to))
        if (l.items.isNotEmpty || (choice.setlists && l.setlists.isNotEmpty)) l,
  ];
  return PracticeCsv(
    name: l10n.logbookCsvFileName(_isoDay(choice.from), _isoDay(choice.to)),
    columns: choice.totals
        ? _totalColumns(l10n, choice)
        : _entryColumns(l10n, choice),
    rows: days.isEmpty
        ? const []
        : choice.totals
        ? _totalRows(choice, days, firstWeekday)
        : [
            for (final l in days.reversed) ...[
              for (final e in l.ranked(
                LogbookSubject.items,
                LogbookMeasure.time,
              ))
                _entryRow(l10n, choice, l.date, e, setlist: false),
              if (choice.setlists)
                for (final e in l.ranked(
                  LogbookSubject.setlists,
                  LogbookMeasure.time,
                ))
                  _entryRow(l10n, choice, l.date, e, setlist: true),
            ],
          ],
  );
}

List<String> _entryColumns(AppLocalizations l10n, CsvChoice choice) =>
    choice.setlists
    ? [
        l10n.logbookCsvDate,
        l10n.logbookCsvKind,
        l10n.logbookCsvTitle,
        l10n.browseFieldComposer,
        l10n.logbookCsvScoreMinutes,
        l10n.logbookCsvSetlistMinutes,
        l10n.logbookViews,
      ]
    : [
        l10n.logbookCsvDate,
        l10n.logbookCsvScore,
        l10n.browseFieldComposer,
        l10n.logbookCsvMinutes,
        l10n.logbookViews,
      ];

List<Object> _entryRow(
  AppLocalizations l10n,
  CsvChoice choice,
  DateTime day,
  PlayEntry e, {
  required bool setlist,
}) {
  // One name for a score renamed since, so its rows group together.
  final title = targetTitleNow(e.id, e.title) ?? e.title;
  final score = setlist ? null : int.tryParse(e.id.substring(1));
  final composer = score == null
      ? ''
      : Library.shared.tryById(score)?.composer ?? '';
  return [
    _isoDay(day),
    if (choice.setlists) ...[
      setlist ? l10n.logbookCsvSetlist : l10n.logbookCsvScore,
      title,
      composer,
      // A setlist's time is its scores' too: a column each, so adding one
      // up never counts it twice.
      setlist ? '' : e.minutes,
      setlist ? e.minutes : '',
    ] else ...[
      title,
      composer,
      e.minutes,
    ],
    e.views,
  ];
}

List<String> _totalColumns(AppLocalizations l10n, CsvChoice choice) => [
  switch (choice.period) {
    ReportPeriod.day => l10n.logbookCsvDate,
    ReportPeriod.week => l10n.logbookCsvWeekStarting,
    ReportPeriod.month => l10n.logbookMonth,
  },
  if (choice.setlists) ...[
    l10n.logbookCsvScoreMinutes,
    l10n.logbookCsvScoreViews,
    l10n.logbookCsvSetlistMinutes,
    l10n.logbookCsvSetlistViews,
  ] else ...[
    l10n.logbookCsvMinutes,
    l10n.logbookViews,
  ],
];

/// A row for each period from the first day played, those without any
/// playing too, so gaps show.
List<List<Object>> _totalRows(
  CsvChoice choice,
  List<DayLog> days,
  int? firstWeekday,
) {
  final term = switch (choice.period) {
    ReportPeriod.day => GoalTerm.day,
    ReportPeriod.week => GoalTerm.week,
    ReportPeriod.month => GoalTerm.month,
  };
  final week = firstWeekday ?? localFirstWeekday();
  DateTime startOf(DateTime d) => termStart(term, d, firstWeekday: week);

  final byStart = <DateTime, List<DayLog>>{};
  for (final l in days) {
    (byStart[startOf(l.date)] ??= []).add(l);
  }
  int sum(List<DayLog> logs, LogbookSubject s, LogbookMeasure m) {
    final all = logs.fold(0, (sum, l) => sum + l.exactTotal(s, m));
    return m == LogbookMeasure.time ? toMinutes(all) : all;
  }

  final rows = <List<Object>>[];
  final last = startOf(choice.to);
  for (
    var start = startOf(days.first.date);
    !start.isAfter(last);
    start = nextTerm(term, start)
  ) {
    final logs = byStart[start] ?? const [];
    final day = _isoDay(start);
    rows.add([
      choice.period == ReportPeriod.month ? day.substring(0, 7) : day,
      for (final s in [
        LogbookSubject.items,
        if (choice.setlists) LogbookSubject.setlists,
      ])
        for (final m in LogbookMeasure.values) sum(logs, s, m),
    ]);
  }
  return rows.reversed.toList();
}
