part of 'library.dart';

/// What sync reads and changes. These keep the times they're given (a
/// synced change isn't a new edit) and don't save or notify: call
/// [syncApplied] once done.
extension LibrarySync on Library {
  /// The score with [uid], in the library or the Trash.
  Score? scoreByUid(String uid) =>
      _scores.where((s) => s.uid == uid).firstOrNull ??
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

  /// Moves score [uid] to the Trash, as deleted [at].
  void trashSyncedScore(String uid, DateTime at) {
    final s = _scores.where((x) => x.uid == uid).firstOrNull;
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

  /// Sets updatedAt to [at] on the scores and setlists with these uids
  /// (edits found by sync, such as changed marks).
  void markEdited(Iterable<String> uids, DateTime at) {
    final set = uids.toSet();
    if (set.isEmpty) return;
    _scores = [
      for (final s in _scores)
        set.contains(s.uid) ? s.copyWith(updatedAt: at) : s,
    ];
    _setlists = [
      for (final l in _setlists)
        set.contains(l.uid) ? l.copyWith(updatedAt: at) : l,
    ];
  }

  /// Saves and notifies after sync changed the library.
  void syncApplied() => _changed();
}
