import 'dart:convert';

import '../../core/library/library.dart';
import '../../core/models/setlist.dart';
import '../../core/models/setlist_note.dart';
import '../reader/display_modes.dart';
import '../reader/marks/bookmark_import.dart';
import '../reader/marks/piece_pages.dart';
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
/// - `setlistNotes`: a setlist's notes (`setlist`: its uid, `notes`: with
///   its program notes, as `SetlistNote`s). The window has them in its own
///   copy of the library, which it reads again once they're saved, so the
///   answer holds none.
/// - `display`: the display modes (`modes`, as saved) and the options
///   every mode shares (`live`: paper and auto-advance's timing). It names
///   no score: every score is read the same way.
///
/// Each also holds what the window had before (`was`), so that only what
/// changed there is put in the main app's own ([applyWindowEdit]), which
/// may have changed too.
///
/// The main app answers with what it has then (for bookmarks and notes, all
/// the score's marks: `marks`), which the window takes as its own copy
/// ([adoptWindowEdit]). It sends every score window the same when its own
/// marks or display modes change.
abstract final class WindowEdit {
  static const bookmarks = 'bookmarks';
  static const notes = 'notes';
  static const setlistNotes = 'setlistNotes';
  static const display = 'display';
  static const marks = 'marks';
}

/// A message holding score [uid]'s bookmarks ([marks]), with the details
/// for the items a songbook index adds ([songbook], by bookmark index).
/// [ScoreMarks.saved] is what they were.
Map<String, Object?> bookmarksEdit(
  ScoreMarks marks,
  String uid, {
  Map<int, IndexRow>? songbook,
}) => {
  'type': WindowEdit.bookmarks,
  'uid': uid,
  'was': marks.saved?['bookmarks'] ?? const <Object?>[],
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
Map<String, Object?> notesEdit(ScoreMarks marks, String uid) => {
  'type': WindowEdit.notes,
  'uid': uid,
  'was': marks.saved?['notes'] ?? const <Object?>[],
  'notes': [for (final n in marks.notes) n.toJson()],
};

/// A message holding what changed in [setlist]'s notes, from [was] to [now].
Map<String, Object?> setlistNotesEdit(
  Setlist setlist,
  List<SetlistNote> was,
  List<SetlistNote> now,
) => {
  'type': WindowEdit.setlistNotes,
  'setlist': setlist.uid,
  'was': [for (final n in was) n.toJson()],
  'notes': [for (final n in now) n.toJson()],
};

/// A message holding all of score [uid]'s [marks], as the main app has
/// them.
Map<String, Object?> marksUpdate(ScoreMarks marks, String uid) => {
  'type': WindowEdit.marks,
  'uid': uid,
  'marks': marksToJson(marks),
};

List<PracticeNote> _notes(Object? list) => [
  for (final n in (list as List?) ?? const []) PracticeNote.fromJson(_map(n)),
];

List<Bookmark> _bookmarks(int id, Object? list) =>
    marksFromJson(id, {'bookmarks': list}).bookmarks;

/// A message holding the display modes, and the options they share; from a
/// score window, with what they were ([was], such a message).
Map<String, Object?> displayEdit({Map<String, Object?>? was}) => {
  'type': WindowEdit.display,
  if (was != null) 'was': {'live': was['live'], 'modes': was['modes']},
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

/// The display modes in [m], as [displayEdit] holds them, with each mode
/// under its uid.
Map<String, Object?> _byMode(Map<String, Object?> m) => {
  'live': m['live'],
  'pinned': _map(m['modes'])['pinned'],
  'modes': {
    for (final x in (_map(m['modes'])['modes'] as List?) ?? const [])
      '${_map(x)['uid']}': x,
  },
};

/// [here] with what changed from [was] to [now]. A mode that's gone here
/// stays gone.
Map<String, Object?> _changed(Object? here, Object? was, Object? now) {
  final out = _map(here), old = _map(was), to = _map(now);
  return {
    for (final k in {...out.keys, ...to.keys})
      if (out.containsKey(k) || !old.containsKey(k))
        k: jsonEncode(old[k]) == jsonEncode(to[k])
            ? out[k]
            : old[k] is Map && to[k] is Map
            ? _changed(out[k], old[k], to[k])
            : to[k],
  };
}

/// Puts what a score window changed in the display modes, in edit [m],
/// into this app's.
void _mergeDisplay(Map<String, Object?> m) {
  final was = m['was'];
  if (was == null) return _takeDisplay(m);
  final here = _byMode(displayEdit());
  final next = _changed(here, _byMode(_map(was)), _byMode(m));
  final modes = _map(next['modes']);
  bool added(String uid) => !_map(here['modes']).containsKey(uid);
  _takeDisplay({
    'live': next['live'],
    'modes': {
      // New ones come first, as [DisplayModes.add] puts them.
      'modes': [
        for (final e in modes.entries)
          if (added(e.key)) e.value,
        for (final e in modes.entries)
          if (!added(e.key)) e.value,
      ],
      'pinned': next['pinned'],
    },
  });
}

/// The main app's side: applies and saves [message] from a score window,
/// as if made here (the open reader shows it). Returns what's saved now, for
/// the window to take ([adoptWindowEdit]); null if the score isn't in the
/// library or the message isn't an edit.
Map<String, Object?>? applyWindowEdit(Map<Object?, Object?> message) {
  final m = message.cast<String, Object?>();
  if (m['type'] == WindowEdit.display) {
    _mergeDisplay(m);
    PrefsStore.save();
    return displayEdit();
  }
  if (m['type'] == WindowEdit.setlistNotes) {
    final uid = m['setlist'];
    final setlist = Library.shared.setlists
        .where((l) => l.uid == uid)
        .firstOrNull;
    if (setlist == null) return null;
    Library.shared.saveSetlist(
      setlist.withNoteChanges(
        SetlistNote.listFromJson(m['was']),
        SetlistNote.listFromJson(m['notes']),
      ),
    );
    return {'type': WindowEdit.setlistNotes, 'setlist': uid};
  }
  final score = Library.shared.scoreByUid(m['uid'] as String? ?? '');
  if (score == null) return null;
  switch (m['type']) {
    case WindowEdit.bookmarks:
      final marks = ScoreMarks.of(score.id);
      final placed = takeBookmarkChanges(
        marks.bookmarks,
        was: _bookmarks(score.id, m['was']),
        now: _bookmarks(score.id, m['bookmarks']),
      );
      // Saves, and makes, renames or trashes their items.
      marks.changed();
      giveSongbookDetails(marks, {
        for (final r in ((m['songbook'] as List?) ?? const []).map(_map))
          if (placed[r['index']! as int] case final b?)
            marks.bookmarks.indexOf(b): _row(r),
      });
      return marksUpdate(marks, score.uid);
    case WindowEdit.notes:
      final marks = ScoreMarks.of(score.id)
        ..takeNotes(was: _notes(m['was']), now: _notes(m['notes']));
      return marksUpdate(marks, score.uid);
  }
  return null;
}

/// Edit [m] of a score's notes or bookmarks, on the pages a sync has moved
/// its own to since ([order], as in [ScoreMarks.remapPages]).
Map<Object?, Object?> movedEdit(Map<Object?, Object?> m, List<int?> order) {
  switch (m['type']) {
    case WindowEdit.notes:
      List<Object?> follow(Object? list) {
        final notes = _notes(list);
        ScoreNotes.followPages(notes, ScoreMarks.newPages(order));
        return [for (final n in notes) n.toJson()];
      }
      return {...m, 'was': follow(m['was']), 'notes': follow(m['notes'])};
    case WindowEdit.bookmarks:
      // Those on deleted pages go, as here.
      Map<int, Object?> follow(Object? list) => {
        for (final (i, b) in ((list as List?) ?? const []).map(_map).indexed)
          if (movedRange(
                b['start']! as int,
                (b['end'] ?? b['start'])! as int,
                order,
              )
              case final at?)
            i: {...b, 'start': at.start, if (b['end'] != null) 'end': at.end},
      };
      final now = follow(m['bookmarks']);
      final left = [...now.keys];
      return {
        ...m,
        'was': [...follow(m['was']).values],
        'bookmarks': [...now.values],
        if (m['songbook'] case final List<Object?> rows)
          'songbook': [
            for (final r in rows.map(_map))
              if (now.containsKey(r['index']))
                {...r, 'index': left.indexOf(r['index']! as int)},
          ],
      };
  }
  return m;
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

/// A score window's side: takes [message] (the main app's marks or display
/// modes) as this window's own, without saving, and shows it.
void adoptWindowEdit(Map<Object?, Object?> message) {
  final m = message.cast<String, Object?>();
  if (m['type'] == WindowEdit.display) {
    final now = displayEdit();
    if (jsonEncode([now['live'], now['modes']]) !=
        jsonEncode([m['live'], m['modes']])) {
      _takeDisplay(m);
    }
    return;
  }
  if (m['type'] != WindowEdit.marks) return;
  final score = Library.shared.scoreByUid(m['uid'] as String? ?? '');
  if (score != null) ScoreMarks.of(score.id).adoptAll(_map(m['marks']));
}

extension AdoptMarks on ScoreMarks {
  /// Takes the main app's marks [j] in place of these, but for the zooms:
  /// each window's are its own.
  void adoptAll(Map<String, Object?> j) {
    final theirs = marksFromJson(id, j);
    // Reflow found the systems here, and the main app hasn't looked.
    final ownZones = theirs.zones.isEmpty;
    String say(ScoreMarks m) => jsonEncode({
      ...marksToJson(m),
      'zooms': null,
      'landscapeZooms': null,
      if (ownZones) 'zones': null,
    });
    final before = saved?['notes'];
    saved = j;
    if (say(this) == say(theirs)) return;
    if (!adoptNotes(theirs.notes)) {
      // Words being typed here are sent as a change to what was.
      saved = {...j, 'notes': before};
    }
    void list<T>(List<T> mine, List<T> now) => mine
      ..clear()
      ..addAll(now);
    void pages<T>(Map<int, T> mine, Map<int, T> now) => mine
      ..clear()
      ..addAll(now);
    list(links, theirs.links);
    list(buttons, theirs.buttons);
    list(pastes, theirs.pastes);
    list(cuts, theirs.cuts);
    pages(crops, theirs.crops);
    pages(angles, theirs.angles);
    pages(splits, theirs.splits);
    noStops
      ..clear()
      ..addAll(theirs.noStops);
    if (!ownZones) pages(zones, theirs.zones);
    // A new revision, and shown.
    adoptBookmarks(theirs.bookmarks);
  }
}
