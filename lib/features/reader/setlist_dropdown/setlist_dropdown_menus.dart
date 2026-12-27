part of 'setlist_dropdown.dart';

/// The menus over the dropdown: a row's ⋯ menu, "Move to…", and the
/// setlist's own, with the buttons that open it.
extension _Menus on _SetlistDropdownState {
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
      // Back to the row's menu, or to the selected rows.
      onBack: _selected != null
          ? _closeMenu
          : () => switchTo(ScoresMenuKind.actions),
      onAddTo: (_) => switchTo(ScoresMenuKind.addTo),
      onNewSetlist: widget.onEditSetlist,
      onLibraries: (_) => switchTo(ScoresMenuKind.libraries),
      onNewTab: switch (widget.onNewTab) {
        final open? => (id) => open(scoreById(id)),
        null => null,
      },
      onNewWindow: switch (widget.onNewWindow) {
        final open? => (id) => open(scoreById(id), 0),
        null => null,
      },
      onShare: (id) {
        _closeMenu();
        unawaited(shareScoreFromList(context, scoreById(id)));
      },
      onDuplicate: (id) {
        _closeMenu();
        unawaited(duplicateScoreOrToast(context, scoreById(id)));
      },
      onEditMetadata: (id) {
        _closeMenu();
        widget.onEditScore(scoreById(id));
      },
      // Open always starts on the first page.
      onOpen: (_) {
        _closeMenu();
        _go(slot, page: 0);
      },
      onSelect: _canRearrange ? (_) => _setSelecting(true, slot) : null,
      onRemove: _canRearrange
          ? (_) {
              _closeMenu();
              _remove([slot]);
            }
          : null,
      onDelete: (id) {
        _closeMenu();
        _delete(id);
      },
    );
  }

  /// Share, Edit and ⋯ at the end of the heading, in amber after a
  /// hairline: they act on the whole setlist. A score window only shares.
  List<Widget> _setlistButtons() {
    final l10n = context.l10n;
    return [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 5),
        child: SizedBox(
          width: 1,
          height: 20,
          child: ColoredBox(color: EncoreColors.fillActive),
        ),
      ),
      HeaderIconButton(
        icon: TablerIcons.share,
        tooltip: l10n.setlistShare,
        color: EncoreColors.amber,
        onTap: () => widget.onShareSetlist(_setlist),
      ),
      if (_canEdit) ...[
        if (_inLibrary)
          HeaderIconButton(
            icon: TablerIcons.pencil,
            tooltip: l10n.setlistMenuEdit,
            color: EncoreColors.amber,
            onTap: () => widget.onEditSetlist(_setlist),
          ),
        Builder(
          builder: (context) => HeaderIconButton(
            icon: TablerIcons.dots,
            tooltip: l10n.setlistMore,
            color: EncoreColors.amber,
            onTap: () => _update(() => _setlistMenu = rectOf(context)),
          ),
        ),
      ],
    ];
  }

  /// The setlist's own ⋯ menu, over the dropdown ([size]).
  List<Widget> _setlistMenuLayer(Size size) {
    final anchor = _setlistMenu;
    final box = context.findRenderObject() as RenderBox?;
    if (anchor == null || box == null) return const [];
    void close() => _update(() => _setlistMenu = null);

    /// Closes the menu, then runs [f] with the setlist.
    VoidCallback then(ValueChanged<Setlist> f) => () {
      close();
      f(_setlist);
    };
    return rowMenuLayer(
      anchor: anchor,
      box: box,
      width: size.width,
      height: size.height,
      size: const Size(SetlistActionsMenu.width, SetlistActionsMenu.height),
      wide: false,
      onClose: close,
      child: SetlistActionsMenu(
        name: _setlist.name,
        onAddScores: _inLibrary ? then(widget.onAddScores) : null,
        onNewTab: switch (widget.onNewSetlistTab) {
          final open? => then(open),
          null => null,
        },
        onNewWindow: switch (widget.onNewSetlistWindow) {
          final open? => then(open),
          null => null,
        },
        // The copy opens in the setlist editor, to rename and change.
        onDuplicate: then(
          (l) => widget.onEditSetlist(Library.shared.duplicateSetlist(l)),
        ),
        // The reader stays on the piece; only the dropdown closes.
        onDelete: then((l) {
          deleteSetlistsWithUndo(context, [l.id]);
          widget.onDismiss();
        }),
      ),
    );
  }
}
