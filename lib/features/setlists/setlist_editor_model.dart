import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../core/l10n/l10n.dart';
import '../../core/library/last_played.dart';
import '../../core/models/setlist_folders.dart';
import '../../core/models/setlist_note.dart';
import '../../core/models/setlist_rearrange.dart';
import '../../core/sample_data/sample_library.dart';
import '../reader/browse/index_collation.dart';

/// How the setlist's running order was last arranged: by hand, or with one
/// of the Sort menu's choices.
enum PlayOrder {
  manual,
  title,
  leastRecent,
  shuffle; // Saved by name: shown as "Random".

  String label(AppLocalizations l10n) => switch (this) {
    // Not offered: it's what moving a row by hand makes it.
    manual => '',
    title => l10n.setlistOrderTitle,
    leastRecent => l10n.setlistOrderLeastRecent,
    shuffle => l10n.setlistOrderRandom,
  };
}

/// One slot in the running order: a score, or an empty slot: one whose
/// score hasn't synced to this device yet ([waiting] is its uid), or a
/// placeholder made by an older version, with a [note] such as "Hymn TBC".
/// [key] is stable across reorders.
class SetlistEntry {
  SetlistEntry.score(this.key, int this.scoreId, {this.notes = const []})
    : note = '',
      waiting = null;

  SetlistEntry.placeholder(
    this.key, {
    this.note = '',
    this.waiting,
    this.notes = const [],
  }) : scoreId = null;

  final int key;
  final int? scoreId;
  final String note;

  /// Uid of the score this slot waits for, if any (see [Setlist.waiting]).
  /// It moves with the slot, so the score still lands in its place.
  final String? waiting;

  /// The notes about this piece in this setlist, the newest first. They go
  /// wherever it goes.
  final List<SetlistNote> notes;

  bool get isPlaceholder => scoreId == null;

  Score? get score => switch (scoreId) {
    final id? => scoreById(id),
    null => null,
  };
}

/// Mutable working copy of a setlist in the editor. The screen saves it to
/// the library when it closes ([toSetlist]).
class SetlistEditorModel extends ChangeNotifier {
  SetlistEditorModel({Setlist? setlist})
    : id = setlist?.id ?? 'new',
      name = setlist?.name ?? 'Untitled setlist',
      label = setlist?.meta ?? '',
      folder = setlist?.folder ?? '',
      notes = setlist?.notes ?? '',
      _notesColor = setlist?.notesColor,
      _notes = [
        for (final n in setlist?.stickies ?? const <SetlistNote>[])
          if (n.place == null) n,
      ],
      perform = setlist?.perform ?? false,
      playOrder =
          PlayOrder.values.asNameMap()[setlist?.playOrder] ?? PlayOrder.manual {
    final ids = [...?setlist?.scoreIds];
    final slots = {
      for (final p in setlist?.placeholders ?? const <SetlistPlaceholder>[])
        p.index: p.note,
    };
    final about = <SetlistPlace, List<SetlistNote>>{};
    for (final n in setlist?.allNotes ?? const <SetlistNote>[]) {
      if (n.place case final p?) (about[p] ??= []).add(n);
    }
    final come = <String, int>{};
    for (final uid in ids.map(SetlistPlaces.keyOf).nonNulls) {
      come[uid] = (come[uid] ?? 0) + 1;
    }
    final total = ids.length + slots.length;
    final entries = _all;
    var slot = 0;
    for (var i = 0; i < total; i++) {
      if (slots.containsKey(i)) {
        entries.add(
          SetlistEntry.placeholder(
            _nextKey++,
            note: slots[i]!,
            waiting: setlist?.waiting[i],
            notes: about[_nextPlace(setlist?.waiting[i], come)] ?? const [],
          ),
        );
      } else if (ids.isNotEmpty) {
        entries.add(
          SetlistEntry.score(
            _nextKey++,
            ids.removeAt(0),
            notes: about[setlist?.placeAt(slot++)] ?? const [],
          ),
        );
      }
    }
    _hideTrashed(_all);
    Library.shared.addListener(_libraryChanged);
  }

  /// The place of the next piece with score [uid], when [come] of each came
  /// before it. Slots waiting for a score come after the scores here.
  static SetlistPlace? _nextPlace(String? uid, Map<String, int> come) {
    if (uid == null) return null;
    final nth = come[uid] ?? 0;
    come[uid] = nth + 1;
    return (score: uid, nth: nth);
  }

