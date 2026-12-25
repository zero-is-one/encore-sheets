part of 'setlist_dropdown.dart';

/// Changing the running order.
extension _Edits on _SetlistDropdownState {
  /// The setlist wasn't deleted: only then can its order change, as saving
  /// it would bring it back.
  bool get _inLibrary => Library.shared.setlistById(widget.setlist.id) != null;

  bool get _canRearrange => _canEdit && _inLibrary;

  /// Saves the setlist with its scores in a new order ([slots]: current
  /// slots in their new order, any left out removed), following the open
  /// piece and the selection to their new slots.
  void _rearrange(List<int> slots) {
    if (!_inLibrary) return;
    final open = slots.indexOf(_openSlot);
    _saving = true;
    try {
      Library.shared.saveSetlist(_setlist.rearranged(slots));
    } finally {
      _saving = false;
    }
    _update(() {
      _openSlot = open;
      if (_selected case final selected?) {
        _selected = {
          for (final s in selected)
            if (slots.indexOf(s) case final i when i >= 0) i,
        };
      }
    });
    widget.onEdited(_openSlot);
  }

  /// The order changed elsewhere (Undo, sync): the selection stays on the
  /// same pieces, a repeated score's told apart by which time it comes. A
  /// menu open for a slot closes.
  void _followOrder() {
    final before = _order;
    final now = _setlist.scoreIds;
    if (listEquals(before, now)) return;
    _menu = null;
    if (_selected case final selected?) {
      _selected = {
        for (final s in selected)
          if (s < before.length)
            ?_slotOf(
              now,
              before[s],
              before.take(s).where((id) => id == before[s]).length,
            ),
      };
      if (_selected!.isEmpty) _editing = false;
    }
  }

  /// The slot in [ids] where score [id] comes after [skip] others of it.
  static int? _slotOf(List<int> ids, int id, int skip) {
    var left = skip;
    for (final (i, x) in ids.indexed) {
      if (x == id && left-- == 0) return i;
    }
    return null;
  }

  /// Every slot, in order.
  List<int> get _slots => [
    for (var s = 0; s < _setlist.scoreIds.length; s++) s,
  ];

  /// A dragged row: the piece at [from] of [all] goes to [to]. Slots
  /// without a playable score stay where they are.
  void _reorder(List<SetlistPiece> all, int from, int to) {
    if (to == from) return;
    final moved = [for (final p in all) p.slot];
    moved.insert(to, moved.removeAt(from));
    final playable = moved.toSet();
    var k = 0;
    _rearrange([for (final s in _slots) playable.contains(s) ? moved[k++] : s]);
  }

  /// "Move to…": the selected pieces, in running order, go right after the
  /// open piece (which stays put), to the start or to the end.
  void _move(SetlistMove where) {
    final selected = {...?_selected};
    if (where == SetlistMove.next) selected.remove(_openSlot);
    if (selected.isEmpty) return;
    final moving = [
      for (final s in _slots)
        if (selected.contains(s)) s,
    ];
    final rest = [
      for (final s in _slots)
        if (!selected.contains(s)) s,
    ];
    final at = switch (where) {
      SetlistMove.start => 0,
      SetlistMove.end => rest.length,
      // An open piece taken out of the setlist is still read at its place.
      SetlistMove.next when _openSlot < 0 =>
        rest.where((s) => s < widget.slot).length,
      SetlistMove.next => rest.indexOf(_openSlot) + 1,
    };
    rest.insertAll(at, moving);
    _rearrange(rest);
  }

  /// Takes the pieces at [slots] out of the setlist, with an Undo toast
  /// that puts the setlist back as it was. Without the open one, the reader
  /// moves on; with no other left, it reads that score on its own.
  void _remove(Iterable<int> slots) {
    final drop = {...slots};
    if (drop.isEmpty || !_inLibrary) return;
    final (before, open) = (_setlist, _openSlot);
    final score = Library.shared.tryById(_openId);
    _drop(drop);
    showUndoToast(
      context,
      context.l10n.setlistPiecesRemoved(drop.length),
      () => Library.shared.saveSetlist(before),
      until: _untilChanged(),
    );
    if (!drop.contains(open) ||
        _moveOn(_setlist, open, drop) ||
        score == null) {
      return;
    }
    replaceReader(context, score, page: widget.page, instant: true);
  }

  /// Moves score [id] to the Trash and takes it out of the setlist, every
  /// time it comes, with the pieces of it if it's a book (they go to the
  /// Trash too). Undo puts all of it back. If the open piece went, the
  /// reader moves on; with no other left, to the library.
  void _delete(int id) {
    final library = Library.shared;
    final book = library.liveScore(id);
    final gone = {
      id,
      if (book != null && !book.isItem)
        for (final s in library.scores)
          if (s.isItem && s.parent == book.uid) s.id,
    };
    final (before, open) = (_setlist, _openSlot);
    final drop = {
      for (final (slot, x) in before.scoreIds.indexed)
        if (gone.contains(x)) slot,
    };
    final left = [
      for (final s in _slots)
        if (!drop.contains(s)) s,
    ];
    // A setlist that was deleted stays as it was.
    final saved = _inLibrary;
    _rearrange(left);
    trashScoresWithUndo(
      context,
      {id},
      openTrash: library.scores.any((s) => !gone.contains(s.id)),
      onUndo: saved ? () => library.saveSetlist(before) : null,
      until: saved ? _untilChanged() : null,
    );
    // An open piece taken out of the setlist before has no slot in it.
    if (!drop.contains(open) && !gone.contains(_openId)) return;
    final on = saved ? _setlist : before.rearranged(left);
    if (!_moveOn(on, open < 0 ? widget.slot : open, drop)) {
      leaveForLibrary(context);
    }
  }

  void _drop(Set<int> slots) => _rearrange([
    for (final s in _slots)
      if (!slots.contains(s)) s,
  ]);

  /// The open piece, at slot [open] before those at [dropped] were taken
  /// out, is gone: reads the one after it in [setlist], or the last one
  /// before it. False if there's none.
  bool _moveOn(Setlist setlist, int open, Set<int> dropped) {
    final at = open - dropped.where((s) => s < open).length;
    final next = setlist.entryFrom(at);
    if (next == null) return false;
    replaceReader(
      context,
      next.score,
      setlist: setlist,
      setlistSlot: next.slot,
      continuing: true,
      direction: next.slot >= at ? 1 : -1,
    );
    return true;
  }

  /// An Undo toast goes when the setlist, as it is now, changes again: Undo
  /// would take that back too.
  ToastStale _untilChanged() {
    final library = Library.shared;
    final after = _setlist;
    bool stale() {
      final now = library.setlistById(after.id);
      return now?.updatedAt != after.updatedAt ||
          !listEquals(now?.scoreIds, after.scoreIds);
    }

    return (on: library, stale: stale);
  }
}
