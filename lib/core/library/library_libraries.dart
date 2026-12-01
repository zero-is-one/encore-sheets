part of 'library.dart';

/// Libraries: separate collections (one per band, say). A score can be in
/// several; a setlist, with its folder, in one. Choosing a library limits
/// the menus, search and recents to it, and new imports and setlists go
/// into it. All Libraries ('') shows everything. Deleting a library keeps
/// its scores and setlists.
extension LibraryLibraries on Library {
  /// Every library, in the order they were made.
  List<MusicLibrary> get libraries => List.unmodifiable(_libraries);

  /// Uid of the library the menus show ('' for All Libraries).
  String get current => _current;

  /// The library the menus show (null for All Libraries).
  MusicLibrary? get currentLibrary => libraryByUid(_current);

  MusicLibrary? libraryByUid(String uid) =>
      _libraries.where((l) => l.uid == uid).firstOrNull;

  /// [s] shows in the current library.
  bool inCurrent(Score s) => _current.isEmpty || s.libraries.contains(_current);

  /// The current library's scores, most recently opened (in it) first.
  List<Score> get visibleScores {
    if (_current.isEmpty) return scores;
    final mine = [
      for (final s in _scores)
        if (s.libraries.contains(_current)) s,
    ];
    final order = {
      for (final (i, id) in (_recents[_current] ?? const <int>[]).indexed)
        id: i,
    };
    // Opened here first, by when; the rest keep the library-wide order.
    final opened = [
      for (final s in mine)
        if (order.containsKey(s.id)) s,
    ]..sort((a, b) => order[a.id]!.compareTo(order[b.id]!));
    return [
      ...opened,
      for (final s in mine)
        if (!order.containsKey(s.id)) s,
    ];
  }

  /// The current library's setlists (All Libraries: every one).
  List<Setlist> get visibleSetlists => [
    for (final l in _setlists)
      if (_current.isEmpty || l.library == _current) l,
  ];

  /// Shows library [uid] ('' for All Libraries) from now on.
  void switchLibrary(String uid) {
    final next = libraryByUid(uid) == null ? '' : uid;
    if (next == _current) return;
    _current = next;
    _changed();
  }

  /// Makes a library called [name] and switches to it. Returns it.
  MusicLibrary addLibrary(String name) {
    final l = MusicLibrary(
      uid: newUid(),
      name: name.trim(),
      updatedAt: DateTime.now(),
    );
    _libraries = [..._libraries, l];
    _current = l.uid;
    _changed();
    return l;
  }

  void renameLibrary(String uid, String name) {
    _libraries = [
      for (final l in _libraries)
        l.uid == uid
            ? l.copyWith(name: name.trim(), updatedAt: DateTime.now())
            : l,
    ];
    _changed();
  }

  /// Deletes library [uid]. Its scores and setlists stay (in All
  /// Libraries and their other libraries).
  void deleteLibrary(String uid) {
    if (libraryByUid(uid) == null) return;
    _goneLibraries[uid] = DateTime.now();
    _forgetLibrary(uid);
    final now = DateTime.now();
    _scores = [
      for (final s in _scores)
        s.libraries.contains(uid)
            ? s.copyWith(
                libraries: [...s.libraries]..remove(uid),
                updatedAt: now,
              )
            : s,
    ];
    _setlists = [
      for (final l in _setlists)
        l.library == uid ? l.copyWith(library: '', updatedAt: now) : l,
    ];
    _changed();
  }

  void _forgetLibrary(String uid) {
    _libraries = [
      for (final l in _libraries)
        if (l.uid != uid) l,
    ];
    _recents.remove(uid);
    if (_current == uid) _current = '';
  }

  /// Puts scores [ids] in library [uid] ([on]) or takes them out.
  void setScoresInLibrary(Iterable<int> ids, String uid, {required bool on}) {
    final set = ids.toSet();
    updateAll([
      for (final s in _scores)
        if (set.contains(s.id) && s.libraries.contains(uid) != on)
          s.copyWith(
            libraries: on
                ? [...s.libraries, uid]
                : ([...s.libraries]..remove(uid)),
          ),
    ]);
  }

  /// Moves setlist [id] (and so its folder's place) to library [uid].
  void moveSetlistToLibrary(String id, String uid) {
    _setlists = [
      for (final l in _setlists)
        l.id == id ? l.copyWith(library: uid, updatedAt: DateTime.now()) : l,
    ];
    _changed();
  }

  // ── Sync ──────────────────────────────────────────────────────────────

  /// Deleted libraries: uid → when.
  Map<String, DateTime> get deletedLibraries =>
      Map.unmodifiable(_goneLibraries);

  /// Adds or replaces [l] (by uid), as sync found it. Doesn't save.
  void putSyncedLibrary(MusicLibrary l) {
    _goneLibraries.remove(l.uid);
    final i = _libraries.indexWhere((x) => x.uid == l.uid);
    _libraries = [..._libraries];
    if (i < 0) {
      _libraries.add(l);
    } else {
      _libraries[i] = l;
    }
  }

  /// Removes library [uid], deleted [at] on another device. Its scores
  /// and setlists arrive with their own changes. Doesn't save.
  void deleteSyncedLibrary(String uid, DateTime at) {
    _goneLibraries[uid] = at.toLocal();
    _forgetLibrary(uid);
  }
}
