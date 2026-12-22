part of 'library.dart';

/// Setlist folders. A setlist says which folder it's in ([Setlist.folder],
/// a path); its library keeps the folders and the order the user gave them
/// ([MusicLibrary.folders]). Everything here works on what the Setlists
/// list shows: the current library, or every one in All Libraries.
extension LibraryFolders on Library {
  List<MusicLibrary> get _shownLibraries => [
    for (final l in _libraries)
      if (current.isEmpty || l.uid == current) l,
  ];

  /// The folders and setlists shown, in their folders.
  SetlistFolder get folderTree => setlistTree(
    visibleSetlists,
    kept: {for (final l in _shownLibraries) ...l.folders.kept},
  );

  /// Where the user put each folder and setlist among its neighbors
  /// ([SetlistFolders.places]).
  Map<String, double> get folderPlaces {
    final all = <String, double>{};
    for (final l in _shownLibraries) {
      for (final e in l.folders.places.entries) {
        all.putIfAbsent(e.key, () => e.value);
      }
    }
    return all;
  }

  /// The folder shown that [path] names, whatever its capitals; null if
  /// there is none.
  String? _folderLike(String path) {
    final wanted = path.toLowerCase();
    String? search(SetlistFolder f) {
      if (f.path.toLowerCase() == wanted) return f.path;
      for (final c in f.children.whereType<SetlistFolder>()) {
        if (search(c) case final found?) return found;
      }
      return null;
    }

    return search(folderTree);
  }

  /// [path] with each name spelled as a folder shown already has it, so
  /// typing it in other capitals doesn't make a second folder.
  String spelledFolder(String path) {
    final tree = folderTree;
    var out = '';
    for (final name in folderParts(path)) {
      final next = folderIn(out, name);
      out = tree.find(next)?.path ?? _folderLike(next) ?? next;
    }
    return out;
  }

  /// [path] with each name spelled as library [uid] has it already.
  String _spelledIn(String uid, String path) {
    final tree = setlistTree([
      for (final l in _setlists)
        if (_homeOf(l) == uid) l,
    ], kept: libraryByUid(uid)?.folders.kept ?? const {});
    var out = '';
    for (final name in folderParts(path)) {
      final next = folderIn(out, name);
      final there = [
        for (final f in tree.find(out)?.children ?? const <SetlistNode>[])
          if (f is SetlistFolder && f.path.toLowerCase() == next.toLowerCase())
            f.path,
      ];
      out = there.contains(next) ? next : there.firstOrNull ?? next;
    }
    return out;
  }

  /// Makes a folder called [name] in folder [parent] ('' for the top
  /// level), after the folders there. Returns its path, or null if the
  /// name is blank or taken.
  String? addSetlistFolder(String parent, String name) {
    final clean = cleanFolderName(name);
    final path = folderIn(parent, clean);
    if (clean.isEmpty || _folderLike(path) != null) return null;
    final siblings = folderTree.find(parent)?.children ?? const [];
    final places = folderPlaces;
    // Between the last folder and what follows it, where it's arranged.
    final after = [
      for (final n in siblings)
        if (n is SetlistFolder) ?places[n.key],
    ].fold<double?>(null, (a, b) => a == null ? b : math.max(a, b));
    final next = [
      for (final n in siblings)
        if (places[n.key] case final p? when after == null || p > after) p,
    ].fold<double?>(null, (a, b) => a == null ? b : math.min(a, b));
    final place = switch ((after, next)) {
      (final a?, final n?) => (a + n) / 2,
      (final a?, null) => a + 1,
      (null, final n?) => n - 1,
      (null, null) => null,
    };
    _editFolders(_folderHome(parent), (kept, places) {
      kept.add(path);
      if (place != null) places[SetlistNode.folderKey(path)] = place;
    });
    _changed();
    return path;
  }

  /// Calls folder [path] [name]. False if a folder beside it has that
  /// name.
  bool renameSetlistFolder(String path, String name) {
    final clean = cleanFolderName(name);
    if (clean.isEmpty) return false;
    return _moveFolder(path, folderIn(folderParent(path), clean));
  }

