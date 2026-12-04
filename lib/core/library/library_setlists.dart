part of 'library.dart';

/// Adding, changing and playing setlists.
extension LibrarySetlists on Library {
  /// Adds [l], or replaces the setlist with its id. A setlist without an
  /// id ('new') gets one, and a new uid. Saving is an edit (updatedAt).
  Setlist saveSetlist(Setlist l) {
    final fresh = l.id == 'new' || l.id.isEmpty;
    // Editors may rebuild a setlist without its uid: keep the saved one.
    final uid = fresh
        ? newUid()
        : l.uid.isNotEmpty
        ? l.uid
        : setlistById(l.id)?.uid ?? newUid();
    var id = l.id;
    if (fresh) {
      // Unique even when the clock hasn't moved on (quick duplicates).
      id = 'set${DateTime.now().microsecondsSinceEpoch}';
      while (setlistById(id) != null) {
        id = '${id}x';
      }
    }
    // A new setlist goes into the current library; editors rebuild a
    // setlist without its library, so an edit keeps the saved one.
    final library = l.library.isNotEmpty
        ? l.library
        : fresh
        ? _home
        : setlistById(l.id)?.library ?? '';
    // Made now when new (a duplicate too); an edit keeps the saved date.
    final now = DateTime.now();
    final saved = l.copyWith(
      id: id,
      uid: uid,
      library: library,
      updatedAt: now,
      addedAt: fresh ? now : l.addedAt ?? setlistById(l.id)?.addedAt,
    );
    final i = _setlists.indexWhere((x) => x.id == saved.id);
    _setlists = [..._setlists];
    if (i < 0) {
      _setlists.add(saved);
    } else {
      _setlists[i] = saved;
    }
    _changed();
    return saved;
  }

  void deleteSetlist(String id) {
    if (setlistById(id) case final l?) _goneSetlists[l.uid] = DateTime.now();
    _setlists = [
      for (final l in _setlists)
        if (l.id != id) l,
    ];
    if (activeSetlistId == id) activeSetlistId = null;
    _changed();
  }

  Setlist duplicateSetlist(Setlist l) =>
      saveSetlist(l.copyWith(id: 'new', name: '${l.name} copy'));

  /// Adds [scoreIds] to the end of setlist [id], skipping ones already in it.
  void addToSetlist(String id, Iterable<int> scoreIds) {
    final l = setlistById(id);
    if (l == null) return;
    saveSetlist(
      l.copyWith(
        scoreIds: [
          ...l.scoreIds,
          for (final s in scoreIds)
            if (!l.scoreIds.contains(s)) s,
        ],
      ),
    );
  }

  void removeFromSetlist(String id, int scoreId) {
    final l = setlistById(id);
    if (l == null) return;
    saveSetlist(
      l.copyWith(
        scoreIds: [
          for (final s in l.scoreIds)
            if (s != scoreId) s,
        ],
      ),
    );
  }

  /// Playing setlist [id], at 1-based [position].
  void play(String id, int position) {
    activeSetlistId = id;
    activePosition = position;
    final l = setlistById(id);
    if (l != null && position == 1) {
      _setlists = [
        for (final x in _setlists)
          x.id == id ? x.copyWith(playedAt: DateTime.now()) : x,
      ];
    }
    _changed();
  }

  /// The reader moved on to a score outside any setlist: none is open.
  void closeSetlist() {
    if (activeSetlistId == null) return;
    activeSetlistId = null;
    _changed();
  }
}
