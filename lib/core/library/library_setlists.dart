part of 'library.dart';

/// Adding, changing and playing setlists.
extension LibrarySetlists on Library {
  /// Adds [l], or replaces the setlist with its id. A setlist without an
  /// id ('new') gets one.
  Setlist saveSetlist(Setlist l) {
    final saved = l.id == 'new' || l.id.isEmpty
        ? l.copyWith(id: 'set${DateTime.now().microsecondsSinceEpoch}')
        : l;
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
}