  /// Moves folder [path], with what's in it, into folder [into] ('' for
  /// the top level). False if [into] is inside it, or has a folder of that
  /// name already. [order] is the keys ([SetlistNode.key]) then in
  /// [into], as the user wants them; null puts it last.
  bool moveSetlistFolder(String path, String into, {List<String>? order}) {
    if (folderHolds(path, into)) return false;
    final to = folderIn(into, folderName(path));
    if (!_moveFolder(path, to, notify: false)) return false;
    if (order != null) {
      _arrange(order);
    } else if (to != path) {
      _forgetPlace(SetlistNode.folderKey(to));
    }
    _changed();
    return true;
  }

  /// Moves setlist [id] into folder [into] ('' for none). [order] as in
  /// [moveSetlistFolder].
  void moveSetlistTo(String id, String into, {List<String>? order}) {
    final l = setlistById(id);
    if (l == null) return;
    final from = cleanFolder(l.folder);
    if (from != into) {
      _refile({id: into});
      _forgetPlace(SetlistNode.setlistKey(l.uid));
    }
    if (order != null) _arrange(order);
    _changed();
  }

  /// Takes folder [path] away: what's in it moves up to the folder it was
  /// in. Returns what puts it all back (for Undo).
  VoidCallback deleteSetlistFolder(String path) {
    final folders = {for (final l in _shownLibraries) l.uid: l.folders};
    final parent = folderParent(path);
    final moves = {
      for (final l in visibleSetlists)
        if (cleanFolder(l.folder) case final f when folderHolds(path, f))
          l.id: folderMoved(f, path, parent),
    };
    final before = {for (final id in moves.keys) id: setlistById(id)!.folder};
    final top = folderTree.find(path)?.children ?? const [];
    _refile(moves, keep: false);
    _moveKept(path, parent);
    // Those that moved up go after the ones already there.
    for (final n in top) {
      _forgetPlace(switch (n) {
        SetlistLeaf() => n.key,
        SetlistFolder() => SetlistNode.folderKey(folderIn(parent, n.name)),
      });
    }
    _changed();
    final after = {for (final l in _shownLibraries) l.uid: l.folders};
    // Only what this changed goes back: what was done since stays.
    return () {
      _refile({
        for (final MapEntry(key: id, value: folder) in before.entries)
          if (setlistById(id)?.folder == moves[id]) id: folder,
      }, keep: false);
      for (final MapEntry(key: uid, value: old) in folders.entries) {
        final left = after[uid];
        if (left == null || libraryByUid(uid) == null) continue;
        _editFolders(uid, (kept, places) {
          kept
            ..removeAll(left.kept.difference(old.kept))
            ..addAll(old.kept.difference(left.kept));
          for (final key in {...old.places.keys, ...left.places.keys}) {
            final was = old.places[key];
            if (was == left.places[key]) continue;
            if (places[key] != left.places[key]) continue;
            was == null ? places.remove(key) : places[key] = was;
          }
        });
      }
      _changed();
    };
  }

  bool _moveFolder(String from, String to, {bool notify = true}) {
    if (from == to) return true;
    // Its own name in other capitals isn't taken.
    if (from.toLowerCase() != to.toLowerCase() && _folderLike(to) != null) {
      return false;
    }
    _refile({
      for (final l in visibleSetlists)
        if (cleanFolder(l.folder) case final f when folderHolds(from, f))
          l.id: folderMoved(f, from, to),
    }, keep: false);
    _moveTrashed(from, to);
    _moveKept(from, to);
    // The folder it left, and it, stay even when empty.
    _editFolders(_folderHome(to), (kept, _) {
      kept.addAll([to, if (folderParent(from).isNotEmpty) folderParent(from)]);
    });
    if (notify) _changed();
    return true;
  }

  /// Puts each setlist (by id) in its new folder. The folders they leave
  /// stay ([keep]), though nothing may be left in them.
  void _refile(Map<String, String> folders, {bool keep = true}) {
    if (folders.isEmpty) return;
    if (keep) {
      for (final id in folders.keys) {
        _keepFolderOf(setlistById(id));
      }
    }
    final now = DateTime.now();
    _setlists = [
      for (final l in _setlists)
        if (folders[l.id] case final to? when to != l.folder)
          l.copyWith(folder: to, updatedAt: now)
        else
          l,
    ];
  }

