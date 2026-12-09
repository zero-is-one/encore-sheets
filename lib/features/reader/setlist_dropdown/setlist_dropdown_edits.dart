part of 'setlist_dropdown.dart';

/// Changing the running order, and the menus over the dropdown.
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
      SetlistMove.next => rest.indexOf(_openSlot) + 1,
    };
    rest.insertAll(at, moving);
    _rearrange(rest);
  }

  /// Takes the pieces at [slots] out of the setlist (never the open one),
  /// with an Undo toast that puts the setlist back as it was.
  void _remove(Iterable<int> slots) {
    final drop = {...slots}..remove(_openSlot);
    if (drop.isEmpty) return;
    final before = _setlist;
    _rearrange([
      for (final s in _slots)
        if (!drop.contains(s)) s,
    ]);
    showUndoToast(
      context,
      context.l10n.setlistPiecesRemoved(drop.length),
      () => Library.shared.saveSetlist(before),
    );
  }

  void _openMenu(Rect anchor, ScoresMenuKind kind, SetlistPiece p) => _update(
    () => _menu = (
      anchor: anchor,
      kind: kind,
      scoreIds: [p.score.id],
      slot: p.slot,
      move: false,
    ),
  );

  void _closeMenu() => _update(() => _menu = null);

  /// The open menu, over the dropdown ([size]): "Move to…", or a row's ⋯
  /// menu and the pickers that take its place.
  List<Widget> _menuLayer(Size size) {
    final menu = _menu;
    final box = context.findRenderObject() as RenderBox?;
    if (menu == null || box == null) return const [];
    if (menu.move) {
      return rowMenuLayer(
        anchor: menu.anchor,
        box: box,
        width: size.width,
        height: size.height,
        size: const Size(SetlistMoveMenu.width, SetlistMoveMenu.height),
        wide: false,
        onClose: _closeMenu,
        child: SetlistMoveMenu(
          onMove: (where) {
            _closeMenu();
            _move(where);
          },
        ),
      );
    }
    final slot = menu.slot;
    void switchTo(ScoresMenuKind kind) => _update(
      () => _menu = (
        anchor: menu.anchor,
        kind: kind,
        scoreIds: menu.scoreIds,
        slot: slot,
        move: false,
      ),
    );
    return scoresMenuLayer(
      menu: (anchor: menu.anchor, scoreIds: menu.scoreIds, kind: menu.kind),
      box: box,
      width: size.width,
      height: size.height,
      onClose: _closeMenu,
      onAddTo: (_) => switchTo(ScoresMenuKind.addTo),
      onLibraries: (_) => switchTo(ScoresMenuKind.libraries),
      onEditMetadata: (id) {
        _closeMenu();
        widget.onEditScore(scoreById(id));
      },
      // The wide menu's Open, on the page its preview shows.
      onOpen: (_, page) {
        _closeMenu();
        _go(slot, page: page);
      },
      onPreview: switch (widget.onPreview) {
        final preview? => (id) {
          _closeMenu();
          preview(scoreById(id));
        },
        null => null,
      },
      onSelect: _canEdit ? (_) => _setSelecting(true, slot) : null,
      onRemove: _canEdit && slot != _openSlot
          ? (_) {
              _closeMenu();
              _remove([slot]);
            }
          : null,
    );
  }
}
