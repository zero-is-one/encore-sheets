import 'dart:async';
import 'dart:convert';

import '../../../core/library/library.dart';
import '../../../core/models/score_section.dart';
import '../../../core/storage/app_storage.dart';
import '../../../core/storage/db/docs_db.dart' show DocChange;
import '../model/canonical.dart';
import '../model/details_view.dart';
import 'score_sections.dart' show layersForSync;

/// Dates the parts of scores as the app saves them: bookmarks and marks
/// (`marks/<id>`), ink (`ink/<id>`), practice settings and the linked
/// track (`practice/<id>`) and MIDI (`midi`).
/// What sync writes ([writeSynced]) isn't dated: a synced change keeps the
/// time it was made.
///
/// Dates are gathered for a moment and given in one go, so a run of saves
/// (a stroke at a time) changes the library, and saves it, once.
abstract final class SectionStamper {
  static bool _installed = false;
  static int _quiet = 0;

  /// How long dates wait to be given together.
  static const _gather = Duration(seconds: 1);

  /// Starts watching saves (once).
  static void install() {
    // Ahead of the library's own flush, so the dates are saved with it.
    if (!AppStorage.flushers.contains(_flush)) {
      AppStorage.flushers.insert(0, _flush);
    }
    if (_installed) return;
    _installed = true;
    AppStorage.onWrite.add(_written);
    AppStorage.onSaved.add(_saved);
  }

  /// Saves [json] as document [name] for sync. What the user edits in it
  /// before it lands is told apart from it, and dated.
  static void writeSynced(String name, Map<String, Object?> json) {
    quietlySync(() => AppStorage.write(name, json));
    _loud.remove(name);
    _synced[name] = json;
  }

  /// What sync wrote ([writeSynced]) that hasn't landed yet.
  static final _synced = <String, Map<String, Object?>>{};

  /// Whether document [name] has edits that weren't saved yet, so not dated.
  static bool waiting(String name) => _loud.contains(name);

  /// Gives the dates of what was saved so far now, not in a moment.
  static void dateNow() => _apply();

  /// Runs [f] without dating anything it saves.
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
  static void _written(String name) {
    if (_quiet == 0) _loud.add(name);
  }

  /// Documents written outside [quietlySync] and not saved yet.
  static final _loud = <String>{};

  /// Dates waiting to be given: score id → its parts, and when they
  /// changed.
  static final _due = <int, ({Set<ScoreSection> sections, DateTime at})>{};
  static Timer? _timer;

  static void _stamp(int id, Iterable<ScoreSection> sections) {
    if (sections.isEmpty) return;
    final now = DateTime.now();
    _due[id] = (sections: {...?_due[id]?.sections, ...sections}, at: now);
    _timer ??= Timer(_gather, _apply);
  }

  /// Gives the waiting dates now.
  static void _apply() {
    _timer?.cancel();
    _timer = null;
    if (_due.isEmpty) return;
    final due = {..._due};
    _due.clear();
    // One at a time, not in a batch: a batch would notify, and these
    // dates show nowhere. Saves collapse into one anyway.
    final lib = Library.shared;
    for (final MapEntry(key: id, value: d) in due.entries) {
      lib.stampSections(id, d.sections, d.at);
    }
  }

  static Future<void> _flush() async => _apply();

  /// Document [name] landed: dates the parts of the scores whose rows
  /// changed ([changes]: by score id, or by entry for MIDI).
  static void _saved(String name, List<DocChange> changes) {
    final synced = _synced.remove(name);
    if (!_loud.remove(name)) return;
    // Changed again as this was being saved: that's dated when it lands.
    if (AppStorage.hasNewer(name)) _loud.add(name);
    if (changes.isEmpty) return;
    final slash = name.indexOf('/');
    if (slash > 0) {
      final id = int.tryParse(name.substring(slash + 1));
      if (id == null) return;
      switch (name.substring(0, slash)) {
        case 'marks':
          if (!_onlyZooms(changes)) _stamp(id, [ScoreSection.details]);
        case 'ink':
          if (!_onlyHides(changes)) _stamp(id, [ScoreSection.annotations]);
        case 'practice':
          final c = changes.single;
          final old = synced ?? _decode(c.before);
          final now = _decode(c.after);
          final key = Library.shared.tryById(id)?.keySignature;
          // Only sync's landed: the edit made since is still to come.
          if (synced != null &&
              !_differs(old, now, {...old.keys, ...now.keys})) {
            _loud.add(name);
          }
          _stamp(id, [
            if (_differs(practiceView(old, key), practiceView(now, key), const [
              'metronome',
              'tuner',
            ]))
              ScoreSection.details,
            if (_differs(old, now, const ['track'])) ScoreSection.audio,
          ]);
      }
      return;
    }
    final section = switch (name) {
      'midi' => ScoreSection.midi,
      _ => null,
    };
    if (section == null) return;
    final others = (synced?['scores'] as Map?) ?? const {};
    for (final c in changes) {
      final id = int.tryParse(c.key);
      if (id == null) continue;
      // As sync wrote it.
      if (synced != null &&
          c.after ==
              (others[c.key] == null ? null : jsonEncode(others[c.key]))) {
        continue;
      }
      _stamp(id, [section]);
    }
  }

  /// Whether [changes] to a score's ink only hide or show layers of its
  /// own. That's up to each device: dating it could put this device's ink
  /// over newer ink from another.
  static bool _onlyHides(List<DocChange> changes) {
    final before = changes.single.before;
    final after = changes.single.after;
    // A page's row is a list; the layers' is a map.
    if (before == null || after == null) return false;
    if (!before.startsWith('{') || !after.startsWith('{')) return false;
    String kept(String json) {
      final m = _decode(json);
      final layers = m['layers'];
      return jsonEncode({
        ...m,
        if (layers is List) 'layers': layersForSync(layers),
      });
    }

    return kept(before) == kept(after);
  }

  /// Whether [changes] to a score's marks only zoom pages: sync doesn't
  /// compare zooms, so they're no edit.
  static bool _onlyZooms(List<DocChange> changes) {
    String kept(String? json) => contentKey(marksView(_decode(json)));
    final c = changes.single;
    return kept(c.before) == kept(c.after);
  }

  static Map<String, Object?> _decode(String? json) => json == null
      ? const {}
      : ((jsonDecode(json) as Map?) ?? const {}).cast<String, Object?>();

  static bool _differs(
    Map<String, Object?> a,
    Map<String, Object?> b,
    Iterable<String> keys,
  ) => keys.any((k) => jsonEncode(a[k]) != jsonEncode(b[k]));
}
