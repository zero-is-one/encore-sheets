import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' show Locale, PlatformDispatcher;

import 'package:intl/intl.dart';

/// A spreadsheet to write as CSV: rows of text and whole numbers, under
/// [columns].
class CsvFile {
  const CsvFile({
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

/// A semicolon where numbers are written with a decimal comma (Excel
/// expects it there), otherwise a comma. Read from the device's [region],
/// as the app's language alone can't tell.
String localCsvSeparator([Locale? region]) {
  final locale = Intl.verifiedLocale(
    (region ?? PlatformDispatcher.instance.locale).toLanguageTag(),
    NumberFormat.localeExists,
    onFailure: (_) => 'en',
  );
  return NumberFormat.decimalPattern(locale).symbols.DECIMAL_SEP == ','
      ? ';'
      : ',';
}

/// "2026-12-25": sorts right, and every spreadsheet reads it as a day.
String isoDay(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-'
    '${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';
