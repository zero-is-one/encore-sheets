import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import 'problem_report.dart';

/// An error nothing in the app caught, so the user saw no message: kept in
/// `problem.json` beside the error log, and offered as a report the next
/// time the app starts. Each problem is offered once on a device.
abstract final class UnseenProblem {
  static const fileName = 'problem.json';
  static const _maxOffered = 100;

  static File? _file;

  /// This session's first one; the rest usually follow from it.
  static ProblemReport? _found;

  /// Keeps an uncaught [error], to offer next time.
  static void found(Object error, StackTrace? stack) {
    if (_found != null) return;
    _found = ProblemReport.of('uncaught', error, stack);
    _save();
  }

  /// Keeps it in [base], with what was found before.
  static void openIn(Directory base) {
    _file = File('${base.path}${Platform.pathSeparator}$fileName');
    // What's in the file is from the last session: take it first.
    _last ??= _read();
    _save();
  }

  static ({ProblemReport? report, List<String> offered})? _last;

  /// The problem from last time, or null. Only says so once.
  static ProblemReport? take() {
    final last = _last;
    final report = last?.report;
    if (last == null || report == null) return null;
    final known = last.offered.contains(report.code);
    _last = (
      report: null,
      offered: [
        if (!known) report.code,
        ...last.offered,
      ].take(_maxOffered).toList(),
    );
    _save();
    return known ? null : report;
  }

  static ({ProblemReport? report, List<String> offered}) _read() {
    try {
      final f = _file!;
      if (f.existsSync()) {
        final json = jsonDecode(f.readAsStringSync()) as Map<String, Object?>;
        final report = json['report'] as Map<String, Object?>?;
        return (
          report: report == null ? null : ProblemReport.fromJson(report),
          offered: (json['offered']! as List).cast<String>(),
        );
      }
    } on Object catch (e) {
      debugPrint('Could not read the last problem: $e');
    }
    return (report: null, offered: const []);
  }

  static void _save() {
    final f = _file;
    final last = _last;
    if (f == null || last == null) return;
    final report = _found ?? last.report;
    if (report == null && last.offered.isEmpty) return;
    try {
      f.writeAsStringSync(
        jsonEncode({'report': report?.toJson(), 'offered': last.offered}),
      );
    } on Object catch (e) {
      // Reporting must never be what fails.
      debugPrint('Could not keep the problem: $e');
    }
  }

  /// Forgets everything (tests), as a new launch does.
  @visibleForTesting
  static void reset() {
    _file = null;
    _found = null;
    _last = null;
  }
}
