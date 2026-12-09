import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/sample_data/sample_library.dart';
import '../../../core/widgets/kept_popover.dart';
import '../../library/widgets/library_options.dart';
import '../../library/widgets/library_picker.dart';
import '../open_reader.dart';
import 'browse_controls.dart';
import 'browse_header.dart';
import 'browse_models.dart';
import 'delete_with_undo.dart';
import 'filters/filter_drawer.dart';
import 'filters/setlist_filter_drawer.dart';
import 'filters/setlist_filters.dart';
import 'fixed_rows.dart';
import 'list_popover_panel.dart';
import 'popover_controls.dart';
import 'row_menu_layer.dart';
import 'row_menu_parts.dart';
import 'score_list.dart' show ScoreSectionHeader;
import 'select_header_actions.dart';
import 'setlist_list_row.dart';
import 'setlist_row_menu.dart';
import 'setlist_select_bar.dart';
import 'setlist_sort.dart';

/// All setlists, laid out like the Scores popover and sorted by [SetlistSort],
/// under the toolbar's setlists button. Opening a setlist reads from it,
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
    super.key,
  });

  /// The setlist the reader is reading from, if any.
  final Setlist? setlist;

  /// Opens the setlist editor on a setlist, or on a new one (null).
  final ValueChanged<Setlist?>? onEdit;
  final ValueChanged<Setlist>? onShare;

  /// A row's menu › New tab: the reader opens the setlist in a new tab.
  /// Given, holding a row opens its menu; without it, holding starts
  /// select mode.
  final ValueChanged<Setlist>? onNewTab;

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
  }

  @override
  void initState() {
    super.initState();
    Library.shared.addListener(_libraryChanged);
  }

  void _libraryChanged() => setState(() {});

  @override
  void dispose() {
    Library.shared.removeListener(_libraryChanged);
    super.dispose();
  }

  SetlistBrowse get _view => SetlistBrowse.shared;

  /// Selected setlist ids in select mode; null outside it.
  Set<String>? _selected;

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
  ({Rect anchor, Setlist setlist, bool libraries})? _menu;

  /// Setlists that pass the filters and whose name or description contains
  /// the search text, in the chosen order.
  List<Setlist> get _visible {
    final q = _query.toLowerCase();
    final now = DateTime.now();
    return sortSetlists(
      [
        for (final l in Library.shared.visibleSetlists)
          if (_filters.matches(l, now: now) &&
              '${l.name} ${l.meta}'.toLowerCase().contains(q))
            l,
      ],
      sort: _view.sort,
      ascending: _view.ascending,
    );
  }

  void _setFilters(SetlistFilters f) => setState(() => _filters = f);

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
    return ListPopoverPanel(
      top: widget.top,
      header: BrowseHeader(
        above: const LibraryPicker(),
        tools: selected == null,
        title: selected == null
            ? l10n.setlistsTitle
            : l10n.browseSelectedCount(selected.length),
        count: selected == null ? setlists.length : null,
        sort: SortChoice.setlists(_view, () => setState(() {})).menu(),
        action: SelectHeaderActions(
          selecting: selected != null,
          onSelect: _setSelecting,
          onSelectAll: () => setState(
            () => selected?.addAll([for (final l in setlists) l.id]),
          ),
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
        activeFilters: setlistActiveFilters(
          l10n: l10n,
          filters: _filters,
          onChange: _setFilters,
        ),
        onClearFilters: () => _setFilters(SetlistFilters.none),
      ),
      list: SliverPadding(
        padding: const EdgeInsets.fromLTRB(
          ListPopoverPanel.pad,
          0,
          ListPopoverPanel.pad,
          20,
        ),
        sliver: switch (setlistSections(setlists, _view.sort)) {
          null => _rows(setlists),
          final sections => SliverMainAxisGroup(
            slivers: [
              for (final section in sections)
                SliverMainAxisGroup(
                  slivers: [
                    PinnedHeaderSliver(
                      child: ScoreSectionHeader(
                        label: section.folder ?? l10n.setlistFilterNoFolder,
                      ),
                    ),
                    _rows(section.setlists),
                  ],
                ),
            ],
          ),
        },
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
            active: setlistActiveFilters(
              l10n: l10n,
              filters: _filters,
              onChange: _setFilters,
            ),
            showLabel: l10n.setlistFilterShow(setlists.length),
            onReset: _filters.isEmpty
                ? null
                : () => _setFilters(SetlistFilters.none),
            onClose: () => setState(() => _filtersOpen = false),
          ),
      ],
    );
  }

  /// [setlists] as a sliver of rows.
  Widget _rows(List<Setlist> setlists) {
    final selected = _selected;
    return fixedRows(
      count: setlists.length,
      gap: 2,
      prototype: setlists.isEmpty
          ? const SizedBox()
          : SetlistListRow(
              setlist: setlists.first,
              selected: selected == null ? null : false,
              onTap: () {},
              onMenu: (_) {},
            ),
      row: (i) => SetlistListRow(
        setlist: setlists[i],
        selected: selected?.contains(setlists[i].id),
        onTap: () => _tap(setlists[i]),
        onLongPress: selected != null
            ? null
            : widget.onNewTab == null
            ? (_) => _setSelecting(true, setlists[i])
            : (r) => setState(
                () => _menu = (
                  anchor: r,
                  setlist: setlists[i],
                  libraries: false,
                ),
              ),
        onMenu: (r) => setState(
          () => _menu = (anchor: r, setlist: setlists[i], libraries: false),
        ),
      ),
    );
  }

  /// Reads [l] from [slot] of its running order (a row's wide menu ›
  /// Open). Already on that score of it: just closes.
  void _openAt(Setlist l, int slot) {
    final same = widget.setlist?.id == l.id;
    if (same && slot == l.resumeEntry?.slot) return widget.onDismiss();
    final score = Library.shared.tryById(l.scoreIds[slot]);
    if (score == null) return;
    replaceReader(
      context,
      score,
      setlist: l,
      setlistSlot: slot,
      continuing: same,
    );
  }

  /// The open menu (see [rowMenuLayer]): a row's ⋯ menu, wide with the
  /// running order where it fits, or the libraries to move it to.
  List<Widget> _menuLayer() {
    final menu = _menu;
    final box = context.findRenderObject() as RenderBox?;
    if (menu == null || box == null) return const [];
    void close() => setState(() => _menu = null);
    final panel = ListPopoverPanel.sizeOf(context, widget.top);
    const wideSize = Size(SetlistRowMenu.wideWidth, SetlistRowMenu.wideHeight);
    final wide =
        !menu.libraries &&
        SetlistRowMenu.canBeWide(menu.setlist, canOpen: true) &&
        wideMenuFits(box, panel.height, wideSize);
    return rowMenuLayer(
      anchor: menu.anchor,
      box: box,
      width: panel.width,
      height: panel.height,
      size: menu.libraries
          ? const Size(RowMenuLibraries.width, RowMenuLibraries.height)
          : wide
          ? wideSize
          : const Size(SetlistRowMenu.width, SetlistRowMenu.height),
      wide: wide,
      onClose: close,
      child: menu.libraries
          ? RowMenuLibraries(
              options: ListenableBuilder(
                listenable: Library.shared,
                builder: (_, _) => SetlistLibraryOptions(setlist: menu.setlist),
              ),
            )
          : _rowMenu(menu.anchor, menu.setlist, close, wide: wide),
    );
  }

  Widget _rowMenu(
    Rect anchor,
    Setlist setlist,
    VoidCallback close, {
    required bool wide,
  }) {
    return SetlistRowMenu(
      setlist: setlist,
      wide: wide,
      onOpen: (slot) {
        close();
        _openAt(setlist, slot);
      },
      // The libraries take the menu's place.
      onLibrary: () => setState(
        () => _menu = (anchor: anchor, setlist: setlist, libraries: true),
      ),
      onEdit: () {
        close();
        widget.onEdit?.call(setlist);
      },
      onShare: () {
        close();
        widget.onShare?.call(setlist);
      },
      onDuplicate: () {
        close();
        Library.shared.duplicateSetlist(setlist);
      },
      onDelete: () {
        close();
        deleteSetlistsWithUndo(context, [setlist.id]);
      },
      onNewTab: switch (widget.onNewTab) {
        final open? => () {
          close();
          open(setlist);
        },
        null => null,
      },
      onSelect: () => _setSelecting(true, setlist),
    );
  }
}
