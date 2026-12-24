part of 'library.dart';

/// A setlist in the Trash, when it was deleted, and when sync brought that
/// here (null: deleted on this device).
typedef TrashedSetlist = ({
  Setlist setlist,
  DateTime deletedAt,
  DateTime? arrivedAt,
});

extension TrashedSetlistDays on TrashedSetlist {
  /// See [TrashedScoreDays.keptSince].
  DateTime get keptSince => _laterOf(deletedAt, arrivedAt);
}

/// Setlists just deleted, each with its old index, and the setlist that
/// was playing then (see [LibrarySetlistTrash.restoreSetlists]).
typedef DeletedSetlists = ({List<(int, Setlist)> setlists, String? active});

/// Setlists in the Trash: deleted ones wait there as they were for
/// [Library.keepDays], like scores. Erasing one leaves a tombstone.
extension LibrarySetlistTrash on Library {
  /// Newest first.
  List<TrashedSetlist> get trashedSetlists => List.unmodifiable(_setlistTrash);

  bool isSetlistTrashed(String id) =>
      _setlistTrash.any((t) => t.setlist.id == id);

  /// A setlist has [id], the Trash's included.
  bool _setlistIdTaken(String id) =>
      setlistById(id) != null || isSetlistTrashed(id);

  /// Moves setlist [id] to the Trash.
  void deleteSetlist(String id) => deleteSetlists([id]);

  /// Moves the setlists [ids] to the Trash and returns what
  /// [restoreSetlists] needs to put them back where they were.
  DeletedSetlists deleteSetlists(Iterable<String> ids) {
    final set = ids.toSet();
    final active = activeSetlistId;
    final gone = [
      for (final (i, l) in _setlists.indexed)
        if (set.contains(l.id)) (i, l),
    ];
    if (gone.isNotEmpty) {
      for (final (_, l) in gone) {
        _keepFolderOf(l);
      }
      _toSetlistTrash([for (final (_, l) in gone) l], DateTime.now());
      _changed();
    }
    return (setlists: gone, active: active);
  }

  /// Moves [gone] from the library to the Trash, as deleted [at] (on
  /// another device, when sync brought it here at [arrivedAt]).
  void _toSetlistTrash(List<Setlist> gone, DateTime at, {DateTime? arrivedAt}) {
    final ids = {for (final l in gone) l.id};
    _setlists = [
      for (final l in _setlists)
        if (!ids.contains(l.id)) l,
    ];
    if (ids.contains(activeSetlistId)) activeSetlistId = null;
    _setlistTrash.insertAll(0, [
      for (final l in gone) (setlist: l, deletedAt: at, arrivedAt: arrivedAt),
    ]);
    _newestFirst(_setlistTrash);
  }

  /// Sorts [trash] newest first; those deleted together keep their order.
  static void _newestFirst(List<TrashedSetlist> trash) =>
      mergeSort(trash, compare: (a, b) => b.deletedAt.compareTo(a.deletedAt));

  /// Brings setlist [id] back from the Trash, complete. Scores of it that
  /// are in the Trash keep their places, as in any setlist; erased ones
  /// have left it.
  void recoverSetlist(String id) {
    if (_takeBack(id, _setlists.length)) _changed();
  }

  /// Puts back setlists removed by [deleteSetlists] (undo), each at its old
  /// place.
  void restoreSetlists(DeletedSetlists deleted) {
    var any = false;
    for (final (i, l) in deleted.setlists) {
      if (_takeBack(l.id, i)) any = true;
    }
    if (!any) return;
    final active = deleted.active;
    if (activeSetlistId == null && active != null) {
      if (setlistById(active) != null) activeSetlistId = active;
    }
    _changed();
  }

  /// When the setlists recovered from the Trash (or brought back by a sync)
  /// were, by uid: so they win over the deletion on other devices, though
  /// that's no edit. Only of those not edited since.
  Map<String, DateTime> get recoveredSetlists => {
    for (final l in _setlists)
      if (_recoveredSetlists[l.uid] case final at?
          when at.isAfter(l.updatedAt ?? DateTime(1970)))
        l.uid: at,
  };

  /// Moves setlist [id] from the Trash to [index] in the library, as
  /// recovered now. False if it isn't in the Trash. Doesn't save.
  bool _takeBack(String id, int index) {
    final t = _setlistTrash.where((t) => t.setlist.id == id).firstOrNull;
    if (t == null) return false;
    _setlistTrash.remove(t);
    _changes.reconcile = true;
    final l = t.setlist;
    _goneSetlists.remove(l.uid);
    final filed = libraryByUid(l.library) == null && !_toCome(l.library)
        ? l.copyWith(library: '')
        : l;
    final folder = _folderLeft(filed);
    if (folder != cleanFolder(l.folder)) {
      _forgetPlace(SetlistNode.setlistKey(l.uid));
    }
    _recoveredSetlists[l.uid] = _recoveredNow(t.deletedAt);
    final moved = filed.library != l.library || folder != cleanFolder(l.folder);
    // Scores it was waiting for may have arrived since.
    final back = _filled(
      filed.copyWith(folder: folder, updatedAt: moved ? DateTime.now() : null),
    );
    _setlists = [..._setlists]..insert(index.clamp(0, _setlists.length), back);
    return true;
  }

  /// What's left of [l]'s folder: itself, else the nearest one above it
  /// ('' when none is).
  String _folderLeft(Setlist l) {
    final home = _homeOf(l);
    final there = {
      ...?libraryByUid(home)?.folders.kept,
      for (final x in _setlists)
        if (_homeOf(x) == home) cleanFolder(x.folder),
    };
    var path = cleanFolder(l.folder);
    while (path.isNotEmpty && !there.any((f) => folderHolds(path, f))) {
      path = folderParent(path);
    }
    return path;
  }

  /// Trashed setlists follow their folder when it's renamed or moved.
  void _moveTrashed(String from, String to) {
    for (final (i, t) in _setlistTrash.indexed.toList()) {
      final l = t.setlist;
      final path = cleanFolder(l.folder);
      if (!folderHolds(from, path)) continue;
      if (current.isNotEmpty && !setlistShowsIn(l, current)) continue;
      _setlistTrash[i] = (
        setlist: l.copyWith(folder: folderMoved(path, from, to)),
        deletedAt: t.deletedAt,
        arrivedAt: t.arrivedAt,
      );
    }
  }

  /// Erases setlist [id] from the Trash for good; the rest of the Trash
  /// stays.
  void eraseSetlistFromTrash(String id) {
    final t = _setlistTrash.where((t) => t.setlist.id == id).firstOrNull;
    if (t == null) return;
    _setlistTrash.remove(t);
    _goneSetlists[t.setlist.uid] = t.deletedAt;
    _changed();
  }

  /// Erases the setlists in the Trash since before [cutoff] (null: all).
  /// Returns whether there were any. Doesn't save.
  bool _eraseSetlists([DateTime? cutoff]) {
    final old = [
      for (final t in _setlistTrash)
        if (cutoff == null || t.keptSince.isBefore(cutoff)) t,
    ];
    for (final t in old) {
      _setlistTrash.remove(t);
      _goneSetlists[t.setlist.uid] = t.deletedAt;
    }
    return old.isNotEmpty;
  }
}
