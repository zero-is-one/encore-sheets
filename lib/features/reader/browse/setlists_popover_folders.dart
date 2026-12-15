part of 'setlists_popover.dart';

/// Folders in the Setlists popover: the tree, dragging, and what a
/// folder's menu does.
extension _SetlistFolders on _SetlistsPopoverState {
  Library get _library => Library.shared;

  /// How folders and setlists are ordered where they show as a tree.
  NodeOrder get _nodeOrder => _view.sort == SetlistSort.mine
      ? byPlace(_library.folderPlaces)
      : byNodeName(
          ascending: _view.sort != SetlistSort.name || _view.ascending,
        );

  /// The rows showing: those in open folders.
  List<SetlistTreeRow> get _treeRows =>
      setlistTreeRows(_library.folderTree, _nodeOrder, open: _view.open);

  /// The tree, as a sliver.
  Widget _tree() {
    final editable = !WindowMode.scoreWindow && _selected == null;
    return SetlistTreeList(
      rows: _treeRows,
      prototype: _prototype(),
      row: (node, {required target}) => switch (node) {
        SetlistLeaf(:final setlist) => _setlistRow(setlist, icon: true),
        SetlistFolder(:final path) => SetlistFolderRow(
          folder: node,
          open: _view.open.contains(path),
          target: target,
          onTap: () => _refresh(() => _view.toggle(path)),
          onMenu: editable ? (r) => _openFolderMenu(r, path) : null,
          onLongPress: editable ? (r) => _openFolderMenu(r, path) : null,
        ),
      },
      onDrop: editable && _view.sort == SetlistSort.mine ? _dropped : null,
      onHoverOpen: (f) => _refresh(() => _view.reveal(f.path)),
    );
  }

  void _openFolderMenu(
    Rect anchor,
    String path, [
    SetlistsMenuKind kind = SetlistsMenuKind.folderActions,
  ]) => _setMenu((anchor: anchor, kind: kind, setlist: null, folder: path));

  void _dropped(SetlistNode dragged, TreeDrop drop) {
    final move = treeMove(
      _library.folderTree,
      _treeRows,
      dragged,
      drop,
      _nodeOrder,
    );
    if (move == null) return;
    switch (dragged) {
      case SetlistLeaf(:final setlist):
        _library.moveSetlistTo(setlist.id, move.into, order: move.order);
      case SetlistFolder(:final path):
        _moveFolder(path, move.into, order: move.order);
    }
  }

  void _moveFolder(String path, String into, {List<String>? order}) {
    final name = folderName(path);
    if (!_library.moveSetlistFolder(path, into, order: order)) {
      return _nameTaken(name);
    }
    _refresh(() => _view.moved(path, folderIn(into, name)));
  }

  void _nameTaken(String name) =>
      showAppToast(context, context.l10n.setlistFolderNameTaken(name));

  /// Asks for a name; null when cancelled or left blank.
  Future<String?> _askName(String title, String action, {String? name}) async {
    final typed = await askInkText(
      context,
      initial: name ?? '',
      title: title,
      action: action,
      hint: context.l10n.setlistFolderNameHint,
    );
    final clean = cleanFolderName(typed ?? '');
    return clean.isEmpty || !mounted ? null : clean;
  }

  /// Asks for a name and makes a folder of it in [parent]. Returns its
  /// path, or null if it wasn't made.
  Future<String?> _newFolder(String parent) async {
    _closeMenu();
    final l10n = context.l10n;
    final name = await _askName(l10n.setlistFolderNew, l10n.commonAdd);
    if (name == null) return null;
    final path = _library.addSetlistFolder(parent, name);
    if (path == null) {
      _nameTaken(name);
    } else {
      _refresh(() => _view.reveal(parent));
    }
    return path;
  }

  Future<void> _renameFolder(String path) async {
    _closeMenu();
    final l10n = context.l10n;
    final old = folderName(path);
    final name = await _askName(
      l10n.setlistFolderRenameTitle,
      l10n.commonRename,
      name: old,
    );
    if (name == null || name == old) return;
    if (!_library.renameSetlistFolder(path, name)) return _nameTaken(name);
    _refresh(() => _view.moved(path, folderIn(folderParent(path), name)));
  }

  void _deleteFolder(String path) {
    _closeMenu();
    final undo = _library.deleteSetlistFolder(path);
    showUndoToast(
      context,
      context.l10n.setlistFolderDeleted(folderName(path)),
      undo,
    );
  }

  /// Moves [menu]'s setlist or folder into folder [into], which opens to
  /// show it.
  void _moveTo(SetlistsMenu menu, String into) {
    _closeMenu();
    if (menu.setlist case final l?) {
      if (cleanFolder(l.folder) != into) _library.moveSetlistTo(l.id, into);
    } else if (menu.folder case final path?) {
      if (folderParent(path) != into) _moveFolder(path, into);
    }
    _refresh(() => _view.reveal(into));
  }

  Widget _createMenu() => SetlistCreateMenu(
    onSetlist: () {
      _closeMenu();
      widget.onEdit?.call(null);
    },
    onFolder: () => _newFolder(''),
  );

  Widget _folderMenu(SetlistsMenu menu) {
    final path = menu.folder!;
    return SetlistFolderMenu(
      folder: _library.folderTree.find(path) ?? SetlistFolder(path),
      onRename: () => _renameFolder(path),
      onNewInside: () => _newFolder(path),
      // The picker takes the menu's place.
      onMove: () =>
          _openFolderMenu(menu.anchor, path, SetlistsMenuKind.folders),
      onDelete: () => _deleteFolder(path),
    );
  }

  Widget _folderPicker(SetlistsMenu menu) => SetlistFolderPicker(
    top: _library.folderTree,
    order: _nodeOrder,
    moving: menu.folder,
    current: switch (menu.setlist) {
      final l? => cleanFolder(l.folder),
      null => folderParent(menu.folder!),
    },
    onPick: (into) => _moveTo(menu, into),
    onNew: () async {
      final path = await _newFolder('');
      if (path != null && mounted) _moveTo(menu, path);
    },
  );
}
