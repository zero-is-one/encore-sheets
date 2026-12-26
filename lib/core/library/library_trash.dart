part of 'library.dart';

extension TrashedScoreDays on TrashedScore {
  /// When its [Library.keepDays] in this device's Trash began: when sync
  /// brought the deletion here, if that was later.
  DateTime get keptSince => _laterOf(deletedAt, arrivedAt);
}

DateTime _laterOf(DateTime at, DateTime? other) =>
    other != null && other.isAfter(at) ? other : at;

/// Whether [at] was read off a clock that was behind (a flat battery): it's
/// before one of [own], the dates of the item itself. A date still to come
/// says nothing.
bool datedTooEarly(DateTime at, List<DateTime?> own, DateTime now) =>
    own.any((d) => d != null && d.isAfter(at) && !d.isAfter(now));

/// The date of a recovery made now of what was deleted at [deletedAt]:
/// after that, also when another device's clock is ahead.
DateTime _recoveredNow(DateTime deletedAt) =>
    _laterOf(DateTime.now(), deletedAt.add(const Duration(milliseconds: 1)));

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
        moved.add((score: score, deletedAt: now, arrivedAt: null));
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

  /// Brings score [id] back from the Trash, dated so it wins over the
  /// deletion on other devices ([ScoreSection.display]). It's no edit: what
  /// was edited elsewhere since is still the newer.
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
    final scores = [..._scores];
    for (final x in back) {
      scores.insert(_placeAmong(scores, x.score), _outOfTrash(x));
    }
    _scores = scores;
    fillWaitingSlots();
    _changed();
  }

  /// Where recovered [s] goes in [scores] (most recently opened first): a
  /// score never opened counts from when it was added.
  static int _placeAmong(List<Score> scores, Score s) {
    final at = s.openedAt ?? s.addedAt;
    if (at == null) return scores.length;
    bool before(DateTime? other) => other == null || other.isBefore(at);
    var i = scores.indexWhere((x) => x.openedAt != null && before(x.openedAt));
    if (i < 0) i = scores.length;
    // Then ahead of the never opened ones just before, if added earlier.
    while (i > 0 &&
        scores[i - 1].openedAt == null &&
        before(scores[i - 1].addedAt)) {
      i--;
    }
    return i;
  }

  /// [t]'s score as recovered now, out of the libraries that are gone (not
  /// those still to come).
  Score _outOfTrash(TrashedScore t) {
    final s = t.score;
    final there = [
      for (final uid in s.libraries)
        if (libraryByUid(uid) != null || _toCome(uid)) uid,
    ];
    return s.copyWith(libraries: there).stamped([
      ScoreSection.display,
      if (there.length != s.libraries.length) ScoreSection.groups,
    ], _recoveredNow(t.deletedAt));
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
      _setlistTrash[i] = (
        setlist: without(t.setlist),
        deletedAt: t.deletedAt,
        arrivedAt: t.arrivedAt,
      );
      _changes.reconcile = true;
    }
  }

  /// The library came back from an older copy: what's in its Trash gets all
  /// of [Library.keepDays] there, however long ago it was deleted.
  void _restartTrash() {
    if (_trash.isEmpty && _setlistTrash.isEmpty) return;
    final now = DateTime.now();
    for (final (i, t) in _trash.indexed.toList()) {
      _trash[i] = (score: t.score, deletedAt: t.deletedAt, arrivedAt: now);
    }
    for (final (i, t) in _setlistTrash.indexed.toList()) {
      _setlistTrash[i] = (
        setlist: t.setlist,
        deletedAt: t.deletedAt,
        arrivedAt: now,
      );
    }
    _changed();
  }

  /// Erases what's been in the Trash over [Library.keepDays], and forgets
  /// tombstones older than [Library.keepTombstoneDays]. Setlists lose the
  /// erased scores, and any erased before that still had a place in one.
  /// What was deleted while the clock was behind gets its days from now.
  void purgeExpired() {
    final now = DateTime.now();
    final cutoff = now.subtract(const Duration(days: Library.keepDays));
    final redated = _redate(cutoff, now);
    final old = _trash.where((t) => t.keptSince.isBefore(cutoff)).toList();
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
    if (old.isEmpty && !oldLists && !forgot && !listed && !redated) return;
    if (listed) _leaveSetlists(gone);
    for (final t in old) {
      _erase(t);
    }
    _changed();
  }

  /// Gives what [purgeExpired] would erase going by a wrong date its days
  /// from [now]. Returns whether there was any.
  bool _redate(DateTime cutoff, DateTime now) {
    var any = false;
    for (final (i, t) in _trash.indexed.toList()) {
      final own = [t.score.addedAt, t.score.updatedAt];
      if (!t.keptSince.isBefore(cutoff)) continue;
      if (!datedTooEarly(t.keptSince, own, now)) continue;
      _trash[i] = (score: t.score, deletedAt: t.deletedAt, arrivedAt: now);
      any = true;
    }
    for (final (i, t) in _setlistTrash.indexed.toList()) {
      final own = [t.setlist.addedAt, t.setlist.updatedAt];
      if (!t.keptSince.isBefore(cutoff)) continue;
      if (!datedTooEarly(t.keptSince, own, now)) continue;
      _setlistTrash[i] = (
        setlist: t.setlist,
        deletedAt: t.deletedAt,
        arrivedAt: now,
      );
      any = true;
    }
    return any;
  }

  void _erase(TrashedScore t) {
    _nextId = null;
    final id = t.score.id;
    if (id > _lastErasedId || _heldIds.contains(id)) {
      _saveIds(id, [..._heldIds.where((x) => x != id)]);
    }
    _goneScores[t.score.uid] = t.deletedAt;
    _Files.invalidate(t.score.file);
    EarlierVersions.shared.removeFor(t.score.uid);
    PdfSources.shared.remove(t.score.uid);
    unawaited(DraftFolder.pagesOf(t.score.uid).clear());
    _eraseFiles(t.score);
  }

  static const _idsDoc = 'score_ids';

  /// The highest id an erased score had, or sync held.
  static int get _lastErasedId =>
      AppStorage.read(_idsDoc)?['erased'] as int? ?? 0;

  /// Ids sync took for new scores it hasn't finished saving
  /// ([LibrarySync.holdScoreIds]).
  static List<int> get _heldIds => [
    ...?(AppStorage.read(_idsDoc)?['held'] as List?)?.cast<int>(),
  ];

  static void _saveIds(int id, List<int> held, {int? ahead}) =>
      AppStorage.write(_idsDoc, {
        'erased': math.max(id, _lastErasedId),
        if (held.isNotEmpty) 'held': held,
        'ahead': ?ahead ?? _idsAhead,
      });

  /// The last of the ids an import held ([holdIdsAhead]).
  static int? get _idsAhead => AppStorage.read(_idsDoc)?['ahead'] as int?;

  /// How many songs an import from another app adds between two calls of
  /// [holdIdsAhead].
  static const songsAtOnce = 10;

  /// Saves what an import has added so far, and holds the ids of its next
  /// [songsAtOnce] songs (each may take a book's and its own): their
  /// markings may be saved before the scores, and if the app closes in
  /// between no other score gets an id with them.
  Future<void> holdIdsAhead() async {
    if (!AppStorage.persistent) return;
    _saveIds(0, _heldIds, ahead: nextScoreId + 2 * songsAtOnce);
    await AppStorage.flush();
  }

  /// The import is done: what it added is saved.
  Future<void> releaseIdsAhead() async {
    await AppStorage.flush();
    if (isReplaced || _idsAhead == null || SaveTrouble.shared.unsaved) return;
    AppStorage.write(_idsDoc, {...?AppStorage.read(_idsDoc)}..remove('ahead'));
  }

  /// The ids an import held when the app was closed aren't used again.
  static void _spendIdsAhead() {
    final ahead = _idsAhead;
    if (ahead == null) return;
    AppStorage.write(
      _idsDoc,
      {...?AppStorage.read(_idsDoc), 'erased': math.max(ahead, _lastErasedId)}
        ..remove('ahead'),
    );
  }
}