  /// [l]'s folder stays once [l] leaves it or is deleted.
  void _keepFolderOf(Setlist? l) {
    if (l == null) return;
    final path = cleanFolder(l.folder);
    final home = _homeOf(l);
    if (path.isEmpty || libraryByUid(home)!.folders.kept.contains(path)) {
      return;
    }
    _editFolders(home, (kept, _) => kept.add(path));
  }

  /// The folders and places kept under [from], now under [to].
  void _moveKept(String from, String to) {
    final root = SetlistNode.folderKey('');
    for (final l in _shownLibraries) {
      final held =
          l.folders.kept.any((p) => folderHolds(from, p)) ||
          l.folders.places.keys.any(
            (k) =>
                k.startsWith(root) &&
                folderHolds(from, k.substring(root.length)),
          );
      if (!held) continue;
      _editFolders(l.uid, (kept, places) {
        final moved = {for (final p in kept) folderMoved(p, from, to)}
          ..remove('');
        kept
          ..clear()
          ..addAll(moved);
        for (final e in [...places.entries]) {
          if (!e.key.startsWith(root)) continue;
          final path = e.key.substring(root.length);
          if (!folderHolds(from, path)) continue;
          places.remove(e.key);
          // Taken up into its parent, the folder itself is gone.
          if (path == from && !_renames(from, to)) continue;
          places[SetlistNode.folderKey(folderMoved(path, from, to))] = e.value;
        }
      });
    }
  }

  /// [to] is [from] somewhere else, not the folder it was in (a deletion).
  static bool _renames(String from, String to) => to != folderParent(from);

  /// Numbers [keys] in order, each in the library it belongs to.
  void _arrange(List<String> keys) {
    final homes = {
      for (final l in visibleSetlists)
        SetlistNode.setlistKey(l.uid): _homeOf(l),
    };
    final root = SetlistNode.folderKey('');
    final byLibrary = <String, Map<String, double>>{};
    for (final (i, key) in keys.indexed) {
      final home =
          homes[key] ??
          _folderHome(key.startsWith(root) ? key.substring(root.length) : '');
      (byLibrary[home] ??= {})[key] = i.toDouble();
    }
    for (final l in _shownLibraries) {
      final mine = byLibrary[l.uid] ?? const {};
      if (mine.isEmpty && !keys.any(l.folders.places.containsKey)) continue;
      _editFolders(l.uid, (_, places) {
        keys.forEach(places.remove);
        places.addAll(mine);
      });
    }
  }

  void _forgetPlace(String key) {
    for (final l in _shownLibraries) {
      if (!l.folders.places.containsKey(key)) continue;
      _editFolders(l.uid, (_, places) => places.remove(key));
    }
  }

  /// The library that keeps [l]'s place: its own, or the first for a
  /// setlist in none.
  String _homeOf(Setlist l) =>
      libraryByUid(l.library)?.uid ?? _libraries.first.uid;

  /// The library that keeps folder [path]: the current one, or in All
  /// Libraries one that has it already.
  String _folderHome(String path) {
    final shown = _shownLibraries;
    if (shown.length == 1 || path.isEmpty) return shown.first.uid;
    for (final l in shown) {
      if (l.folders.kept.any((p) => folderHolds(path, p))) return l.uid;
    }
    for (final l in visibleSetlists) {
      if (folderHolds(path, cleanFolder(l.folder))) return _homeOf(l);
    }
    return shown.first.uid;
  }

  /// Changes what library [uid] keeps of its folders, dated now. Doesn't
  /// save. Places of setlists deleted since go too.
  void _editFolders(
    String uid,
    void Function(Set<String> kept, Map<String, double> places) change,
  ) {
    _libraries = [
      for (final l in _libraries)
        if (l.uid != uid)
          l
        else
          () {
            final kept = {...l.folders.kept};
            final places = {...l.folders.places};
            change(kept, places);
            _goneSetlists.keys
                .map(SetlistNode.setlistKey)
                .forEach(places.remove);
            return l.copyWith(
              folders: SetlistFolders(
                kept: kept,
                places: places,
                updatedAt: DateTime.now(),
              ),
            );
          }(),
    ];
  }
}
