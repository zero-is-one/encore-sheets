import 'dart:io';

import 'package:drift/drift.dart' show CouldNotRollBackException;
import 'package:drift/isolate.dart' show DriftRemoteException;
import 'package:flutter/foundation.dart';
import 'package:sqlite3/sqlite3.dart' show SqliteException;

import 'build_info.dart';
import 'unseen_problem.dart';

/// A small log of errors kept on this device (`errors.log`, beside the
/// library folder, so never in a backup or a sync). It leaves the device
/// only when the user shares it. File names, score titles and what the
/// user typed stay out: an error is described by its type, and its
/// message only when that's known to be safe ([describe]).
abstract final class ErrorLog {
  static const fileName = 'errors.log';

  /// Past this size the older half is dropped.
  static const maxBytes = 200 * 1024;

  static File? _file;

  /// Entries not in the file yet: from before [openIn] named the folder,
  /// or while it couldn't be written (a full disk).
  static final List<String> _held = [];
  static const _maxHeld = 50;

  /// The last error, so one thrown on every frame is logged once.
  static String? _last;

  /// Logs every uncaught error from now on, as well as printing it.
  static void install() {
    final shown = FlutterError.onError;
    FlutterError.onError = (details) {
      _log('flutter', details.exception, details.stack);
      if (!details.silent) {
        UnseenProblem.found(details.exception, details.stack);
      }
      shown?.call(details);
    };
    final handled = PlatformDispatcher.instance.onError;
    PlatformDispatcher.instance.onError = (e, stack) {
      _log('uncaught', e, stack);
      UnseenProblem.found(e, stack);
      return handled?.call(e, stack) ?? false;
    };
  }

  /// Keeps the log in [base], with what was recorded before.
  static void openIn(Directory base) {
    _file = File('${base.path}${Platform.pathSeparator}$fileName');
    writeHeld();
  }

  /// Logs [e], caught while doing [where] (a few words, in English).
  static void record(String where, Object e, [StackTrace? stack]) {
    debugPrint('$where: $e');
    _log(where, e, stack);
  }

  /// [record], even when it's the same error as the last one logged.
  static void recordAgain(String where, Object e, [StackTrace? stack]) {
    _last = null;
    record(where, e, stack);
  }

  static void _log(String where, Object e, StackTrace? stack) {
    final what = '$where: ${describe(e)}';
    final lines = '$stack'.trim().split('\n').take(20).join('\n');
    final key = '$what\n$lines';
    if (key == _last) return;
    _last = key;
    final at = DateTime.now().toIso8601String();
    _append('$at $what\n${stack == null ? '' : '$lines\n'}\n');
  }

  static void _append(String text) {
    if (_held.length < _maxHeld) _held.add(text);
    writeHeld();
  }

  /// Writes what couldn't be written before, if it can be now.
  static void writeHeld() {
    final f = _file;
    if (f == null || _held.isEmpty) return;
    int? before;
    try {
      before = f.existsSync() ? f.lengthSync() : 0;
      f.writeAsStringSync(_held.join(), mode: FileMode.append);
      _held.clear();
    } on Object catch (e) {
      // Logging must never be what fails.
      debugPrint('Could not write the error log: $e');
      if (before != null) _cut(f, before);
      return;
    }
    try {
      if (f.lengthSync() > maxBytes) {
        final all = f.readAsStringSync();
        f.writeAsStringSync(all.substring(all.length ~/ 2));
      }
    } on Object catch (e) {
      debugPrint('Could not shorten the error log: $e');
    }
  }

  /// Drops what a failed write left after [length]: those entries are
  /// still held, and will be written whole.
  static void _cut(File f, int length) {
    try {
      if (!f.existsSync() || f.lengthSync() <= length) return;
      final open = f.openSync(mode: FileMode.append);
      try {
        open.truncateSync(length);
      } finally {
        open.closeSync();
      }
    } on Object catch (e) {
      debugPrint('Could not repair the error log: $e');
    }
  }

  /// [e] without anything of the user's: no paths, titles or values.
  static String describe(Object e) => switch (e) {
    DriftRemoteException(:final remoteCause) => describe(remoteCause),
    CouldNotRollBackException(:final cause) => describe(cause),
    SqliteException(:final extendedResultCode, :final message) =>
      'SqliteException($extendedResultCode): $message',
    // Its message may name a file too ("Cannot rename file to '…'").
    FileSystemException(:final osError) =>
      '${e.runtimeType}: os error ${osError?.errorCode}',
    // Some pass on another error's text, which may name a file.
    StateError(:final message) when _mayNameFile.hasMatch(message) =>
      '${e.runtimeType}',
    TypeError() || StateError() || RangeError() => '${e.runtimeType}: $e',
    _ => '${e.runtimeType}',
  };

  static final _mayNameFile = RegExp(r'[/\\\n]|(?<!Sqlite)Exception');

  /// The log as shared: which build and system, then [entries].
  static String report() =>
      'Encore Sheets ${BuildInfo.full}\n'
      'System: ${Platform.operatingSystem} '
      '${Platform.operatingSystemVersion}\n\n'
      '${entries()}';

  /// The newest entries, up to [limit] characters: share sheets refuse
  /// very long text.
  static String entries({int limit = 20000}) {
    var all = '';
    final f = _file;
    try {
      if (f != null && f.existsSync()) all = f.readAsStringSync();
    } on Object catch (e) {
      debugPrint('Could not read the error log: $e');
    }
    all += _held.join();
    if (all.isEmpty) return 'No errors recorded.';
    return all.length <= limit ? all : all.substring(all.length - limit);
  }

  /// Forgets everything (tests).
  @visibleForTesting
  static void reset() {
    _file = null;
    _held.clear();
    _last = null;
  }
}
