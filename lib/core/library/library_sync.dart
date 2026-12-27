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

  /// Scores and setlists erased from the Trash: uid → when.
  Map<String, DateTime> get erasedScores => Map.unmodifiable(_goneScores);
  Map<String, DateTime> get erasedSetlists => Map.unmodifiable(_goneSetlists);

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

  /// Puts [s] in place of its copy in the Trash, deleted when that was.
  void putInTrash(Score s) {
    final i = _trash.indexWhere((t) => t.score.id == s.id);
    if (i < 0) return;
    final t = _trash[i];
    _trash[i] = (score: s, deletedAt: t.deletedAt, arrivedAt: t.arrivedAt);
    _changes.reconcile = true;
  }

  /// Moves score [uid] to the Trash, as deleted [at]. Its days there start
  /// now.
  void trashSyncedScore(String uid, DateTime at) {
    final s = _liveByUid(uid);
    if (s == null) return;
    _scores = [
      for (final x in _scores)
        if (x.uid != uid) x,
    ];
    _trash.insert(0, (
      score: s,
      deletedAt: at.toLocal(),
      arrivedAt: DateTime.now(),
    ));
  }

  /// The scores in the Trash or erased (by uid) count as deleted at
  /// [dates]. The days they stay in the Trash don't change.
  void redateDeleted(Map<String, DateTime> dates) {
    if (dates.isEmpty) return;
    for (final (i, t) in _trash.indexed.toList()) {
      final at = dates[t.score.uid];
      if (at == null) continue;
      _trash[i] = (
        score: t.score,
        deletedAt: at.toLocal(),
        arrivedAt: _laterOf(t.deletedAt, t.arrivedAt),
      );
    }
    for (final MapEntry(key: uid, value: at) in dates.entries) {
      if (_goneScores.containsKey(uid)) _goneScores[uid] = at.toLocal();
    }
    _changed();
  }

  /// Puts [l] in the library by uid, keeping the local id of the one it
  /// replaces, or of the one it brings back from the Trash (a new one gets
  /// a new id). [recoveredAt]: see [LibrarySetlistTrash.recoveredSetlists].
  void putSyncedSetlist(Setlist l, {DateTime? recoveredAt}) {
    _goneSetlists.remove(l.uid);
    if (recoveredAt != null) _recoveredSetlists[l.uid] = recoveredAt.toLocal();
    final old = setlistByUid(l.uid);
    if (old != null) {
      final now = l.copyWith(id: old.id, playedAt: old.playedAt);
      _setlists = [for (final x in _setlists) x.uid == l.uid ? now : x];
      _keepLastPlace(old, now);
      return;
    }
    final t = _setlistTrash.where((t) => t.setlist.uid == l.uid).firstOrNull;
    if (t != null) {
      _setlistTrash.remove(t);
      final was = t.setlist;
      _setlists = [
        ..._setlists,
        l.copyWith(id: was.id, playedAt: was.playedAt),
      ];
      return;
    }
    var id = 'set${DateTime.now().microsecondsSinceEpoch}';
    while (_setlistIdTaken(id)) {
      id = '${id}x';
    }
    _setlists = [..._setlists, l.copyWith(id: id)];
  }

  /// Moves setlist [uid] to the Trash, as [trashSyncedScore].
  void trashSyncedSetlist(String uid, DateTime at) {
    final l = setlistByUid(uid);
    if (l == null) return;
    _toSetlistTrash([l], at.toLocal(), arrivedAt: DateTime.now());
  }

  /// Score [from] is now [to] in what the imports remember of the files they
  /// read (`ImportFingerprints`), which has uids in its keys too.
  static void _renameImported(String from, String to) {
    const doc = 'import-sources';
    final was = AppStorage.read(doc);
    if (was == null) return;
    bool names(String key) => key.endsWith(' $from');
    if (!was.containsValue(from) && !was.keys.any(names)) return;
    String renamed(String key) =>
        names(key) ? '${key.substring(0, key.length - from.length)}$to' : key;
    AppStorage.write(doc, {
      for (final MapEntry(:key, :value) in was.entries)
        renamed(key): value == from ? to : value,
    });
  }

  /// Score [from] takes uid [to] (the same piece the other side knows by
  /// that uid). Items made from it follow, and setlist slots waiting for it.
  void renameScoreUid(String from, String to) {
    if (from == to) return;
    EarlierVersions.shared.renameUid(from, to);
    PdfSources.shared.renameUid(from, to);
    ValueMerges.shared.renameUid(from, to);
    _renameImported(from, to);
    Setlist renamed(Setlist l) =>
        !l.waiting.containsValue(from) &&
            l.stickies.every((n) => n.place?.score != from)
        ? l
        : l.copyWith(
            stickies: [
              for (final n in l.stickies)
                if (n.place case final p? when p.score == from)
                  n.at((score: to, nth: p.nth))
                else
                  n,
            ],
            waiting: {
              for (final e in l.waiting.entries)
                e.key: e.value == from ? to : e.value,
            },
          );
    _setlists = [for (final l in _setlists) renamed(l)];
    for (final (i, t) in _setlistTrash.indexed.toList()) {
      _setlistTrash[i] = (
        setlist: renamed(t.setlist),
        deletedAt: t.deletedAt,
        arrivedAt: t.arrivedAt,
      );
    }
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
        arrivedAt: _trash[t].arrivedAt,
      );
    }
    for (final (i, x) in _trash.indexed.toList()) {
      if (x.score.parent != from) continue;
      _trash[i] = (
        score: x.score.copyWith(parent: to),
        deletedAt: x.deletedAt,
        arrivedAt: x.arrivedAt,
      );
    }
  }

  /// Ids for [count] new scores of a sync, saved before anything is written
  /// under them: if the app closes before the scores are saved, no other
  /// score gets an id with their markings. Those a sync left that way come
  /// first, without what it wrote.
  Future<List<int>> holdScoreIds(int count) async {
    if (count == 0) return [];
    final left = _heldLeft;
    for (final id in left.take(count)) {
      for (final kind in ['marks', 'ink', 'practice', 'pages']) {
        AppStorage.remove('$kind/$id');
      }
    }
    final held = [
      ...left,
      for (var i = left.length; i < count; i++) reserveScoreId(),
    ];
    LibraryTrash._saveIds(held.reduce(math.max), held);
    await AppStorage.flush();
    return held.take(count).toList();
  }

  /// The scores with the ids of [holdScoreIds] are saved.
  void releaseScoreIds() {
    if (LibraryTrash._heldIds.isNotEmpty) LibraryTrash._saveIds(0, _heldLeft);
  }

  /// The held ids no score has.
  List<int> get _heldLeft => [
    for (final id in LibraryTrash._heldIds)
      if (tryById(id) == null) id,
  ];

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
