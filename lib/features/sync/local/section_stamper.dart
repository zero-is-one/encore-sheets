import 'dart:convert';

import '../../../core/library/library.dart';
import '../../../core/models/score_section.dart';
import '../../../core/storage/app_storage.dart';
import '../../../core/storage/db/docs_db.dart' show DocChange;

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
    AppStorage.onSaved.add(_saved);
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

  /// A document is about to be saved: dated when it lands, unless sync
  /// is writing it.
  static void _written(
    String name,
    Map<String, Object?>? Function() before,
    Map<String, Object?> after,
  ) {
    if (_quiet == 0) _loud.add(name);
  }

  /// Documents written outside [quietly] and not saved yet.
  static final _loud = <String>{};

  /// Document [name] landed: dates the parts of the scores whose rows
  /// changed ([changes]: by score id, or by entry for MIDI and display).
  static void _saved(String name, List<DocChange> changes) {
    if (!_loud.remove(name) || changes.isEmpty) return;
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
          final c = changes.single;
          final old = _decode(c.before);
          final now = _decode(c.after);
          lib.stampSections(id, [
            if (_differs(old, now, const ['metronome', 'tuner']))
              ScoreSection.details,
            if (_differs(old, now, const ['track'])) ScoreSection.audio,
          ]);
      }
      return;
    }
    final section = switch (name) {
      'midi' => ScoreSection.midi,
      'prefs' => ScoreSection.display,
      _ => null,
    };
    if (section == null) return;
    for (final c in changes) {
      final id = int.tryParse(c.key);
      if (id != null) lib.stampSections(id, [section]);
    }
  }

  static Map<String, Object?> _decode(String? json) => json == null
      ? const {}
      : ((jsonDecode(json) as Map?) ?? const {}).cast<String, Object?>();

  static bool _differs(
    Map<String, Object?> a,
    Map<String, Object?> b,
    List<String> keys,
  ) => keys.any((k) => jsonEncode(a[k]) != jsonEncode(b[k]));
}