  final String id;
  String name;
  String label;
  String folder;

  /// The program notes, and what else is noted about the whole setlist.
  String notes;
  final int? _notesColor;
  final List<SetlistNote> _notes;
  PlayOrder playOrder;
  bool perform;

  /// Nothing has been added or written and the name is untouched, or empty
  /// (a new setlist left as it was isn't saved).
  bool get isBlank =>
      id == 'new' &&
      entries.isEmpty &&
      (name.trim().isEmpty || name.trim() == 'Untitled setlist') &&
      [label, folder, notes].every((t) => t.trim().isEmpty);

  /// The rows. Scores in the Trash have none.
  final entries = <SetlistEntry>[];

  /// The running order as it was when [_hidden] was last looked at, those
  /// included.
  List<SetlistEntry> _all = [];

  /// Those whose scores are in the Trash: they keep their places
  /// ([withHidden]), for when a score is recovered.
  Set<SetlistEntry> _hidden = {};

  final _library = Library.shared;

  /// [entries] and what's hidden among them. Without scores erased since.
  List<SetlistEntry> get _whole => [
    for (final e in withHidden(_all, entries, _hidden.contains))
      if (e.isPlaceholder || _library.tryById(e.scoreId!) != null) e,
  ];

  /// Shows those of [all] whose scores aren't in the Trash.
  void _hideTrashed(List<SetlistEntry> all) {
    _all = all;
    _hidden = {
      for (final e in all)
        if (!e.isPlaceholder && _library.liveScore(e.scoreId!) == null) e,
    };
    entries
      ..clear()
      ..addAll(all.where((e) => !_hidden.contains(e)));
  }

  /// A sync may delete or recover a score meanwhile.
  void _libraryChanged() {
    bool shows(SetlistEntry e) =>
        e.isPlaceholder || _library.liveScore(e.scoreId!) != null;
    if (entries.every(shows) && !_hidden.any(shows)) return;
    final all = _whole;
    for (final e in [...entries]) {
      if (shows(e)) continue;
      _letGo(e.key);
      entries.remove(e);
      if (selectedKey == e.key) selectedKey = null;
    }
    _hideTrashed(all);
    notifyListeners();
  }

  /// Key of the selected row (keyboard reorder and delete), if any.
  int? selectedKey;

  var _nextKey = 0;

  /// The row new scores go in after: its key, [_top] above the first row,
  /// or null at the bottom.
  int? _spotKey;
  static const _top = -1;

  /// Where new scores go in (the row for the next score): the index the next
  /// one gets, from 0 (the top) to the order's length (the bottom).
  int get spot => switch (_spotKey) {
    null => entries.length,
    _top => 0,
    final key => entries.indexWhere((e) => e.key == key) + 1,
  };

  /// Goes up each time the spot should be scrolled into view: it was moved
  /// with a button or a key, or a score went in there.
  int get spotShown => _spotShown;
  var _spotShown = 0;

  /// Moves the spot to [index], held to the order's ends.
  void moveSpot(int index) {
    _setSpot(index);
    _spotShown++;
    notifyListeners();
  }

  void _setSpot(int index) => _spotKey = index >= entries.length
      ? null
      : index <= 0
      ? _top
      : entries[index - 1].key;

  /// Leaves the spot where it is while the row [key] it follows goes.
  void _letGo(int key) {
    if (_spotKey == key) {
      final i = entries.indexWhere((e) => e.key == key);
      _spotKey = i == 0 ? _top : entries[i - 1].key;
    }
  }

  int get pieces => entries.where((e) => !e.isPlaceholder).length;

  /// Length of the whole order in seconds, only when every score in it has
  /// a duration set (null otherwise).
  int? get seconds {
    final scores = [for (final e in entries) ?e.score];
    if (scores.isEmpty || scores.any((s) => s.seconds == null)) return null;
    return scores.fold<int>(0, (t, s) => t + s.seconds!);
  }

  bool contains(int scoreId) => entries.any((e) => e.scoreId == scoreId);

