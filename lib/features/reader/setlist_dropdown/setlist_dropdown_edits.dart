part of 'setlist_dropdown.dart';

/// Changing the running order.
extension _Edits on _SetlistDropdownState {
  /// Saves the setlist with its scores in a new order ([slots]: current
  /// slots in their new order, any left out removed), following the open
  /// piece and the selection to their new slots.
  void _rearrange(List<int> slots) {
    final open = slots.indexOf(_openSlot);
    _saving = true;
    try {
      Library.shared.saveSetlist(_setlist.rearranged(slots));
    } finally {
      _saving = false;
    }
    _update(() {
      if (open >= 0) _openSlot = open;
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

  /// Takes the pieces at [slots] out of the setlist (never the open one),
  /// with an Undo toast that puts the setlist back as it was. The toast
  /// goes when the setlist changes again: Undo would take that back too.
  void _remove(Iterable<int> slots) {
    final drop = {...slots}..remove(_openSlot);
    if (drop.isEmpty) return;
    final before = _setlist;
    _rearrange([
      for (final s in _slots)
        if (!drop.contains(s)) s,
    ]);
    final library = Library.shared;
    final after = _setlist;
    bool stale() {
      final now = library.setlistById(after.id);
      return now?.updatedAt != after.updatedAt ||
          !listEquals(now?.scoreIds, after.scoreIds);
    }

    showUndoToast(
      context,
      context.l10n.setlistPiecesRemoved(drop.length),
      () => library.saveSetlist(before),
      until: (on: library, stale: stale),
    );
  }
}
