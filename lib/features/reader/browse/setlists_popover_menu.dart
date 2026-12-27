part of 'setlists_popover.dart';

/// Which menu is open in the Setlists popover.
enum SetlistsMenuKind {
  /// A row's ⋯ menu.
  actions,

  /// Add to setlist: the setlist's scores, to another setlist.
  addTo,

  /// The library to move the setlist to.
  libraries,

  /// The folder to move the setlist or folder to.
  folders,

  /// A folder's ⋯ menu.
  folderActions,
}

/// A menu open in the Setlists popover, anchored to the button that opened
/// it (screen rect): about a [setlist] or a [folder] (its path).
typedef SetlistsMenu = ({
  Rect anchor,
  SetlistsMenuKind kind,
  Setlist? setlist,
  String? folder,
});

/// A row's ⋯ menu ([SetlistRowMenu]) and the pickers that take its place.
extension _SetlistMenu on _SetlistsPopoverState {
  void _openMenu(
    Rect anchor,
    Setlist setlist, [
    SetlistsMenuKind kind = SetlistsMenuKind.actions,
  ]) => _setMenu((anchor: anchor, kind: kind, setlist: setlist, folder: null));

  void _closeMenu() => _setMenu(null);

  /// Reads [l] from its first score (a row's ⋯ › Open). Already on that
  /// score of it: just closes.
  void _openFromStart(Setlist l) {
    final first = l.firstEntry;
    if (first == null) return;
    final same = widget.setlist?.id == l.id;
    if (same && first.slot == l.resumeEntry?.slot) return widget.onDismiss();
    replaceReader(
      context,
      first.score,
      setlist: l,
      setlistSlot: first.slot,
      continuing: same,
    );
  }

  /// The open menu (see [rowMenuLayer]): a row's ⋯ menu, wide with the
  /// running order where it fits, or a picker in its place.
  List<Widget> _menuLayer() {
    final menu = _menu;
    final box = context.findRenderObject() as RenderBox?;
    if (menu == null || box == null) return const [];
    final panel = ListPopoverPanel.sizeOf(context, widget.top);
    final setlist = menu.setlist;
    if (menu.kind == SetlistsMenuKind.addTo) {
      return addToSetlistLayer(
        size: panel,
        onClose: _closeMenu,
        child: AddToSetlistMenu(
          scoreIds: {for (final e in setlist!.availableEntries) e.score.id}
              .toList(),
          size: panel,
          except: setlist.id,
          libraries: false,
          onDone: _closeMenu,
          onBack: () => _openMenu(menu.anchor, setlist),
          onCreated: widget.onEdit,
        ),
      );
    }
    const wideSize = Size(RowMenu.wideWidth, RowMenu.wideHeight);
    final wide =
        menu.kind == SetlistsMenuKind.actions &&
        SetlistRowMenu.canBeWide(setlist!) &&
        wideMenuFits(box, panel.height, wideSize);
    final (size, child) = switch (menu.kind) {
      SetlistsMenuKind.actions => (
        wide ? wideSize : const Size(RowMenu.width, RowMenu.height),
        _rowMenu(menu.anchor, setlist!, wide: wide),
      ),
      SetlistsMenuKind.addTo => throw StateError('shown above'),
      SetlistsMenuKind.libraries => (
        const Size(RowMenuLibraries.width, RowMenuLibraries.height),
        RowMenuLibraries(
          options: ListenableBuilder(
            listenable: Library.shared,
            builder: (_, _) => SetlistLibraryOptions(setlist: setlist!),
          ),
        ),
      ),
      SetlistsMenuKind.folders => (
        SetlistFolderPicker.size,
        _folderPicker(menu),
      ),
      SetlistsMenuKind.folderActions => (
        SetlistFolderMenu.size,
        _folderMenu(menu),
      ),
    };
    return rowMenuLayer(
      anchor: menu.anchor,
      box: box,
      width: panel.width,
      height: panel.height,
      size: size,
      wide: wide,
      onClose: _closeMenu,
      child: child,
    );
  }

  Widget _rowMenu(Rect anchor, Setlist setlist, {required bool wide}) {
    /// Closes the menu, then runs [f] with the setlist.
    VoidCallback? then(ValueChanged<Setlist>? f) => switch (f) {
      final f? => () {
        _closeMenu();
        f(setlist);
      },
      null => null,
    };
    return SetlistRowMenu(
      setlist: setlist,
      wide: wide,
      onOpen: then(_openFromStart)!,
      onNewTab: then(widget.onNewTab),
      onNewWindow: then(widget.onNewWindow),
      onEdit: then(widget.onEdit),
      // The pickers take the menu's place.
      onAddTo: () => _openMenu(anchor, setlist, SetlistsMenuKind.addTo),
      onFolder: () => _openMenu(anchor, setlist, SetlistsMenuKind.folders),
      onLibrary: () => _openMenu(anchor, setlist, SetlistsMenuKind.libraries),
      onShare: then(widget.onShare),
      // The copy opens in the setlist editor, to rename and change.
      onDuplicate: then((l) {
        final copy = Library.shared.duplicateSetlist(l);
        widget.onEdit?.call(copy);
      }),
      onSelect: () => _setSelecting(true, setlist),
      onDelete: then((l) => deleteSetlistsWithUndo(context, [l.id])),
    );
  }
}
