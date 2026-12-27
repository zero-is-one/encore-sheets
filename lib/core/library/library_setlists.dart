part of 'library.dart';

/// Adding, changing and playing setlists.
extension LibrarySetlists on Library {
  /// Told of each setlist the user changes: as it was and is now. (Sync
  /// notes what was taken out of it this way.)
  static void Function(Library library, Setlist was, Setlist now)? edited;

  /// The setlist opened last, unless it was deleted.
  Setlist? get lastSetlist => switch (lastSetlistId) {
    final id? => setlistById(id),
    null => null,
  };

  /// Adds [l], or replaces the setlist with its id. A setlist without an
  /// id ('new') gets one, and a new uid. Saving is an edit (updatedAt).
  /// Notes of pieces no longer in it go.
  Setlist saveSetlist(Setlist l) {
    final fresh = l.id == 'new' || l.id.isEmpty;
    // Deleted elsewhere (a sync, an assistant) while it was being edited.
    if (!fresh) _takeBack(l.id, _setlists.length);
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
      while (_setlistIdTaken(id)) {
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
    final old = setlistById(l.id);
    final refiled = cleanFolder(old?.folder ?? '') != cleanFolder(l.folder);
    var saved = l.copyWith(
      folder: refiled ? spelledFolder(l.folder) : l.folder,
      id: id,
      uid: uid,
      library: library,
      updatedAt: now,
      addedAt: fresh ? now : l.addedAt ?? setlistById(l.id)?.addedAt,
      // Editors rebuild a setlist without when it was last played.
      playedAt: l.playedAt ?? (fresh ? null : setlistById(l.id)?.playedAt),
      waiting: l.waiting.isNotEmpty || fresh
          ? l.waiting
          : _keptWaiting(setlistById(l.id), l),
    );
    if (identical(this, Library.shared)) saved = saved.withoutLostNotes();
    final i = _setlists.indexWhere((x) => x.id == saved.id);
    // Filed elsewhere: the folder it left stays, and it goes last in the
    // new one.
    if (old != null && refiled) {
      _keepFolderOf(old);
      _forgetPlace(SetlistNode.setlistKey(old.uid));
    }
    _setlists = [..._setlists];
    if (i < 0) {
      _setlists.add(saved);
    } else {
      _setlists[i] = saved;
    }
    if (old != null) _keepLastPlace(old, saved);
    _changes.lists[saved.id] = saved;
    _changed(reconcile: old != null && refiled);
    if (old != null) LibrarySetlists.edited?.call(this, old, saved);
    return saved;
  }

  /// [old], perhaps the setlist being played or opened last, was changed
  /// to [now]: the piece it was left at may have moved.
  void _keepLastPlace(Setlist old, Setlist now) {
    if (old.sameOrderAs(now)) return;
    _movePlaces(old.id, (slot) {
      if (slot >= old.scoreIds.length) return slot;
      final at = now.slotNear(old.scoreIds[slot], slot);
      return at < 0 ? slot : at;
    });
  }

  /// Setlist [id]'s slots moved: where it's being played, and where it was
  /// left, follow to the slot (0-based) [to] gives.
  void _movePlaces(String id, int Function(int slot) to) {
    int moved(int position) => position < 1 ? position : to(position - 1) + 1;
    if (id == activeSetlistId) activePosition = moved(activePosition);
    if (id == lastSetlistId) lastPosition = moved(lastPosition);
  }

  /// The slots of [old] still waiting for a score in [edited]: those still
  /// at the same place with the same note.
  static Map<int, String> _keptWaiting(Setlist? old, Setlist edited) {
    if (old == null) return const {};
    String? noteAt(Setlist l, int i) =>
        l.placeholders.where((p) => p.index == i).firstOrNull?.note;
    return {
      for (final e in old.waiting.entries)
        if (noteAt(edited, e.key) case final n? when n == noteAt(old, e.key))
          e.key: e.value,
    };
  }

  /// Fills slots waiting for a score that has arrived (see
  /// [Setlist.waiting]). Doesn't save.
  void fillWaitingSlots() {
    _setlists = [
      for (final l in _setlists)
        if (l.waiting.isEmpty) l else _filled(l),
    ];
  }

  Setlist _filled(Setlist l) {
    final order = l.runningOrder;
    final waiting = <int, String>{};
    final ids = <int>[];
    final slots = <SetlistPlaceholder>[];
    var changed = false;
    for (final (i, e) in order.indexed) {
      if (e.scoreId case final id?) {
        ids.add(id);
        continue;
      }
      final uid = l.waiting[i];
      final s = uid == null ? null : _liveByUid(uid);
      if (s != null) {
        ids.add(s.id);
        changed = true;
      } else {
        slots.add((index: i, note: e.slot!.note));
        if (uid != null) waiting[i] = uid;
      }
    }
    if (!changed) return l;
    final filled = l.copyWith(
      scoreIds: ids,
      placeholders: slots,
      waiting: waiting,
    );
    _keepLastPlace(l, filled);
    return filled;
  }

  /// A copy of [l], not played yet.
  Setlist duplicateSetlist(Setlist l) => saveSetlist(
    l.copyWith(id: 'new', name: '${l.name} copy', neverPlayed: true),
  );

  /// Adds [scoreIds] to the end of setlist [id], skipping ones already in it.
  void addToSetlist(String id, Iterable<int> scoreIds) {
    final l = setlistById(id);
    if (l == null) return;
    saveSetlist(
      l.copyWith(
        scoreIds: [
          ...l.scoreIds,
          for (final s in scoreIds.toSet())
            if (!l.scoreIds.contains(s)) s,
        ],
      ),
    );
  }

  void removeFromSetlist(String id, int scoreId) {
    final l = setlistById(id);
    if (l == null) return;
    saveSetlist(
      l.rearranged([
        for (final (slot, s) in l.scoreIds.indexed)
          if (s != scoreId) slot,
      ]),
    );
  }

  /// Playing setlist [id], at 1-based [position].
  void play(String id, int position) {
    // Already there (and not starting it again): nothing to tell.
    if (activeSetlistId == id &&
        activePosition == position &&
        lastSetlistId == id &&
        lastPosition == position &&
        position != 1) {
      return;
    }
    lastSetlistId = id;
    lastPosition = position;
    activeSetlistId = id;
    activePosition = position;
    final l = setlistById(id);
    if (l != null && position == 1) {
      _setlists = [
        for (final x in _setlists)
          x.id == id ? x.copyWith(playedAt: DateTime.now()) : x,
      ];
    }
    if (l != null && position == 1) _changes.lists[id] = setlistById(id)!;
    _changed(reconcile: false);
  }

  /// The reader moved on to a score outside any setlist: none is open.
  void closeSetlist() {
    if (activeSetlistId == null) return;
    activeSetlistId = null;
    _changed(reconcile: false);
  }
}
