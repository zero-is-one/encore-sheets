import '../../core/library/library.dart';
import '../reader/display_modes.dart';
import '../reader/marks/bookmark_import.dart';
import '../reader/marks/score_marks.dart';
import '../reader/marks/score_marks_json.dart';
import '../reader/settings/prefs_store.dart';

/// The edits a score window hands the main app to save (see
/// `ScoreWindowLink`), as messages that can cross between engines: maps of
/// plain values only. A score goes by its uid, which every engine shares.
///
/// - `bookmarks`: a score's whole bookmark list (`uid`, `bookmarks` as
///   saved), and for a songbook index the details of the items it adds
///   (`songbook`: rows, each with its bookmark's `index`).
/// - `notes`: a score's whole list of practice notes (`uid`, `notes` as
///   saved).
/// - `display`: the display modes (`modes`, as saved) and the options
///   every mode shares (`live`: paper and auto-advance's timing). It names
///   no score: every score is read the same way.
///
/// The main app answers each with the same message holding what it saved
/// ([applyWindowEdit]), which the window takes as its own copy
/// ([adoptWindowEdit]), as do the other score windows open.
abstract final class WindowEdit {
  static const bookmarks = 'bookmarks';
  static const notes = 'notes';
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

/// A message holding score [uid]'s practice notes ([marks]).
Map<String, Object?> notesEdit(ScoreNotes marks, String uid) => {
  'type': WindowEdit.notes,
  'uid': uid,
  'notes': [for (final n in marks.notes) n.toJson()],
};

List<PracticeNote> _notes(Map<String, Object?> m) => [
  for (final n in (m['notes'] as List?) ?? const [])
    PracticeNote.fromJson(_map(n)),
];

/// A message holding the display modes, and the options they share.
Map<String, Object?> displayEdit() => {
  'type': WindowEdit.display,
  'live': displayToJson(DisplayModes.live),
  'modes': DisplayModes.toJson(),
};

/// Takes the display modes in display edit [m] as this app's own.
void _takeDisplay(Map<String, Object?> m) {
  DisplayModes.live = displayFromJson(_map(m['live']));
  DisplayModes.fromJson(_map(m['modes']));
  DisplayModes.changed.value++;
}

Map<String, Object?> _map(Object? o) => ((o as Map?) ?? const {}).cast();

/// The main app's side: applies and saves [message] from a score window,
/// as if made here (the open reader shows it). Returns what was saved, as
/// a message of the same kind; null if the score isn't in the library or
/// the message isn't an edit.
Map<String, Object?>? applyWindowEdit(Map<Object?, Object?> message) {
  final m = message.cast<String, Object?>();
  if (m['type'] == WindowEdit.display) {
    _takeDisplay(m);
    PrefsStore.save();
    return displayEdit();
  }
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
    case WindowEdit.notes:
      final marks = ScoreMarks.of(score.id)..takeNotes(_notes(m));
      return notesEdit(marks, score.uid);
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
  if (m['type'] == WindowEdit.display) return _takeDisplay(m);
  final score = Library.shared.scoreByUid(m['uid'] as String? ?? '');
  if (score == null) return;
  switch (m['type']) {
    case WindowEdit.bookmarks:
      final list = marksFromJson(score.id, {'bookmarks': m['bookmarks']});
      ScoreMarks.of(score.id).adoptBookmarks(list.bookmarks);
    case WindowEdit.notes:
      ScoreMarks.of(score.id).adoptNotes(_notes(m));
  }
}
