import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import '../../../core/storage/edit_hold.dart';
import '../../../core/theme/sticky_colors.dart';
import 'three_way.dart';

/// A sticky in the practice tools' Notes: about one 0-based [page] of the
/// score, or the whole score (null). It never shows on the music.
class PracticeNote {
  PracticeNote({
    required this.text,
    this.page,
    this.color = StickyColors.yellow,
  });

  factory PracticeNote.fromJson(Map<String, Object?> j) => PracticeNote(
    text: j['text'] as String? ?? '',
    page: j['page'] as int?,
    color: Color(j['color'] as int? ?? StickyColors.yellow.toARGB32()),
  );

  String text;
  int? page;
  Color color;

  Map<String, Object?> toJson() => {
    'text': text,
    'page': ?page,
    'color': color.toARGB32(),
  };
}

/// A score's practice notes, kept with its marks (`ScoreMarks`) so they
/// follow their pages through page edits.
mixin ScoreNotes on ChangeNotifier {
  /// Newest first.
  final List<PracticeNote> notes = [];

  /// What's typed for a new note and not added yet (not saved), and the
  /// page it would go on (null: the whole score).
  String noteDraft = '';
  int? draftPage;

  /// The app is closing: what's typed for a new note becomes one.
  void keepDraft() {
    final text = noteDraft.trim();
    if (text.isEmpty) return;
    noteDraft = '';
    notes.insert(0, PracticeNote(text: text, page: draftPage));
    notesChanged();
  }

  /// Writes the score's marks, notes included, to storage.
  @protected
  void saveMarks();

  /// Where a score window hands its notes, for the main app to save
  /// (`ScoreWindowLink`); null in the main app.
  static void Function(ScoreNotes marks)? relay;

  Timer? _typed;

  /// Call after changing [notes]: saves and notifies. Nothing drawn on the
  /// page depends on them, so it's no new revision of the marks.
  void notesChanged() {
    _typed?.cancel();
    _typed = null;
    saveMarks();
    notifyListeners();
    relay?.call(this);
  }

  /// A note's words are being typed: [notesChanged] once they pause.
  void noteTyped() {
    _typed?.cancel();
    _typed = Timer(
      const Duration(milliseconds: 600),
      // Not over what a sync is writing: once it's done.
      () => EditHold.on ? noteTyped() : notesChanged(),
    );
  }

  /// Words are being typed and not saved yet.
  @protected
  bool get typing => _typed != null;

  /// Saves words still being typed now.
  void saveTyped() {
    if (typing) notesChanged();
  }

  /// Lets go of words waiting to be saved.
  @protected
  void dropTyped() {
    _typed?.cancel();
    _typed = null;
  }

  /// These notes were read again from storage, changed there: goes on with
  /// [old]'s, as saved in [was]. What [old] changed since is put in these,
  /// its draft too, and notes that say the same stay the same objects, so
  /// one being edited stays on screen.
  @protected
  void takeOverNotes(ScoreNotes old, List<PracticeNote> was) {
    String say(PracticeNote n) => jsonEncode(n.toJson());
    noteDraft = old.noteDraft;
    draftPage = old.draftPage;
    // Several may say the same: each is matched once.
    final mine = <String, List<PracticeNote>>{};
    for (final n in old.notes) {
      (mine[say(n)] ??= []).add(n);
    }
    final before = {for (final n in was) say(n)};
    final theirs = {for (final n in notes) say(n)};
    final merged = [
      for (final e in mine.entries)
        if (!before.contains(e.key) && !theirs.contains(e.key)) ...e.value,
      for (final n in notes)
        if (mine[say(n)] case final same? when same.isNotEmpty)
          same.removeAt(0)
        else if (!before.contains(say(n)))
          n,
    ];
    notes
      ..clear()
      ..addAll(merged);
    if (old.typing) noteTyped();
  }

  /// Takes [list] as the notes, without saving: the main app's copy, once
  /// it has saved them (or another window changed them). Updated in place,
  /// so a note being edited stays on screen. Not while one is being typed:
  /// newer words are about to be sent. False if not taken.
  bool adoptNotes(List<PracticeNote> list) {
    if (_typed != null) return false;
    _merge(list);
    notifyListeners();
    return true;
  }

  /// Saves what a score window changed in the notes, from [was] to [now];
  /// what else changed here meanwhile stays. A note changed there and here
  /// is kept both ways.
  void takeNotes({
    required List<PracticeNote> was,
    required List<PracticeNote> now,
  }) {
    mergeChanges<PracticeNote>(
      into: notes,
      was: was,
      now: now,
      same: [
        (a, b) => a.text == b.text && a.page == b.page && a.color == b.color,
        (a, b) => a.text == b.text,
      ],
      take: (n, was, now) {
        if (now.text != was.text) n.text = now.text;
        if (now.page != was.page) n.page = now.page;
        if (now.color != was.color) n.color = now.color;
      },
      keepLost: true,
    );
    notesChanged();
  }

  /// Unchanged notes are told by what they say; the rest are paired from
  /// the end, since new ones go on top.
  void _merge(List<PracticeNote> list) {
    final merged = [...list];
    final left = [...notes];
    final changed = <int>[];
    for (final (i, n) in list.indexed) {
      final at = left.indexWhere(
        (o) => o.text == n.text && o.page == n.page && o.color == n.color,
      );
      at < 0 ? changed.add(i) : merged[i] = left.removeAt(at);
    }
    for (final i in changed.reversed) {
      if (left.isEmpty) break;
      merged[i] = left.removeLast()
        ..text = list[i].text
        ..page = list[i].page
        ..color = list[i].color;
    }
    notes
      ..clear()
      ..addAll(merged);
  }

  /// Moves the notes along with their pages ([to]: new page by old one);
  /// those on deleted pages go, but for one still being typed ([draftPage]),
  /// which is about the whole score then.
  @protected
  void remapNotes(Map<int, int> to) {
    notes.removeWhere((n) => n.page != null && to[n.page] == null);
    followPages(notes, to);
    draftPage = to[draftPage];
  }

  /// As [remapNotes], for [notes] that hold what isn't saved yet: one on a
  /// deleted page is about the whole score then.
  static void followPages(List<PracticeNote> notes, Map<int, int> to) {
    for (final n in notes) {
      if (n.page case final p?) n.page = to[p];
    }
  }
}
