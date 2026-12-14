import '../../core/library/library.dart';
import '../reader/marks/bookmark_import.dart';
import '../reader/marks/score_marks.dart';
import '../reader/marks/score_marks_json.dart';
import '../reader/reader_models.dart';
import '../reader/score_display.dart';
import '../reader/settings/prefs_store.dart';

/// The edits a score window hands the main app to save (see
/// `ScoreWindowLink`), as messages that can cross between engines: maps of
/// plain values only. A score goes by its uid, which every engine shares.
///
/// - `bookmarks`: a score's whole bookmark list (`uid`, `bookmarks` as
///   saved), and for a songbook index the details of the items it adds
///   (`songbook`: rows, each with its bookmark's `index`).
/// - `display`: the Display card's options, for one library (`library`'s
///   uid, `defaults`) and one score (`own`, its own options; null: none).
///
/// The main app answers each with the same message holding what it saved
/// ([applyWindowEdit]), which the window takes as its own copy
/// ([adoptWindowEdit]), as do the other score windows open.
abstract final class WindowEdit {
  static const bookmarks = 'bookmarks';
  static const display = 'display';
}

/// A message holding score [uid]'s bookmarks ([marks]), with the details
/// for the items a songbook index adds ([songbook], by bookmark index).
Map<String, Object?> bookmarksEdit(
  ScoreMarks marks,
  String uid, {
  Map<int, IndexRow>? songbook,
}) => {
  'type': WindowEdit.bookmarks,
  'uid': uid,
  'bookmarks': marksToJson(marks)['bookmarks'],
  if (songbook != null && songbook.isNotEmpty)
    'songbook': [
      for (final MapEntry(key: i, value: r) in songbook.entries)
        {
          'index': i,
          'title': r.title,
          'start': r.start,
          'end': r.end,
          'composer': r.composer,
          'genre': r.genre,
          'key': r.key,
          'tags': [...r.tags],
        },
    ],
};

/// A message holding the display options score [uid] (id [id]) is read
/// with: the defaults of [library] (the current one if null), and its own.
Map<String, Object?> displayEdit(int id, String uid, {String? library}) {
  library ??= Library.shared.current;
  return {
    'type': WindowEdit.display,
    'uid': uid,
    'library': library,
    'defaults': displayToJson(_defaultsOf(library)),
    'own': ScoreDisplays.byScore[id]?.toJson(),
  };
}

/// Library [uid]'s display defaults ('' for All Libraries).
DisplayOptions _defaultsOf(String uid) => uid.isEmpty
    ? DisplayOptions.everywhere
    : DisplayOptions.byLibrary.putIfAbsent(uid, DisplayOptions.everywhere.copy);

Map<String, Object?> _map(Object? o) => ((o as Map?) ?? const {}).cast();

/// The main app's side: applies and saves [message] from a score window,
/// as if made here (the open reader shows it). Returns what was saved, as
/// a message of the same kind; null if the score isn't in the library or
/// the message isn't an edit.
Map<String, Object?>? applyWindowEdit(Map<Object?, Object?> message) {
  final m = message.cast<String, Object?>();
  final score = Library.shared.scoreByUid(m['uid'] as String? ?? '');
  if (score == null) return null;
  switch (m['type']) {
    case WindowEdit.bookmarks:
      final marks = ScoreMarks.of(score.id);
      final list = marksFromJson(score.id, {'bookmarks': m['bookmarks']});
      mergeBookmarks(marks.bookmarks, list.bookmarks);
      // Saves, and makes, renames or trashes their items.
      marks.changed();
      giveSongbookDetails(marks, {
        for (final r in ((m['songbook'] as List?) ?? const []).map(_map))
          r['index']! as int: _row(r),
      });
      return bookmarksEdit(marks, score.uid);
    case WindowEdit.display:
      final library = m['library'] as String? ?? '';
      final own = m['own'];
      ScoreDisplays.take(
        score.id,
        own is Map ? ScoreDisplay.fromJson(own.cast()) : null,
        into: _defaultsOf(library),
        defaults: displayFromJson(_map(m['defaults'])),
      );
      ScoreDisplays.tidy(score.id);
      PrefsStore.save();
      return displayEdit(score.id, score.uid, library: library);
  }
  return null;
}

IndexRow _row(Map<String, Object?> r) => (
  title: r['title'] as String? ?? '',
  start: r['start'] as int? ?? 0,
  end: r['end'] as int? ?? 0,
  composer: r['composer'] as String? ?? '',
  genre: r['genre'] as String? ?? '',
  key: r['key'] as String? ?? '',
  tags: [for (final t in (r['tags'] as List?) ?? const []) '$t'],
);

/// A score window's side: takes [message] (the main app's copy of what it
/// saved) as this window's own, without saving, and shows it.
void adoptWindowEdit(Map<Object?, Object?> message) {
  final m = message.cast<String, Object?>();
  final score = Library.shared.scoreByUid(m['uid'] as String? ?? '');
  if (score == null) return;
  switch (m['type']) {
    case WindowEdit.bookmarks:
      final list = marksFromJson(score.id, {'bookmarks': m['bookmarks']});
      ScoreMarks.of(score.id).adoptBookmarks(list.bookmarks);
    case WindowEdit.display:
      final own = m['own'];
      ScoreDisplays.take(
        score.id,
        own is Map ? ScoreDisplay.fromJson(own.cast()) : null,
        into: _defaultsOf(m['library'] as String? ?? ''),
        defaults: displayFromJson(_map(m['defaults'])),
      );
  }
}
