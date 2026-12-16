part of 'library.dart';

/// What sync reads and changes. These keep the times they're given (a
/// synced change isn't a new edit) and don't save or notify: call
/// [syncApplied] once done.
extension LibrarySync on Library {
  /// The score with [uid], in the library or the Trash.
  Score? scoreByUid(String uid) =>
      _liveByUid(uid) ??
      _trash.where((t) => t.score.uid == uid).firstOrNull?.score;

  Setlist? setlistByUid(String uid) =>
      _setlists.where((l) => l.uid == uid).firstOrNull;

  /// Erased scores and deleted setlists: uid → when.
  Map<String, DateTime> get erasedScores => Map.unmodifiable(_goneScores);
  Map<String, DateTime> get deletedSetlists => Map.unmodifiable(_goneSetlists);

  /// Puts [s] in the library (by its local id): replacing it, bringing it
  /// back from the Trash, or adding it.
  void putSyncedScore(Score s) {
    _goneScores.remove(s.uid);
    final trashed = _trash.where((t) => t.score.id == s.id).firstOrNull;
    if (trashed != null) _trash.remove(trashed);
    if (_scores.any((x) => x.id == s.id)) {
      _scores = [for (final x in _scores) x.id == s.id ? s : x];
    } else {
      _scores = [s, ..._scores];
    }
  }

  /// [putSyncedScore] for each of [list] (distinct ids), in one pass over
  /// the library: as if put one after another.
  void putSyncedScores(List<Score> list) {
    if (list.isEmpty) return;
    final byId = {for (final s in list) s.id: s};
    for (final s in list) {
      _goneScores.remove(s.uid);
    }
    _trash.removeWhere((t) => byId.containsKey(t.score.id));
    final here = {for (final x in _scores) x.id};
    _scores = [
      // Each new one went in front of the one before.
      for (final s in list.reversed)
        if (!here.contains(s.id)) s,
      for (final x in _scores) byId[x.id] ?? x,
    ];
  }

  /// Moves score [uid] to the Trash, as deleted [at].
  void trashSyncedScore(String uid, DateTime at) {
    final s = _liveByUid(uid);
    if (s == null) return;
    _scores = [
      for (final x in _scores)
        if (x.uid != uid) x,
    ];
    _trash.insert(0, (score: s, deletedAt: at.toLocal()));
  }

  /// Puts [l] in the library by uid, keeping the local id of the one it
  /// replaces (a new one gets a new id).
  void putSyncedSetlist(Setlist l) {
    _goneSetlists.remove(l.uid);
    final old = setlistByUid(l.uid);
    if (old != null) {
      _setlists = [
        for (final x in _setlists)
          x.uid == l.uid ? l.copyWith(id: old.id, playedAt: old.playedAt) : x,
      ];
      return;
    }
    var id = 'set${DateTime.now().microsecondsSinceEpoch}';
    while (setlistById(id) != null) {
      id = '${id}x';
    }
    _setlists = [..._setlists, l.copyWith(id: id)];
  }

  /// Removes setlist [uid], as deleted [at].
  void deleteSyncedSetlist(String uid, DateTime at) {
    final l = setlistByUid(uid);
    _goneSetlists[uid] = at.toLocal();
    if (l == null) return;
    _setlists = [
      for (final x in _setlists)
        if (x.uid != uid) x,
    ];
    if (activeSetlistId == l.id) activeSetlistId = null;
  }

  /// Score [from] takes uid [to] (the same piece the other side knows by
  /// that uid). Items made from it follow.
  void renameScoreUid(String from, String to) {
    if (from == to) return;
    EarlierVersions.shared.renameUid(from, to);
    _scores = [
      for (final s in _scores)
        if (s.uid == from)
          s.copyWith(uid: to)
        else if (s.parent == from)
          s.copyWith(parent: to)
        else
          s,
    ];
    final t = _trash.indexWhere((x) => x.score.uid == from);
    if (t >= 0) {
      _trash[t] = (
        score: _trash[t].score.copyWith(uid: to),
        deletedAt: _trash[t].deletedAt,
      );
    }
  }

  /// Every live score's uid → local id.
  Map<String, int> get idsByUid => {for (final s in _scores) s.uid: s.id};

  /// Saves and notifies after sync changed the library, filling setlist
  /// slots whose scores have arrived.
  void syncApplied() {
    Library.invalidateFiles();
    Library.documentChanged?.call(null);
    fillWaitingSlots();
    _changed();
  }
}
