import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import 'app_storage.dart';

/// When another library took this one's place on this device: a restore, or
/// a recovery at launch. Kept in `library-replaced.json` beside the library
/// folder, so it's known at the next launch too, however this one ends.
/// Backups keep the last copy from before each for [kept].
abstract final class LibraryReplaced {
  /// How long going back must stay possible.
  static const kept = Duration(days: 30);

  static File _file(String base) =>
      File('$base${Platform.pathSeparator}library-replaced.json');

  /// Whether [at] is still within [kept]. (One dated ahead is.)
  static bool recent(DateTime at, {DateTime? now}) =>
      (now ?? DateTime.now()).difference(at) < kept;

  /// The dates (in UTC) on this device, oldest first.
  static List<DateTime> get dates {
    final root = AppStorage.root;
    return root == null ? const [] : _read(root.parent.path);
  }

  static List<DateTime> _read(String base) {
    final f = _file(base);
    try {
      if (!f.existsSync()) return const [];
      return [
        for (final d in jsonDecode(f.readAsStringSync()) as List)
          if (DateTime.tryParse('$d')?.toUtc() case final at? when recent(at))
            at,
      ];
    } on Object catch (e) {
      debugPrint('Could not read ${f.path}: $e');
      return const [];
    }
  }

  /// Notes that the library in the folder [base] is replaced, [at]. Throws
  /// when that can't be saved: the library must stay as it is then.
  static void add(String base, DateTime at) =>
      _write(base, [..._read(base), at.toUtc()]);

  /// Takes [at] back: the library stayed.
  static void remove(String base, DateTime at) {
    try {
      _write(base, [
        for (final d in _read(base))
          if (!d.isAtSameMomentAs(at)) d,
      ]);
    } on FileSystemException catch (e) {
      // One too many only keeps a copy longer.
      debugPrint('Could not take back a date: $e');
    }
  }

  static void _write(String base, List<DateTime> dates) {
    final f = _file(base);
    if (dates.isEmpty) {
      if (f.existsSync()) f.deleteSync();
      return;
    }
    File('${f.path}.tmp')
      ..writeAsStringSync(
        jsonEncode([for (final d in dates) d.toIso8601String()]),
        flush: true,
      )
      ..renameSync(f.path);
  }
}
