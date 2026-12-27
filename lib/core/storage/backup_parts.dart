import 'dart:convert';

import 'library_arrival.dart';

/// The parts of a backup the user can leave out (when making it) or leave
/// alone (when restoring it). Everything else is the library, which always
/// goes in and always comes back.
enum BackupPart {
  /// App settings: preferences, cloud accounts, search history, import
  /// options, the piano and tuning, how scores and setlists are browsed,
  /// Ensemble and sync options.
  settings,

  /// Pedal and MIDI bindings: the MIDI messages and the keyboard keys
  /// (pedals send keys) bound to each action, and the MIDI devices seen.
  bindings,
}

/// What a backup holds, and which of the library folder's files belong to
/// which [BackupPart].
abstract final class BackupContents {
  /// Documents that are app settings (their file at the library folder's
  /// top, `<name>.json`). Per-score display settings in `prefs` are kept
  /// in the library's database, so they stay with the library.
  static const settingsDocs = {
    'prefs',
    'cloud-accounts',
    'searches',
    'import-options',
    'piano',
    'sync_options',
    'tuning',
    // From older versions, which remembered how you last printed.
    'print_options',
    'ensemble',
    'setlist-browse',
    'score-browse',
  };

  /// The bindings' document. Its per-score MIDI (`scores`) is kept in the
  /// library's database, so it stays with the library.
  static const bindingsDoc = 'midi';

  /// The key of `prefs` that holds the keyboard bindings, which go with
  /// [BackupPart.bindings], not the rest of the preferences.
  static const keysPref = 'keys';

  /// Files of this device alone, never backed up or restored: its identity,
  /// the AI assistants paired with it (older backups hold them: one revoked
  /// since mustn't come back), what it remembers of the peers it synced with
  /// (`PeerRecords`; `sync_memory` is from older versions), and a mark only of
  /// use here ([LibraryArrival]).
  static const deviceOnly = {
    'device.json',
    'ai.json',
    'backup.json',
    'sync_peers.json',
    'sync_memory.json',
    'cloud_imports.json',
    LibraryArrival.fileName,
  };

  /// The keys of `prefs` that go with the library whatever the parts: the
  /// layers all scores share, which its ink is on.
  static const layerPrefs = {'layers', 'layersOrdered', 'deletedLayers'};

  /// The key of `prefs` with the page each score was left on, by its id:
  /// only of use with the library it came with.
  static const pagesPref = 'lastPage';

  static const prefsFile = 'prefs.json';

  /// Whether [name], a file in a backup, stays inside the library folder:
  /// no drive or root, and no way up. (Windows drops spaces and dots at the
  /// end of a name, so ".. " leads up too.)
  static bool isInside(String name) {
    final path = name.replaceAll(r'\', '/');
    return !path.startsWith('/') &&
        !path.startsWith(RegExp('[A-Za-z]:')) &&
        !path.split('/').any(RegExp(r'^[. ]+$').hasMatch);
  }

  /// Whether [relative] is a recording or practice track.
  static bool isAudio(String relative) =>
      relative.startsWith('audio/') && !relative.endsWith('.json');

  /// Which files go in a small copy of the library: no thumbnails, and no
  /// recordings but the ones [going], about to be deleted or replaced. The
  /// others stay on this device anyway.
  static bool Function(String relative) light([Set<String> going = const {}]) =>
      (p) => !p.startsWith('thumbs/') && (!isAudio(p) || going.contains(p));

  /// Whether a backup with [info] and the files [names] holds the library's
  /// recordings and tracks as they were (which may be none). Older backups
  /// don't say: one without any is taken for one that left them out.
  static bool holdsAudio(Map<Object?, Object?> info, Iterable<String> names) =>
      info['audio'] as bool? ?? names.any(isAudio);

  /// The part file [relative] (a path inside the library folder) belongs
  /// to; null for the library. `prefs.json` is both: see [prefsFile].
  static BackupPart? partOf(String relative) {
    if (!relative.endsWith('.json') || relative.contains('/')) return null;
    final name = relative.substring(0, relative.length - 5);
    if (settingsDocs.contains(name)) return BackupPart.settings;
    if (name == bindingsDoc) return BackupPart.bindings;
    return null;
  }

  /// The parts a backup's info (`backup.json`) says it holds. Older
  /// backups say only `settings`: they always held the MIDI bindings,
  /// and their keyboard keys came with the settings.
  static Set<BackupPart> fromInfo(Map<Object?, Object?> info) => {
    if (info['settings'] != false) BackupPart.settings,
    if (info['bindings'] != false) BackupPart.bindings,
  };

  /// [info]'s fields for [parts].
  static Map<String, Object?> toInfo(Set<BackupPart> parts) => {
    'settings': parts.contains(BackupPart.settings),
    'bindings': parts.contains(BackupPart.bindings),
  };

  /// `prefs.json` ([bytes]) with only what [parts] cover: the keys with
  /// [BackupPart.bindings], what's the library's always, the rest with
  /// [BackupPart.settings]. Null when nothing is left.
  static List<int>? prefsFor(List<int> bytes, Set<BackupPart> parts) {
    final all = _decode(bytes);
    if (all == null) return null;
    final keys = parts.contains(BackupPart.bindings);
    final rest = parts.contains(BackupPart.settings);
    final out = {
      for (final e in all.entries)
        if (e.key == keysPref ? keys : rest || _isLibrarys(e.key))
          e.key: e.value,
    };
    return out.isEmpty ? null : utf8.encode(jsonEncode(out));
  }

  static bool _isLibrarys(String key) =>
      key == pagesPref || layerPrefs.contains(key);

  /// The `prefs.json` to write when restoring [parts] of [backup] over
  /// this device's [here]: what [parts] cover from the backup (when it
  /// has it), the shared layers and the pages scores were left on, the rest
  /// from here. Null to leave this device's file alone.
  static List<int>? mergePrefs(
    List<int>? here,
    List<int> backup,
    Set<BackupPart> parts,
  ) {
    final from = _decode(backup);
    if (from == null) return null;
    final keys =
        parts.contains(BackupPart.bindings) && from.containsKey(keysPref);
    final rest =
        parts.contains(BackupPart.settings) &&
        from.keys.any((k) => k != keysPref && !_isLibrarys(k));
    final layers = from.containsKey('layers');
    final mine = here == null ? null : _decode(here);
    final pages =
        from.containsKey(pagesPref) || (mine?.containsKey(pagesPref) ?? false);
    if (!keys && !rest && !layers && !pages) return null;
    final restFrom = rest ? from : mine;
    final keysFrom = keys ? from : mine;
    final layersFrom = layers ? from : mine;
    final out = <String, Object?>{
      for (final e in (restFrom ?? const {}).entries)
        if (e.key != keysPref && !_isLibrarys(e.key)) e.key: e.value,
      for (final k in layerPrefs) k: ?layersFrom?[k],
      // Never this device's: they're of the library being replaced.
      pagesPref: ?from[pagesPref],
      keysPref: ?keysFrom?[keysPref],
    };
    return utf8.encode(jsonEncode(out));
  }

  static Map<String, Object?>? _decode(List<int> bytes) {
    try {
      return (jsonDecode(utf8.decode(bytes)) as Map).cast<String, Object?>();
    } on Object {
      return null;
    }
  }
}
