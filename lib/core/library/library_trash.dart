part of 'library.dart';

/// The Trash: deleting, recovering and erasing scores. Erasing leaves a
/// tombstone so sync knows the score was deleted.
extension LibraryTrash on Library {
  bool isTrashed(int id) => _trash.any((t) => t.score.id == id);

  /// Moves [ids] to the Trash, with the items made from them (they show
  /// its PDF, so they can't stay without it).
  void trashScores(Iterable<int> ids) {
    final set = ids.toSet();
    final parents = {
      for (final s in _scores)
        if (set.contains(s.id)) s.uid,
    };
    set.addAll([
      for (final s in _scores)
        if (s.isItem && parents.contains(s.parent)) s.id,
    ]);
    final now = DateTime.now();
    _trash.insertAll(0, [
      for (final s in _scores)
        if (set.contains(s.id)) (score: s, deletedAt: now),
    ]);
    _scores = [
      for (final s in _scores)
        if (!set.contains(s.id)) s,
    ];
    _changed();
  }

  /// Brings score [id] back from the Trash (an edit, so it wins over the
  /// deletion on other devices).
  /// An item brings back its parent; a score brings back the items
  /// deleted with it.
  void recover(int id) {
    final t = _trash.where((t) => t.score.id == id).firstOrNull;
    if (t == null) return;
    final s = t.score;
    final back = [
      for (final x in _trash)
        if (x == t ||
            (s.isItem && x.score.uid == s.parent) ||
            (x.score.isItem &&
                x.score.parent == s.uid &&
                x.deletedAt == t.deletedAt))
          x,
    ];
    _trash.removeWhere(back.contains);
    final now = DateTime.now();
    _scores = [
      ..._scores,
      for (final x in back)
        Library._edited(x.score).stamped([ScoreSection.details], now),
    ];
    _changed();
  }

  /// Erases the trashed scores and their files for good.
  void emptyTrash() {
    final gone = [..._trash];
    _trash.clear();
    _setlists = [
      for (final l in _setlists)
        l.copyWith(
          scoreIds: [
            for (final id in l.scoreIds)
              if (!gone.any((t) => t.score.id == id)) id,
          ],
        ),
    ];
    for (final t in gone) {
      _erase(t);
    }
    _changed();
  }

  /// Erases scores trashed more than [Library.keepDays] ago, and forgets
  /// tombstones older than [Library.keepTombstoneDays].
  void purgeExpired() {
    final now = DateTime.now();
    final cutoff = now.subtract(const Duration(days: Library.keepDays));
    final old = _trash.where((t) => t.deletedAt.isBefore(cutoff)).toList();
    final stoneCutoff = now.subtract(
      const Duration(days: Library.keepTombstoneDays),
    );
    final stones = _goneScores.length + _goneSetlists.length;
    _goneScores.removeWhere((_, at) => at.isBefore(stoneCutoff));
    _goneSetlists.removeWhere((_, at) => at.isBefore(stoneCutoff));
    final forgot = stones != _goneScores.length + _goneSetlists.length;
    if (old.isEmpty && !forgot) return;
    _trash.removeWhere(old.contains);
    for (final t in old) {
      _erase(t);
    }
    _changed();
  }

  void _erase(TrashedScore t) {
    _goneScores[t.score.uid] = t.deletedAt;
    _deleteFiles(t.score);
  }

  void _deleteFiles(Score s) {
    if (!AppStorage.persistent) return;
    final f = s.file;
    if (f != null && !f.startsWith('asset:')) {
      final file = AppStorage.file(f);
      if (file.existsSync()) file.deleteSync();
    }
    for (final doc in ['marks/${s.id}', 'ink/${s.id}', 'score/${s.id}']) {
      AppStorage.remove(doc);
    }
  }
}
