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

  /// The file of score [id]'s synced track. It's what tells which audio the
  /// turns of `track` in [toJson] are of: the score may have another by the
  /// time they're put back.
  static String? trackFile(int id) =>
      (AppStorage.read('practice/$id')?['track'] as Map?)?['path'] as String?;

  /// What the audio saved as [key] is called on score [id] now: a recording
  /// or synced track is known by its library id once it's in the library.
  /// [was]: the [trackFile] then.
  static String _keyNow(int id, String key, String? was) {
    final track = trackFile(id);
    final file = key == 'track'
        ? was ?? track
        : key.startsWith('take:')
        ? key.substring(5)
        : null;
    if (file == null) return key;
    final lib = AudioLibrary.shared;
    var item = lib.byFile(file);
    if (item == null && !file.startsWith('audio/')) {
      // Older versions kept a take's whole path.
      final name = file.split(RegExp(r'[/\\]')).last;
      item = lib
          .onScore(id)
          .where((a) => a.file?.split('/').last == name)
          .firstOrNull;
    }
    if (item != null) return 'lib:${item.id}';
    if (file == track) return 'track';
    // Not the turns of the track there is now.
    if (key == 'track') return 'take:$file';
    // Still a take: the open score knows it by where it is now.
    return PracticeTools.openFor(id)?.audio.keyNow(key) ?? key;
  }

  /// Puts back the page turns [json] has, and no others: ones learnt since
  /// are for the pages of now. [trackFile] is what that was with [json]
  /// (older versions didn't keep it).
  static void restore(int id, Map<String, Object?> json, {String? trackFile}) {
    _edit(
      id,
      (_) => {
        for (final MapEntry(:key, :value) in json.entries)
          _keyNow(id, key, trackFile): PracticeStore.cuesFromJson(value),
      },
    );
  }

  /// Hands [change] every source's page turns and keeps what it returns
  /// (null: nothing changed).
  static void _edit(int id, CueMap? Function(CueMap cues) change) {
    final open = PracticeTools.openFor(id);
    if (open == null) return _editSaved(id, change);
    final cues = change({...open.audio.cueMap});
    if (cues == null) return;
    open.audio.setCues(cues);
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
