import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/models/setlist_folders.dart';
import '../../../core/phone.dart';
import '../../../core/sample_data/sample_library.dart';
import '../../../core/widgets/app_toast.dart';
import '../../../core/widgets/kept_popover.dart';
import '../../../core/window_mode.dart';
import '../../library/widgets/library_options.dart';
import '../../library/widgets/library_picker.dart';
import '../annotation/ink/ink_text_dialog.dart';
import '../open_reader.dart';
import 'add_to_setlist_menu.dart';
import 'browse_controls.dart';
import 'browse_header.dart';
import 'browse_models.dart';
import 'delete_with_undo.dart';
import 'drag_select.dart';
import 'filters/filter_drawer.dart';
import 'filters/setlist_filter_drawer.dart';
import 'filters/setlist_filters.dart';
import 'fixed_rows.dart';
import 'list_popover_panel.dart';
import 'no_matches.dart';
import 'popover_controls.dart';
import 'row_menu.dart';
import 'row_menu_layer.dart';
import 'row_menu_parts.dart';
import 'select_header_actions.dart';
import 'setlist_browse_list.dart';
import 'setlist_folder_menus.dart';
import 'setlist_folder_row.dart';
import 'setlist_list_row.dart';
import 'setlist_row_menu.dart';
import 'setlist_select_bar.dart';
import 'setlist_tree.dart';
import 'setlist_tree_list.dart';

part 'setlists_popover_folders.dart';
part 'setlists_popover_menu.dart';

/// All setlists, laid out like the Scores popover and sorted by [SetlistSort],
/// under the toolbar's setlists button. In the user's own order and by name
/// they show in their folders, which open in place; by date, searched or
/// filtered, in one list. Opening a setlist reads from it,
/// starting at its current score (the first one, unless it is the setlist
/// being played). Long-press or the Select icon starts select mode, with a
/// bar to duplicate or delete the selected setlists.
class SetlistsPopover extends StatefulWidget {
  const SetlistsPopover({
    required this.setlist,
    required this.top,
    required this.onDismiss,
    this.onEdit,
    this.onShare,
    this.onNewTab,
    this.onNewWindow,
    super.key,
  });

  /// The setlist the reader is reading from, if any.
  final Setlist? setlist;

  /// Opens the setlist editor on a setlist, or on a new one (null).
  final ValueChanged<Setlist?>? onEdit;
  final ValueChanged<Setlist>? onShare;

  /// A row's menu › New tab: the reader opens the setlist in a new tab.
  final ValueChanged<Setlist>? onNewTab;

  /// A row's menu › Open in window: the reader opens the setlist in a
  /// window of its own. No item without it.
  final ValueChanged<Setlist>? onNewWindow;

  /// Distance from the top of the screen to the popover.
  final double top;
  final VoidCallback onDismiss;

  @override
  State<SetlistsPopover> createState() => _SetlistsPopoverState();
}

class _SetlistsPopoverState extends State<SetlistsPopover> with ReopenAware {
  /// Back as it was left (search, filters, scroll), but out of select
  /// mode and with no menu or drawer open.
  @override
  void reopened() {
    _menu = null;
    _selected = null;
    _filtersOpen = false;
    _showCurrent();
  }

  @override
  void initState() {
    super.initState();
    _showCurrent();
    Library.shared.addListener(_libraryChanged);
  }

  /// Opens the folders the setlist being read is in, once for each.
  void _showCurrent() {
    final l = widget.setlist;
    if (l == null || _view.shown == l.id) return;
    _view
      ..shown = l.id
      ..reveal(cleanFolder(l.folder));
  }

  /// Hidden, it waits to be shown again.
  void _libraryChanged() => rebuildWhenShown();

  @override
  void dispose() {
    Library.shared.removeListener(_libraryChanged);
    super.dispose();
  }

  SetlistBrowse get _view => SetlistBrowse.shared;

  /// Asked here: inside the panel, the screen is said to be its size.
  bool get _phone => PhoneScreen.upright(context);

  /// Selected setlist ids in select mode; null outside it.
  Set<String>? _selected;

  late final _drag = DragSelect<String>(
    order: () => [
      for (final l in _inFolders ? setlistsIn(_treeRows) : _visible) l.id,
    ],
    selected: () => _selected,
    onStart: () => _setSelecting(true),
    onChange: (ids) => setState(() => _selected = ids),
  );

  /// Enters select mode ([first] already selected) or leaves it (null on).
  void _setSelecting(bool on, [Setlist? first]) => setState(() {
    _selected = on ? {?first?.id} : null;
    _menu = null;
  });

  void _tap(Setlist l) {
    if (_selected case final selected?) {
      setState(
        () => selected.contains(l.id)
            ? selected.remove(l.id)
            : selected.add(l.id),
      );
      return;
    }
    _open(l);
  }

  void _duplicateSelected() {
    final lib = Library.shared;
    for (final id in _selected ?? const <String>{}) {
      if (lib.setlistById(id) case final l?) lib.duplicateSetlist(l);
    }
    _setSelecting(false);
  }

  void _deleteSelected() {
    deleteSetlistsWithUndo(context, _selected ?? const <String>{});
    _setSelecting(false);
  }

  String _query = '';
  SetlistFilters _filters = SetlistFilters.none;
  bool _filtersOpen = false;

  /// A row's open ⋯ menu, anchored to its button.
  SetlistsMenu? _menu;

  void _setMenu(SetlistsMenu? menu) => setState(() => _menu = menu);

  /// [setState], for the parts of this state in other files.
  void _refresh(VoidCallback change) => setState(change);

