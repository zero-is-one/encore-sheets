import '../../../core/storage/app_storage.dart';
import 'practice_store.dart';
import 'practice_tools.dart';

/// The page turns learnt by a score's audio, by source key.
typedef CueMap = Map<String, List<PageCue>>;

/// Changing the page turns a score's audio has learnt when its pages
/// change, whether or not it's open.
abstract final class PracticeCues {
  /// Follows a page edit: [order] has, for each new page, the old one it
  /// was (0-based; null for an inserted one). Turns to deleted pages go.
  static void remapPages(int id, List<int?> order) {
    final to = <int, int>{};
    for (final (i, from) in order.indexed) {
      if (from != null) to.putIfAbsent(from + 1, () => i + 1);
    }
    _edit(
      id,
      (cues) => {
        for (final MapEntry(:key, :value) in cues.entries)
          key: [
            for (final c in value)
              if (to[c.page] case final page?) (page: page, at: c.at),
          ],
      },
    );
  }

  /// Another device's pages replaced the score's: only the page turns of
  /// the track sync carries came with them, unless tracks are left out of
  /// it ([track]). The rest go, also where the score is open.
  static void keepSynced(int id, {bool track = true}) {
    if (!track) return _edit(id, (_) => {});
    final doc = 'practice/$id';
    final j = AppStorage.read(doc);
    final file = (j?['track'] as Map?)?['path'] as String?;
    final item = file == null ? null : AudioLibrary.shared.byFile(file);
    final key = item == null ? null : 'lib:${item.id}';
    if (PracticeTools.openFor(id)?.audio case final open?) {
      open.setCues({?key: open.cuesFor(key)});
    }
    final cues = (j?['cues'] as Map?)?.cast<String, Object?>();
    if (cues == null || cues.keys.every((k) => k == key)) return;
    AppStorage.write(doc, {
      ...j!,
      'cues': {?key: ?cues[key]},
    });
  }

  /// The 0-based pages turned to.
  static Set<int> pagesOf(int id) {
    final pages = <int>{};
    _edit(id, (cues) {
      pages.addAll([
        for (final list in cues.values)
          for (final c in list) c.page - 1,
      ]);
      return null;
    });
    return pages;
  }

  /// Every source's page turns, as [restore] takes them.
  static Map<String, Object?> toJson(int id) {
    final json = <String, Object?>{};
    _edit(id, (cues) {
      for (final MapEntry(:key, :value) in cues.entries) {
        if (value.isNotEmpty) json[key] = PracticeStore.cuesToJson(value);
      }
      return null;
    });
    return json;
  }

  /// Puts back the page turns [json] has, and no others: ones learnt since
  /// are for the pages of now.
  static void restore(int id, Map<String, Object?> json) {
    _edit(
      id,
      (_) => {
        for (final MapEntry(:key, :value) in json.entries)
          key: PracticeStore.cuesFromJson(value),
      },
    );
  }

  /// Hands [change] every source's page turns and keeps what it returns
  /// (null: nothing changed).
  static void _edit(int id, CueMap? Function(CueMap cues) change) {
    final open = PracticeTools.openFor(id);
    if (open == null) return _editSaved(id, change);
    final audio = open.audio;
    final key = audio.currentKey;
    final cues = change({
      ...audio.cueMap,
      ?key: [...audio.player.cues],
    });
    if (cues == null) return;
    audio.setCues(cues);
    PracticeStore.save(id, open);
  }

  static void _editSaved(int id, CueMap? Function(CueMap cues) change) {
    final doc = 'practice/$id';
    final j = AppStorage.read(doc);
    if (j == null) return;
    // The first track's are also written with it, for sync.
    final track = (j['track'] as Map?)?.cast<String, Object?>();
    final file = track?['path'] as String?;
    final item = file == null ? null : AudioLibrary.shared.byFile(file);
    final trackKey = item == null ? 'track' : 'lib:${item.id}';
    final cues = change({
      for (final e in ((j['cues'] as Map?) ?? const {}).entries)
        '${e.key}': PracticeStore.cuesFromJson(e.value),
      if (track?['cues'] case final own?)
        trackKey: PracticeStore.cuesFromJson(own),
    });
    if (cues == null) return;
    AppStorage.write(doc, {
      ...j,
      'cues': {
        for (final MapEntry(:key, :value) in cues.entries)
          if (value.isNotEmpty && key != 'track')
            key: PracticeStore.cuesToJson(value),
      },
      if (track != null)
        'track': {
          ...track,
          'cues': PracticeStore.cuesToJson(cues[trackKey] ?? const []),
        },
    });
  }
}
