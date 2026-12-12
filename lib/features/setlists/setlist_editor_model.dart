import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../core/l10n/l10n.dart';
import '../../core/sample_data/sample_library.dart';

/// How the setlist's running order is arranged.
enum PlayOrder {
  manual,
  title,
  leastRecent,
  shuffle; // Saved by name: shown as "Random".

  String label(AppLocalizations l10n) => switch (this) {
    manual => l10n.setlistOrderManual,
    title => l10n.setlistOrderTitle,
    leastRecent => l10n.setlistOrderLeastRecent,
    shuffle => l10n.setlistOrderRandom,
  };
}

/// One slot in the running order: a score, or a placeholder (no score yet)
/// with a [note] such as "Hymn TBC". [key] is stable across reorders.
class SetlistEntry {
  SetlistEntry.score(this.key, int this.scoreId) : note = '';

  SetlistEntry.placeholder(this.key, {this.note = ''}) : scoreId = null;

  final int key;
  int? scoreId;
  String note;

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
      perform = setlist?.perform ?? false,
      playOrder =
          PlayOrder.values.asNameMap()[setlist?.playOrder] ?? PlayOrder.manual {
    final ids = [...?setlist?.scoreIds];
    final slots = {
      for (final p in setlist?.placeholders ?? const <SetlistPlaceholder>[])
        p.index: p.note,
    };
    final total = ids.length + slots.length;
    for (var i = 0; i < total; i++) {
      if (slots.containsKey(i)) {
        entries.add(SetlistEntry.placeholder(_nextKey++, note: slots[i]!));
      } else if (ids.isNotEmpty) {
        entries.add(SetlistEntry.score(_nextKey++, ids.removeAt(0)));
      }
    }
  }

  final String id;
  String name;
  String label;
  String folder;
  String notes;
  PlayOrder playOrder;
  bool perform;

  /// Nothing has been added and the name is untouched (a new setlist left
  /// as it was isn't saved).
  bool get isBlank =>
      id == 'new' && entries.isEmpty && name == 'Untitled setlist';

  final entries = <SetlistEntry>[];

  /// Key of the selected row (keyboard reorder and delete), if any.
  int? selectedKey;

  var _nextKey = 0;

  int get pieces => entries.where((e) => !e.isPlaceholder).length;

  /// Length of the whole order in seconds, only when every score in it has
  /// a duration set by hand (null otherwise: page-count guesses aren't
  /// worth showing).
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

  /// Adds [scoreId] at [index] (the end when null).
  void add(int scoreId, {int? index}) {
    final entry = SetlistEntry.score(_nextKey++, scoreId);
    entries.insert(index?.clamp(0, entries.length) ?? entries.length, entry);
    notifyListeners();
  }

  void addPlaceholder({String note = ''}) {
    entries.add(SetlistEntry.placeholder(_nextKey++, note: note));
    notifyListeners();
  }

  /// Takes row [key] out of the order. Returns what puts it back where it
  /// was (for Undo); that does nothing once the editor has closed.
  VoidCallback remove(int key) {
    final i = entries.indexWhere((e) => e.key == key);
    if (i < 0) return () {};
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
    super.dispose();
  }

  /// Fills placeholder [key] with [scoreId].
  void fill(int key, int scoreId) {
    entries.firstWhere((e) => e.key == key).scoreId = scoreId;
    notifyListeners();
  }

  void select(int? key) {
    selectedKey = selectedKey == key ? null : key;
    notifyListeners();
  }

  /// Moves the row at [oldIndex] to [newIndex] (counted with it removed, as
  /// [ReorderableListView.onReorderItem] gives it).
  void reorder(int oldIndex, int newIndex) {
    entries.insert(newIndex, entries.removeAt(oldIndex));
    playOrder = PlayOrder.manual;
    notifyListeners();
  }

  /// Moves the selected row by [delta] (Alt+↑/↓). Returns whether it moved.
  bool moveSelected(int delta) {
    final i = entries.indexWhere((e) => e.key == selectedKey);
    final to = i + delta;
    if (i < 0 || to < 0 || to >= entries.length) return false;
    entries.insert(to, entries.removeAt(i));
    playOrder = PlayOrder.manual;
    notifyListeners();
    return true;
  }

  /// Rearranges the scores by [order]; placeholders keep to the end.
  void applyOrder(PlayOrder order, {Random? random}) {
    playOrder = order;
    final scored = entries.where((e) => !e.isPlaceholder).toList();
    final slots = entries.where((e) => e.isPlaceholder).toList();
    switch (order) {
      case PlayOrder.manual:
        notifyListeners();
        return;
      case PlayOrder.title:
        scored.sort((a, b) => a.score!.title.compareTo(b.score!.title));
      case PlayOrder.leastRecent:
        // The library runs from most to least recently opened.
        int rank(SetlistEntry e) =>
            Library.shared.scores.indexWhere((s) => s.id == e.scoreId);
        scored.sort((a, b) => rank(b).compareTo(rank(a)));
      case PlayOrder.shuffle:
        scored.shuffle(random);
    }
    entries
      ..clear()
      ..addAll([...scored, ...slots]);
    notifyListeners();
  }

  /// The edited setlist: its scores in order, with the placeholders' places
  /// and notes kept beside them.
  Setlist toSetlist() => Setlist(
    id: id,
    name: name.trim().isEmpty ? 'Untitled setlist' : name.trim(),
    meta: label.trim().isEmpty ? 'Setlist' : label.trim(),
    scoreIds: [for (final e in entries) ?e.scoreId],
    folder: folder.trim(),
    notes: notes.trim(),
    perform: perform,
    playOrder: playOrder.name,
    placeholders: [
      for (final (i, e) in entries.indexed)
        if (e.isPlaceholder) (index: i, note: e.note),
    ],
  );
}

/// Folders the [setlists] are filed in, with how many each holds, the
/// fullest first (then A to Z). Folders differing only in case count as
/// one, spelled as the first setlist has it.
Map<String, int> setlistFolders(Iterable<Setlist> setlists) {
  final counts = <String, int>{};
  final spelling = <String, String>{};
  for (final l in setlists) {
    final f = l.folder.trim();
    if (f.isEmpty) continue;
    final k = f.toLowerCase();
    spelling.putIfAbsent(k, () => f);
    counts[k] = (counts[k] ?? 0) + 1;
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