  /// [scoreId]'s place in the order, counted from 1 (as its row is
  /// numbered), or null when it isn't in it.
  int? positionOf(int scoreId) {
    final i = entries.indexWhere((e) => e.scoreId == scoreId);
    return i < 0 ? null : i + 1;
  }

  /// Takes [scoreId] out of the order (its first row).
  void removeScore(int scoreId) {
    final i = entries.indexWhere((e) => e.scoreId == scoreId);
    if (i >= 0) remove(entries[i].key);
  }

  void update(VoidCallback change) {
    change();
    notifyListeners();
  }

  /// Adds [scoreId] at [index], or at the [spot] when null: the spot then
  /// follows it, so scores added one after another keep that order.
  /// Returns what takes it out again (for Undo).
  VoidCallback add(int scoreId, {int? index}) {
    final entry = SetlistEntry.score(_nextKey++, scoreId);
    entries.insert((index ?? spot).clamp(0, entries.length), entry);
    if (index == null) {
      if (_spotKey != null) _spotKey = entry.key;
      _spotShown++;
    }
    notifyListeners();
    return () {
      if (!_disposed) remove(entry.key);
    };
  }

  /// Takes row [key] out of the order. Returns what puts it back where it
  /// was (for Undo); that does nothing once the editor has closed.
  VoidCallback remove(int key) {
    final i = entries.indexWhere((e) => e.key == key);
    if (i < 0) return () {};
    _letGo(key);
    final entry = entries.removeAt(i);
    if (selectedKey == key) selectedKey = null;
    notifyListeners();
    return () {
      if (_disposed || entries.contains(entry)) return;
      entries.insert(min(i, entries.length), entry);
      notifyListeners();
    };
  }

  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    _library.removeListener(_libraryChanged);
    super.dispose();
  }

  void select(int? key) {
    selectedKey = selectedKey == key ? null : key;
    notifyListeners();
  }

  /// Moves the row at [oldIndex] to [newIndex] (counted with it removed, as
  /// [ReorderableListView.onReorderItem] gives it).
  void reorder(int oldIndex, int newIndex) {
    _letGo(entries[oldIndex].key);
    entries.insert(newIndex, entries.removeAt(oldIndex));
    playOrder = PlayOrder.manual;
    notifyListeners();
  }

  /// [reorder] for a list that also shows the row for the next score, as a row
  /// at index [spot]: moves a row past that row or that row itself. The
  /// line stays put when a row moves.
  void reorderWithSpot(int oldIndex, int newIndex) {
    final rows = <SetlistEntry?>[...entries]..insert(spot, null);
    final moved = rows.removeAt(oldIndex);
    rows.insert(newIndex, moved);
    entries
      ..clear()
      ..addAll(rows.nonNulls);
    _setSpot(rows.indexOf(null));
    if (moved != null) playOrder = PlayOrder.manual;
    notifyListeners();
  }

  /// Moves the selected row by [delta] (Alt+↑/↓). Returns whether it moved.
  bool moveSelected(int delta) {
    final i = entries.indexWhere((e) => e.key == selectedKey);
    final to = i + delta;
    if (i < 0 || to < 0 || to >= entries.length) return false;
    _letGo(entries[i].key);
    entries.insert(to, entries.removeAt(i));
    playOrder = PlayOrder.manual;
    notifyListeners();
    return true;
  }

  /// Rearranges the scores by [order]; empty slots keep to the end.
  /// Returns what puts the old order back (for Undo): scores added since
  /// stay, after the one they follow, and removed ones stay gone.
  VoidCallback applyOrder(PlayOrder order, {Random? random}) {
    final before = (entries: [...entries], order: playOrder, spot: _spotKey);
    void undo() {
      if (_disposed) return;
      final now = {for (final e in entries) e.key: e};
      final old = {for (final e in before.entries) e.key};
      final back = [for (final e in before.entries) ?now[e.key]];
      for (final (i, e) in entries.indexed) {
        if (old.contains(e.key)) continue;
        final after = i == 0 ? null : entries[i - 1].key;
        back.insert(back.indexWhere((b) => b.key == after) + 1, e);
      }
      entries
        ..clear()
        ..addAll(back);
      playOrder = before.order;
      final spot = before.spot;
      if (spot == null || spot == _top || now.containsKey(spot)) {
        _spotKey = spot;
      }
      notifyListeners();
    }

    playOrder = order;
    final scored = entries.where((e) => !e.isPlaceholder).toList();
    final slots = entries.where((e) => e.isPlaceholder).toList();
    switch (order) {
      case PlayOrder.manual:
        notifyListeners();
        return undo;
      case PlayOrder.title:
        scored.sort((a, b) => compareIndexed(a.score!.title, b.score!.title));
      case PlayOrder.leastRecent:
        // Never opened, then the longest ago. Ties go by the library, which
        // runs from most to least recently opened.
        final played = LastPlayed.lookUp();
        final rank = {
          for (final (i, s) in Library.shared.scores.indexed) s.id: i,
        };
        scored.sort((a, b) {
          final x = played(a.score!)?.millisecondsSinceEpoch ?? -1;
          final y = played(b.score!)?.millisecondsSinceEpoch ?? -1;
          return x != y
              ? x.compareTo(y)
              : (rank[b.scoreId] ?? 0).compareTo(rank[a.scoreId] ?? 0);
        });
      case PlayOrder.shuffle:
        scored.shuffle(random);
    }
    entries
      ..clear()
      ..addAll([...scored, ...slots]);
    notifyListeners();
    return undo;
  }

  /// Every note but the program notes, at its piece's place in [entries].
  List<SetlistNote> _stickies(List<SetlistEntry> entries) {
    final come = <String, int>{};
    return [
      ..._notes,
      for (final waiting in [false, true])
        for (final e in entries)
          if (e.isPlaceholder == waiting)
            if (_nextPlace(
                  waiting ? e.waiting : SetlistPlaces.keyOf(e.scoreId!),
                  come,
                )
                case final place?)
              for (final n in e.notes) n.at(place),
    ]..sort((a, b) => b.id.compareTo(a.id));
  }

  /// The edited setlist: its scores in order, with the empty slots kept
  /// beside them.
  Setlist toSetlist() {
    final entries = _whole;
    return Setlist(
      id: id,
      name: name.trim().isEmpty ? 'Untitled setlist' : name.trim(),
      meta: label.trim().isEmpty ? 'Setlist' : label.trim(),
      scoreIds: [for (final e in entries) ?e.scoreId],
      folder: cleanFolder(folder),
      notes: notes.trim(),
      notesColor: notes.trim().isEmpty ? null : _notesColor,
      stickies: _stickies(entries),
      perform: perform,
      playOrder: playOrder.name,
      placeholders: [
        for (final (i, e) in entries.indexed)
          if (e.isPlaceholder) (index: i, note: e.note),
      ],
      waiting: {for (final (i, e) in entries.indexed) i: ?e.waiting},
    );
  }
}

