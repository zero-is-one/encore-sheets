import 'dart:convert';

import '../../../core/library/library.dart';
import '../../../core/models/score_section.dart';
import '../../../core/storage/app_storage.dart';

/// Dates the parts of scores as the app saves them: bookmarks and marks
/// (`marks/<id>`), ink (`ink/<id>`), practice settings and the linked
/// track (`practice/<id>`), MIDI (`midi`) and display options (`prefs`).
/// Sync turns it off while it writes ([quietly]), so a synced change keeps
/// the time it was made.
abstract final class SectionStamper {
  static bool _installed = false;
  static int _quiet = 0;

  /// Starts watching saves (once).
  static void install() {
    if (_installed) return;
    _installed = true;
    AppStorage.onWrite.add(_written);
  }

  /// Runs [f] without dating anything it saves.
  static Future<T> quietly<T>(Future<T> Function() f) async {
    _quiet++;
    try {
      return await f();
    } finally {
      _quiet--;
    }
  }

  /// [quietly] for synchronous work.
  static T quietlySync<T>(T Function() f) {
    _quiet++;
    try {
      return f();
    } finally {
      _quiet--;
    }
  }

  static void _written(
    String name,
    Map<String, Object?>? Function() before,
    Map<String, Object?> after,
  ) {
    if (_quiet > 0) return;
    final lib = Library.shared;
    final slash = name.indexOf('/');
    if (slash > 0) {
      final id = int.tryParse(name.substring(slash + 1));
      if (id == null) return;
      switch (name.substring(0, slash)) {
        case 'marks':
          lib.stampSections(id, [ScoreSection.details]);
        case 'ink':
          lib.stampSections(id, [ScoreSection.annotations]);
        case 'practice':
          final old = before() ?? const {};
          lib.stampSections(id, [
            if (_differs(old, after, const ['metronome', 'tuner']))
              ScoreSection.details,
            if (_differs(old, after, const ['track'])) ScoreSection.audio,
          ]);
      }
      return;
    }
    final (key, section) = switch (name) {
      'midi' => ('scores', ScoreSection.midi),
      'prefs' => ('displayByScore', ScoreSection.display),
      _ => ('', null),
    };
    if (section == null) return;
    final old = ((before() ?? const {})[key] as Map?) ?? const {};
    final now = (after[key] as Map?) ?? const {};
    for (final k in {...old.keys, ...now.keys}) {
      final id = int.tryParse('$k');
      if (id == null) continue;
      if (jsonEncode(old[k]) != jsonEncode(now[k])) {
        lib.stampSections(id, [section]);
      }
    }
  }

  static bool _differs(
    Map<String, Object?> a,
    Map<String, Object?> b,
    List<String> keys,
  ) => keys.any((k) => jsonEncode(a[k]) != jsonEncode(b[k]));
}
