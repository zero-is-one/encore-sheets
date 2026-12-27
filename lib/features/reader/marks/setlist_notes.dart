import 'dart:async';
import 'dart:ui' show Color;

import 'package:flutter/foundation.dart';

import '../../../core/library/library.dart';
import '../../../core/models/setlist.dart';
import '../../../core/models/setlist_note.dart';
import '../../../core/storage/edit_hold.dart';
import '../../../core/theme/sticky_colors.dart';
import '../../../core/unsaved_work.dart';
import 'practice_notes.dart';

/// A sticky in the practice tools' Notes that belongs to a setlist: to one
/// piece in it ([place]) or to all of it (null).
class SetlistSticky extends PracticeNote {
  SetlistSticky({
    required this.id,
    required super.text,
    super.color,
    this.place,
  });

  SetlistSticky._of(SetlistNote n)
    : this(id: n.id, text: n.text, color: _paper(n), place: n.place);

  static Color _paper(SetlistNote n) => switch (n.color) {
    final c? => Color(c),
    null => StickyColors.yellow,
  };

  int id;
  SetlistPlace? place;

  void _take(SetlistNote n) {
    text = n.text;
    color = _paper(n);
    place = n.place;
  }

  SetlistNote get _saved => SetlistNote(
    id: id,
    text: text,
    color: color == StickyColors.yellow ? null : color.toARGB32(),
    place: place,
  );
}

/// The notes of the setlist being played ([of]), as the Notes tool shows
/// and changes them: saved with the setlist, putting in only what changed
/// here. The first one about the whole setlist is its program notes
/// ([SetlistNote.program]).
class SetlistNotes extends ChangeNotifier {
  SetlistNotes._(this._library, this.setlistId) {
    _was = _inLibrary ?? const [];
    notes.addAll(_was.map(SetlistSticky._of));
    _library.addListener(_libraryChanged);
  }

  static final _all = <String, SetlistNotes>{};

  /// The notes of [setlist].
  static SetlistNotes of(Setlist setlist) {
    // Another library took its place (a restore).
    for (final n in [..._all.values]) {
      if (!identical(n._library, Library.shared)) n._drop();
    }
    if (!UnsavedWork.savers.contains(saveWaiting)) {
      UnsavedWork.savers.add(saveWaiting);
    }
    if (!UnsavedWork.closers.contains(_keepDrafts)) {
      UnsavedWork.closers.add(_keepDrafts);
    }
    return _all[setlist.id] ??= SetlistNotes._(Library.shared, setlist.id);
  }

  /// Saves the notes being typed: the app is closing or going to the
  /// background ([UnsavedWork.savers]).
  static Future<bool>? saveWaiting() {
    for (final n in [..._all.values]) {
      n.saveTyped();
    }
    return null;
  }

  static Future<void>? _keepDrafts() {
    for (final n in [..._all.values]) {
      n.keepDraft();
    }
    return null;
  }

  /// Saves what's typed, new notes not added yet too.
  static void keepTyped() {
    saveWaiting();
    _keepDrafts();
  }

  /// Where a score window hands what it changed, for the main app to save
  /// (`ScoreWindowLink`); null in the main app.
  static void Function(
    Setlist setlist,
    List<SetlistNote> was,
    List<SetlistNote> now,
  )?
  relay;

  final Library _library;
  final String setlistId;

  /// Newest first.
  final List<SetlistSticky> notes = [];

  /// The notes as last read or saved.
  late List<SetlistNote> _was;

  /// What's typed for a new note and not added yet (not saved), and the
  /// piece it would go to (null: the whole setlist).
  String draft = '';
  SetlistPlace? draftPlace;

  Timer? _typed;

  List<SetlistNote>? get _inLibrary =>
      _library.setlistById(setlistId)?.allNotes;

  List<SetlistNote> get _now => [for (final n in notes) n._saved];

  /// The notes of the piece at [place], or of the whole setlist (null).
  List<SetlistSticky> at(SetlistPlace? place) => [
    for (final n in notes)
      if (n.place == place) n,
  ];

  /// Adds a note to [place]. The first one for the whole setlist becomes its
  /// program notes.
  void add(String text, SetlistPlace? place) {
    final first = place == null && at(null).isEmpty;
    notes.insert(
      0,
      SetlistSticky(
        id: first ? SetlistNote.program : _newId(),
        text: text,
        place: place,
      ),
    );
    changed();
  }

  /// Moves [note] to [place].
  void move(SetlistSticky note, SetlistPlace? place) {
    if (note.place == place) return;
    // The program notes are always about the whole setlist.
    if (note.id == SetlistNote.program) note.id = _newId();
    if (place == null && at(null).isEmpty) note.id = SetlistNote.program;
    note.place = place;
    changed();
  }

  /// Puts [note], which was deleted, back at [index].
  void putBack(int index, SetlistSticky note) {
    // Another became the program notes meanwhile.
    if (notes.any((n) => n.id == note.id)) note.id = _newId();
    notes.insert(index.clamp(0, notes.length), note);
    changed();
  }

  int _newId() {
    var id = DateTime.now().microsecondsSinceEpoch;
    while (notes.any((n) => n.id == id)) {
      id++;
    }
    return id;
  }

  /// The app is closing: what's typed for a new note becomes one.
  void keepDraft() {
    final text = draft.trim();
    if (text.isEmpty) return;
    draft = '';
    add(text, draftPlace);
  }

  /// Call after changing [notes]: saves what changed, and notifies.
  void changed() {
    _typed?.cancel();
    _typed = null;
    _save();
    // What changed there while it was being typed.
    _libraryChanged();
    notifyListeners();
  }

  /// A note's words are being typed: [changed] once they pause.
  void typed() {
    _typed?.cancel();
    _typed = Timer(
      const Duration(milliseconds: 600),
      // Not over what a sync is writing: once it's done.
      () => EditHold.on ? typed() : changed(),
    );
  }

  /// Saves words still being typed now.
  void saveTyped() {
    if (_typed != null) changed();
  }

  void _save() {
    final setlist = _library.setlistById(setlistId);
    if (setlist == null || !identical(_library, Library.shared)) return;
    final was = _was, now = _now;
    if (listEquals(_byId(was), _byId(now))) return;
    _library.saveSetlist(setlist.withNoteChanges(was, now));
    relay?.call(setlist, was, now);
  }

  static List<SetlistNote> _byId(List<SetlistNote> notes) =>
      [...notes]..sort((a, b) => b.id.compareTo(a.id));

  /// Takes the setlist's notes as saved: changed here, by a sync, in the
  /// setlist editor, or along with the running order. A note that's still
  /// there stays the same object, so one being edited stays on screen. Not
  /// while one is being typed: saving that puts it in what's there then.
  void _libraryChanged() {
    if (_typed != null) return;
    final saved = _inLibrary;
    if (saved == null) return;
    _was = saved;
    if (listEquals(saved, _now)) return;
    final mine = {for (final n in notes) n.id: n};
    notes
      ..clear()
      ..addAll([
        for (final n in saved)
          switch (mine[n.id]) {
            final same? => same.._take(n),
            null => SetlistSticky._of(n),
          },
      ]);
    notifyListeners();
  }

  void _drop() {
    _typed?.cancel();
    _typed = null;
    _library.removeListener(_libraryChanged);
    _all.remove(setlistId);
  }
}
