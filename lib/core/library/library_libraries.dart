part of 'library.dart';

/// Libraries: separate collections (one per band, say). A score can be in
/// several; a setlist, with its folder, in one. Choosing a library limits
/// the menus, search and recents to it, and new imports and setlists go
/// into it. All Libraries ('') shows everything. Deleting a library keeps
/// its scores and setlists.
///
/// There is always at least one library. While there is only one ("My
/// library" to start with) it holds everything: the menus show every score
/// and setlist, and new ones go into it. Making a second library first puts
/// every score and setlist that's in none into that one, so it keeps them.
extension LibraryLibraries on Library {
  /// Every library, in the order they were made.
  List<MusicLibrary> get libraries => List.unmodifiable(_libraries);

  /// There is only one library, which shows everything.
  bool get hasOneLibrary => _libraries.length < 2;

  /// Uid of the library the menus show ('' for All Libraries, and while
  /// [hasOneLibrary]).
  String get current => hasOneLibrary ? '' : _current;

  /// The library the menus show (null for All Libraries, and while
  /// [hasOneLibrary]).
  MusicLibrary? get currentLibrary => libraryByUid(current);

  /// Where new scores and setlists go: the current library, or the only
  /// one.
  String get _home => hasOneLibrary ? _libraries.first.uid : _current;

  MusicLibrary? libraryByUid(String uid) =>
      _libraries.where((l) => l.uid == uid).firstOrNull;

  /// [s] shows in library [uid]: it's in it, or [uid] is the first and none
  /// of its own is here yet (sync brings those later). That's only where it
  /// shows, never where it is: no other device hears of it.
  bool showsIn(Score s, String uid) =>
      s.libraries.contains(uid) ||
      _libraries.first.uid == uid &&
          _unplaced(s) &&
          !_libraries.any((l) => s.libraries.contains(l.uid));

  /// Setlist [l] shows in library [uid], as [showsIn].
  bool setlistShowsIn(Setlist l, String uid) =>
      l.library == uid || l.library.isNotEmpty && _homeOf(l) == uid;

  /// Sync has yet to bring a library of [s], or to say which it's in. (An
  /// older version of the app may send a score without: that part is then as
  /// old as can be.)
  bool _unplaced(Score s) => s.libraries.isEmpty
      ? s.edited[ScoreSection.groups]?.millisecondsSinceEpoch == 0
      : s.libraries.any(_toCome);

  /// Library [uid] isn't here, though it wasn't deleted.
  bool _toCome(String uid) =>
      uid.isNotEmpty &&
      !_goneLibraries.containsKey(uid) &&
      libraryByUid(uid) == null;

  /// [s] shows in the current library.
  bool inCurrent(Score s) => current.isEmpty || showsIn(s, current);

  /// The score to open the app on: the last opened whose PDF is here, in
  /// the current library first. With none here, the last opened.
  Score? get resumeScore {
    final order = _resumeOrder;
    return order.where((s) => !Library.isMissing(s)).firstOrNull ??
        order.firstOrNull;
  }

  /// Without constructing and sorting the entire visible menu.
  Iterable<Score> get _resumeOrder sync* {
    final here = current;
    if (here.isNotEmpty) {
      for (final id in _recents[here] ?? const <int>[]) {
        final score = _live(id);
        if (score != null && showsIn(score, here)) yield score;
      }
      for (final score in _scores) {
        if (showsIn(score, here)) yield score;
      }
    }
    yield* _scores;
  }

  /// The current library's scores, most recently opened (in it) first.
  List<Score> get visibleScores {
    final here = current;
    if (here.isEmpty) return scores;
    final mine = [
      for (final s in _scores)
        if (showsIn(s, here)) s,
    ];
    final order = {
      for (final (i, id) in (_recents[here] ?? const <int>[]).indexed) id: i,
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
      if (current.isEmpty || setlistShowsIn(l, current)) l,
  ];

  /// Shows library [uid] ('' for All Libraries) from now on. Does nothing
  /// while [hasOneLibrary].
  void switchLibrary(String uid) {
    final next = libraryByUid(uid) == null ? '' : uid;
    if (hasOneLibrary || next == _current) return;
    _current = next;
    _changed(reconcile: false);
  }

  /// Makes a library called [name] and switches to it. Returns it. When
  /// it's the second, the first gets every score and setlist that's in no
  /// library, so it keeps what it showed.
  MusicLibrary addLibrary(String name) {
    final now = DateTime.now();
    if (hasOneLibrary) _adoptLoose(_libraries.first.uid, now);
    final l = MusicLibrary(uid: newUid(), name: name.trim(), updatedAt: now);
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

  /// Puts every score and setlist that's in no library into [uid], also
  /// those in one that doesn't exist any more; not those whose own is still
  /// to come.
  void _adoptLoose(String uid, DateTime now) {
    final known = {for (final l in _libraries) l.uid};
    _scores = [
      for (final s in _scores)
        !s.libraries.any(known.contains) && !_unplaced(s)
            ? s.copyWith(libraries: [uid], updatedAt: now).stamped(const [
                ScoreSection.groups,
              ], now)
            : s,
    ];
    _setlists = [
      for (final l in _setlists)
        !known.contains(l.library) && !_toCome(l.library)
            ? l.copyWith(library: uid, updatedAt: now)
            : l,
    ];
  }

  /// Deletes library [uid]. Its scores and setlists stay (in All
  /// Libraries and their other libraries). The last library can't be
  /// deleted.
  void deleteLibrary(String uid) {
    if (hasOneLibrary || libraryByUid(uid) == null) return;
    _goneLibraries[uid] = DateTime.now();
    _forgetLibrary(uid);
    final now = DateTime.now();
    _scores = [
      for (final s in _scores)
        s.libraries.contains(uid)
            ? s
                  .copyWith(
                    libraries: [...s.libraries]..remove(uid),
                    updatedAt: now,
                  )
                  .stamped(const [ScoreSection.groups], now)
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
    // Another device may delete this side's last library.
    if (_libraries.isEmpty) {
      _libraries = [MusicLibrary.starter];
      _goneLibraries.remove(MusicLibrary.starterUid);
    }
    _recents.remove(uid);
    if (_current == uid || hasOneLibrary) _current = '';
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
    final old = setlistById(id);
    if (old == null || old.library == uid) return;
    _keepFolderOf(old);
    final folder = _spelledIn(uid, old.folder);
    _setlists = [
      for (final l in _setlists)
        l.id == id
            ? l.copyWith(
                library: uid,
                folder: folder,
                updatedAt: DateTime.now(),
              )
            : l,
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
