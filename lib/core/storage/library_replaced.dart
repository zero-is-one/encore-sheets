import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import 'app_storage.dart';

typedef _Replaced = ({DateTime at, DateTime? copy});

/// When another library took this one's place on this device: a restore, or
/// a recovery at launch. Kept in `library-replaced.json` beside the library
/// folder, so it's known at the next launch too, however this one ends.
/// Backups keep the last copy from before each for [kept]. For a recovery,
/// also when the copy it went back to was made.
abstract final class LibraryReplaced {
  /// How long going back must stay possible.
  static const kept = Duration(days: 30);

  static File _file(String base) =>
      File('$base${Platform.pathSeparator}library-replaced.json');

  /// Whether [at] is still within [kept]. (One dated ahead is.)
  static bool recent(DateTime at, {DateTime? now}) =>
      (now ?? DateTime.now()).difference(at) < kept;

  /// The dates (in UTC) on this device, oldest first.
  static List<DateTime> get dates => [for (final r in _here) r.at];

  static List<_Replaced> get _here {
    final root = AppStorage.root;
    return root == null ? const [] : _read(root.parent.path);
  }

  /// Whether a copy made at [made] is of another library than the one that
  /// is here since [since], one of [dates] (null: it was always here).
  /// [before]: it was made because another one was to come.
  static bool isOther(DateTime? made, DateTime? since, {bool before = false}) {
    if (made == null || since == null) return before;
    for (final r in _here.reversed) {
      if (r.at.isAfter(since)) continue;
      final copy = r.copy;
      if (copy != null && made.isAtSameMomentAs(copy)) return false;
      if (!made.isBefore(r.at)) break;
      // Of a library that ended there. One from before the copy a recovery
      // went back to is as old as that one's own.
      if (copy == null || made.isAfter(copy)) return true;
    }
    return before;
  }

  static List<_Replaced> _read(String base) {
    final f = _file(base);
    try {
      if (!f.existsSync()) return const [];
      return [
        for (final d in jsonDecode(f.readAsStringSync()) as List)
          if (_date(d is Map ? d['at'] : d) case final at? when recent(at))
            (at: at, copy: d is Map ? _date(d['copy']) : null),
      ];
    } on Object catch (e) {
      debugPrint('Could not read ${f.path}: $e');
      return const [];
    }
  }

  static DateTime? _date(Object? json) => DateTime.tryParse('$json')?.toUtc();

  /// Notes that the library in the folder [base] is replaced, [at], in a
  /// recovery by the [copy] made then. Throws when that can't be saved: the
  /// library must stay as it is then.
  static void add(String base, DateTime at, {DateTime? copy}) =>
      _write(base, [..._read(base), (at: at.toUtc(), copy: copy?.toUtc())]);

  /// The recoveries after [since] never finished, and another one did: no
  /// copy is of another library for them.
  static void skipSince(String base, DateTime? since) {
    try {
      final all = _read(base);
      _write(base, [
        for (final (i, r) in all.indexed)
          i < all.length - 1 && (since == null || r.at.isAfter(since))
              ? (at: r.at, copy: r.at)
              : r,
      ]);
    } on FileSystemException catch (e) {
      debugPrint('Could not note recoveries: $e');
    }
  }

  /// Takes [at] back: the library stayed.
  static void remove(String base, DateTime at) {
    try {
      _write(base, [
        for (final d in _read(base))
          if (!d.at.isAtSameMomentAs(at)) d,
      ]);
    } on FileSystemException catch (e) {
      // One too many only keeps a copy longer.
      debugPrint('Could not take back a date: $e');
    }
  }

  static void _write(String base, List<_Replaced> dates) {
    final f = _file(base);
    if (dates.isEmpty) {
      if (f.existsSync()) f.deleteSync();
      return;
    }
    File('${f.path}.tmp')
      ..writeAsStringSync(
        jsonEncode([
          for (final (:at, :copy) in dates)
            copy == null
                ? at.toIso8601String()
                : {'at': at.toIso8601String(), 'copy': copy.toIso8601String()},
        ]),
        flush: true,
      )
      ..renameSync(f.path);
  }
}
