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
    for (final id in set) {
      Library.documentChanged?.call(id);
    }
    final moved = <TrashedScore>[];
    final kept = <Score>[];
    for (final score in _scores) {
      if (set.contains(score.id)) {
        moved.add((score: score, deletedAt: now));
      } else {
        kept.add(score);
      }
    }
    _trash.insertAll(0, moved);
    for (final t in moved.reversed) {
      _changes.scores.remove(t.score.id);
      _changes.front.remove(t.score.id);
      _changes.trash[t.score.id] = t;
    }
    _ix.reset();
    _ordered = kept;
    _changed(reconcile: false);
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
    for (final t in back) {
      Library.documentChanged?.call(t.score.id);
    }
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
    final removed = {for (final t in gone) t.score.id};
    _trash.clear();
    _leaveSetlists(removed.contains);
    for (final t in gone) {
      _changes.trash.remove(t.score.id);
      _changes.erased[t.score.id] = t;
      _erase(t);
    }
    _changed(reconcile: false);
  }

  /// Takes the scores that are [gone] for good out of every setlist.
  void _leaveSetlists(bool Function(int id) gone) {
    _setlists = [
      for (final l in _setlists)
        if (l.scoreIds.any(gone))
          _changes.lists[l.id] = l.copyWith(
            scoreIds: [
              for (final id in l.scoreIds)
                if (!gone(id)) id,
            ],
          )
        else
          l,
    ];
  }

  /// Erases scores trashed more than [Library.keepDays] ago, and forgets
  /// tombstones older than [Library.keepTombstoneDays]. Setlists lose the
  /// erased scores, and any erased before that still had a place in one.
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
    _trash.removeWhere(old.contains);
    final here = {
      for (final s in _scores) s.id,
      for (final t in _trash) t.score.id,
    };
    bool gone(int id) => !here.contains(id);
    final listed = _setlists.any((l) => l.scoreIds.any(gone));
    if (old.isEmpty && !forgot && !listed) return;
    if (listed) _leaveSetlists(gone);
    for (final t in old) {
      _erase(t);
    }
    _changed();
  }

  void _erase(TrashedScore t) {
    _nextId = null;
    if (t.score.id > _lastErasedId) {
      AppStorage.write(_idsDoc, {'erased': t.score.id});
    }
    _goneScores[t.score.uid] = t.deletedAt;
    _Files.invalidate(t.score.file);
    EarlierVersions.shared.removeFor(t.score.uid);
    _deleteFiles(t.score);
  }

  static const _idsDoc = 'score_ids';

  /// The highest id an erased score had.
  static int get _lastErasedId =>
      AppStorage.read(_idsDoc)?['erased'] as int? ?? 0;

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
