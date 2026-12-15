import 'dart:io';

import 'package:drift/isolate.dart' show DriftRemoteException;
import 'package:flutter/foundation.dart';
import 'package:sqlite3/sqlite3.dart' show SqliteException;

import 'build_info.dart';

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

  /// Entries from before [openIn] named the folder.
  static final List<String> _early = [];

  /// The last error, so one thrown on every frame is logged once.
  static String? _last;

  /// Logs every uncaught error from now on, as well as printing it.
  static void install() {
    final shown = FlutterError.onError;
    FlutterError.onError = (details) {
      _log('flutter', details.exception, details.stack);
      shown?.call(details);
    };
    final handled = PlatformDispatcher.instance.onError;
    PlatformDispatcher.instance.onError = (e, stack) {
      _log('uncaught', e, stack);
      return handled?.call(e, stack) ?? false;
    };
  }

  /// Keeps the log in [base], with what was recorded before.
  static void openIn(Directory base) {
    _file = File('${base.path}${Platform.pathSeparator}$fileName');
    final early = _early.join();
    _early.clear();
    if (early.isNotEmpty) _append(early);
  }

  /// Logs [e], caught while doing [where] (a few words, in English).
  static void record(String where, Object e, [StackTrace? stack]) {
    debugPrint('$where: $e');
    _log(where, e, stack);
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
    final f = _file;
    if (f == null) {
      if (_early.length < 50) _early.add(text);
      return;
    }
    try {
      f.writeAsStringSync(text, mode: FileMode.append);
      if (f.lengthSync() > maxBytes) {
        final all = f.readAsStringSync();
        f.writeAsStringSync(all.substring(all.length ~/ 2));
      }
    } on Object catch (e) {
      // Logging must never be what fails.
      debugPrint('Could not write the error log: $e');
    }
  }

  /// [e] without anything of the user's: no paths, titles or values.
  static String describe(Object e) => switch (e) {
    DriftRemoteException(:final remoteCause) => describe(remoteCause),
    SqliteException(:final extendedResultCode, :final message) =>
      'SqliteException($extendedResultCode): $message',
    FileSystemException(:final message, :final osError) =>
      '${e.runtimeType}: $message (os error ${osError?.errorCode})',
    TypeError() || StateError() || RangeError() => '${e.runtimeType}: $e',
    _ => '${e.runtimeType}',
  };

  /// The log as shared: which build and system, then [entries].
  static String report() =>
      'Encore Sheets ${BuildInfo.full}\n'
      'System: ${Platform.operatingSystem} '
      '${Platform.operatingSystemVersion}\n\n'
      '${entries()}';

  /// The newest entries, up to [limit] characters: share sheets refuse
  /// very long text.
  static String entries({int limit = 20000}) {
    var all = _early.join();
    final f = _file;
    try {
      if (f != null && f.existsSync()) all = f.readAsStringSync();
    } on Object catch (e) {
      debugPrint('Could not read the error log: $e');
    }
    if (all.isEmpty) return 'No errors recorded.';
    return all.length <= limit ? all : all.substring(all.length - limit);
  }

  /// Forgets everything (tests).
  @visibleForTesting
  static void reset() {
    _file = null;
    _early.clear();
    _last = null;
  }
}