/// Folders the [setlists] are filed in, with how many each holds, the
/// fullest first (then A to Z). Folders differing only in case count as
/// one, spelled as the first setlist has it. The folders [kept] follow,
/// though no setlist is right in them.
Map<String, int> setlistFolders(
  Iterable<Setlist> setlists, {
  Iterable<String> kept = const [],
}) {
  final counts = <String, int>{};
  final spelling = <String, String>{};
  for (final l in setlists) {
    final f = cleanFolder(l.folder);
    if (f.isEmpty) continue;
    final k = f.toLowerCase();
    spelling.putIfAbsent(k, () => f);
    counts[k] = (counts[k] ?? 0) + 1;
  }
  for (final f in kept) {
    spelling.putIfAbsent(f.toLowerCase(), () => f);
    counts.putIfAbsent(f.toLowerCase(), () => 0);
  }
  final keys = counts.keys.toList()
    ..sort(
      (a, b) => counts[b]!.compareTo(counts[a]!) != 0
          ? counts[b]!.compareTo(counts[a]!)
          : a.compareTo(b),
    );
  return {for (final k in keys) spelling[k]!: counts[k]!};
}

/// What the editor was closed with.
enum SetlistEditorAction { play, share }

/// Returned by `SetlistEditorScreen.open` when the editor closes with Play
/// or Share ([perform]: start the setlist in performance mode).
class SetlistEditorResult {
  const SetlistEditorResult({
    required this.action,
    required this.setlist,
    this.perform = false,
  });

  final SetlistEditorAction action;
  final Setlist setlist;
  final bool perform;
}
