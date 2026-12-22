part of 'library.dart';

/// The Trash: deleting, recovering and erasing scores (setlists: see
/// [LibrarySetlistTrash]). Erasing leaves a tombstone so sync knows the
/// score was deleted.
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
  /// deleted with it. They leave libraries deleted meanwhile, and take the
  /// places setlists kept for them.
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
    _scores = [..._scores, for (final x in back) _outOfTrash(x.score, now)];
    fillWaitingSlots();
    _changed();
  }

  /// [s] as recovered at [now], out of the libraries that are gone.
  Score _outOfTrash(Score s, DateTime now) {
    final there = [
      for (final uid in s.libraries)
        if (libraryByUid(uid) != null) uid,
    ];
    return Library._edited(s.copyWith(libraries: there)).stamped([
      ScoreSection.details,
      if (there.length != s.libraries.length) ScoreSection.groups,
    ], now);
  }

  /// Erases the trashed scores, with their files, and setlists for good.
  void emptyTrash() {
    final gone = [..._trash];
    final removed = {for (final t in gone) t.score.id};
    _trash.clear();
    final lists = _eraseSetlists();
    _leaveSetlists(removed.contains);
    for (final t in gone) {
      _changes.trash.remove(t.score.id);
      _changes.erased[t.score.id] = t;
      _erase(t);
    }
    _changed(reconcile: lists);
  }

  /// Erases score [id] from the Trash for good, with its files, and the
  /// pieces of it deleted with it (they show its PDF). The rest of the
  /// Trash stays.
  void eraseFromTrash(int id) {
    final t = _trash.where((t) => t.score.id == id).firstOrNull;
    if (t == null) return;
    final uid = t.score.uid;
    final gone = [
      for (final x in _trash)
        if (x == t || (x.score.isItem && x.score.parent == uid)) x,
    ];
    final removed = {for (final x in gone) x.score.id};
    _trash.removeWhere(gone.contains);
    _leaveSetlists(removed.contains);
    for (final x in gone) {
      _changes.trash.remove(x.score.id);
      _changes.erased[x.score.id] = x;
      _erase(x);
    }
    _changed();
  }

  /// Takes the scores that are [gone] for good out of every setlist, the
  /// Trash's included. Its empty slots stay.
  void _leaveSetlists(bool Function(int id) gone) {
    Setlist without(Setlist l) => l.rearranged([
      for (final (slot, id) in l.scoreIds.indexed)
        if (!gone(id)) slot,
    ]);
    for (final l in _setlists) {
      if (!l.scoreIds.any(gone)) continue;
      // Left at an erased score: at the one after it.
      _movePlaces(
        l.id,
        (slot) => slot - l.scoreIds.take(slot).where(gone).length,
      );
    }
    _setlists = [
      for (final l in _setlists)
        if (l.scoreIds.any(gone)) _changes.lists[l.id] = without(l) else l,
    ];
    for (final (i, t) in _setlistTrash.indexed.toList()) {
      if (!t.setlist.scoreIds.any(gone)) continue;
      _setlistTrash[i] = (setlist: without(t.setlist), deletedAt: t.deletedAt);
      _changes.reconcile = true;
    }
  }

  /// Erases what was trashed more than [Library.keepDays] ago, and forgets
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
    final oldLists = _eraseSetlists(cutoff);
    final here = {
      for (final s in _scores) s.id,
      for (final t in _trash) t.score.id,
    };
    bool gone(int id) => !here.contains(id);
    final listed =
        _setlists.any((l) => l.scoreIds.any(gone)) ||
        _setlistTrash.any((t) => t.setlist.scoreIds.any(gone));
    if (old.isEmpty && !oldLists && !forgot && !listed) return;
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
    PdfSources.shared.remove(t.score.uid);
    _eraseFiles(t.score);
  }

  static const _idsDoc = 'score_ids';

  /// The highest id an erased score had.
  static int get _lastErasedId =>
      AppStorage.read(_idsDoc)?['erased'] as int? ?? 0;
}