  /// Shown in folders. A search or filter lists what it finds instead:
  /// folders would hide it.
  bool get _inFolders =>
      _view.sort.inFolders && _query.isEmpty && _filters.isEmpty;

  /// Setlists that pass the filters and whose name or description contains
  /// the search text, in the chosen order.
  List<Setlist> get _visible {
    // The tree already orders its rows. Count and Select all only need
    // membership, including setlists inside collapsed folders.
    if (_inFolders) return _library.visibleSetlists;
    return narrowSetlists(
      _library.visibleSetlists,
      tree: _library.folderTree,
      view: _view,
      query: _query,
      filters: _filters,
    );
  }

  void _setFilters(SetlistFilters f) => setState(() => _filters = f);

  /// Bumped to clear the search: the header starts afresh, its field shut.
  int _searchGeneration = 0;

  void _clearSearch() => setState(() {
    _query = '';
    _searchGeneration++;
  });

  void _open(Setlist l) => openSetlist(
    context,
    l,
    current: widget.setlist,
    onSame: widget.onDismiss,
  );

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final setlists = _visible;
    final selected = _selected;
    final active = setlistActiveFilters(
      l10n: l10n,
      filters: _filters,
      onChange: _setFilters,
    );
    return ListPopoverPanel(
      top: widget.top,
      header: BrowseHeader(
        key: ValueKey(_searchGeneration),
        above: const LibraryPicker(),
        phone: _phone,
        tools: selected == null,
        title: selected == null
            ? l10n.setlistsTitle
            : l10n.browseSelectedCount(selected.length),
        count: selected == null ? setlists.length : null,
        sort: SortChoice.setlists(
          _view,
          () => setState(() {}),
        ).menu(icon: _phone),
        action: SelectHeaderActions(
          inMenu: _phone,
          selecting: selected != null,
          onSelect: _setSelecting,
          onSelectAll: () => setState(() {
            selected?.addAll([for (final l in setlists) l.id]);
            // All that is selected shows.
            if (_inFolders) {
              setlists.map((l) => cleanFolder(l.folder)).forEach(_view.reveal);
            }
          }),
          allSelected:
              selected != null &&
              setlists.isNotEmpty &&
              setlists.every((l) => selected.contains(l.id)),
          onSelectNone: () => setState(() => selected?.clear()),
          trailing: [
            PopoverCreateButton(
              label: l10n.setlistNew,
              onTap: (_) => widget.onEdit?.call(null),
            ),
          ],
        ),
        searchHint: l10n.setlistSearchHint,
        onSearch: (q) => setState(() => _query = q),
        onFilters: () => setState(() => _filtersOpen = true),
        filtersOpen: _filtersOpen,
        activeFilters: active,
        onClearFilters: () => _setFilters(SetlistFilters.none),
      ),
      list: setlists.isEmpty && (_query.isNotEmpty || active.isNotEmpty)
          ? NoMatches(
              title: _query.isNotEmpty
                  ? l10n.browseNoSetlistsMatch(_query)
                  : l10n.browseNoSetlistsMatchFilters,
              filters: active,
              onClearSearch: _query.isEmpty ? null : _clearSearch,
              onClearFilters: active.isEmpty
                  ? null
                  : () => _setFilters(SetlistFilters.none),
            )
          : SliverPadding(
              padding: const EdgeInsets.fromLTRB(
                ListPopoverPanel.pad,
                0,
                ListPopoverPanel.pad,
                20,
              ),
              sliver: _inFolders ? _tree() : _rows(setlists),
            ),
      footer: selected == null || selected.isEmpty
          ? null
          : SetlistSelectBar(
              count: selected.length,
              onDuplicate: _duplicateSelected,
              onDelete: _deleteSelected,
            ),
      overlays: [
        ..._menuLayer(),
        if (_filtersOpen)
          ...filterDrawerLayer(
            panel: ListPopoverPanel.sizeOf(context, widget.top),
            sections: setlistFilterSections(
              l10n: l10n,
              setlists: Library.shared.visibleSetlists,
              filters: _filters,
              onChange: _setFilters,
            ),
            active: active,
            showLabel: l10n.setlistFilterShow(setlists.length),
            onReset: _filters.isEmpty
                ? null
                : () => _setFilters(SetlistFilters.none),
            onClose: () => setState(() => _filtersOpen = false),
          ),
      ],
    );
  }

  /// [setlists] as a sliver of rows, each saying which folder it's in.
  Widget _rows(List<Setlist> setlists) => fixedRows(
    count: setlists.length,
    gap: 2,
    prototype: _prototype(),
    row: (i) =>
        _setlistRow(setlists[i], folder: cleanFolder(setlists[i].folder)),
  );

  /// Any row: they are all as tall.
  Widget _prototype() => SetlistListRow(
    setlist: const Setlist(id: '', name: 'A', meta: '', scoreIds: []),
    selected: _selected == null ? null : false,
    stacked: _phone,
    onTap: () {},
    onMenu: (_) {},
  );

  Widget _setlistRow(Setlist l, {String folder = '', bool icon = false}) {
    final selected = _selected;
    final row = SetlistListRow(
      setlist: l,
      folder: folder,
      icon: icon,
      stacked: _phone,
      selected: selected?.contains(l.id),
      onTap: () => _tap(l),
      // Elsewhere, holding a row selects it ([_drag]).
      onLongPress: WindowMode.scoreWindow ? (r) => _openMenu(r, l) : null,
      onMenu: (r) => _openMenu(r, l),
    );
    if (WindowMode.scoreWindow) return row;
    return DragSelectRow(
      drag: _drag,
      id: l.id,
      checkWidth: icon ? 60 : 48,
      child: row,
    );
  }
}
