import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/models/setlist_folders.dart';
import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/app_toast.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../library/widgets/library_options.dart';
import '../../library/widgets/library_picker.dart';
import '../search/recent_searches.dart';
import '../widgets/score_menus.dart';
import 'add_to_setlist_row.dart';
import 'browse_controls.dart';
import 'browse_header.dart';
import 'browse_models.dart';
import 'filters/filter_drawer.dart';
import 'filters/filter_header_controls.dart';
import 'filters/setlist_filter_drawer.dart';
import 'filters/setlist_filters.dart';
import 'fixed_rows.dart';
import 'list_popover_panel.dart';
import 'no_matches.dart';
import 'setlist_browse_list.dart';
import 'setlist_folder_row.dart';
import 'setlist_tree.dart';
import 'setlist_tree_list.dart';

/// Add to setlist, over the popover it was opened from: an
/// [AddToSetlistMenu] ([child]) in the panel's place, [size] in size. The
/// panel is dimmed where it shows below a short list; a tap there closes.
List<Widget> addToSetlistLayer({
  required Size size,
  required VoidCallback onClose,
  required AddToSetlistMenu child,
}) => [
  Positioned.fill(
    child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: onClose),
  ),
  Positioned(
    left: 0,
    top: 0,
    width: size.width,
    height: size.height,
    child: IgnorePointer(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: EncoreColors.scrim,
          borderRadius: BorderRadius.circular(16),
        ),
      ),
    ),
  ),
  Positioned(left: 0, top: 0, width: size.width, child: child),
];

/// Puts the given scores in setlists, or takes them out. It opens on a short
/// list: the setlists that already have them, the ones used last, a new one
/// and All setlists. That last is every setlist, in the order and open
/// folders of the Setlists popover ([SetlistBrowse]), with the libraries
/// after it, unless [libraries] is false. [except] (the setlist the scores
/// come from) isn't listed.
class AddToSetlistMenu extends StatefulWidget {
  const AddToSetlistMenu({
    required this.scoreIds,
    required this.size,
    required this.onDone,
    required this.onBack,
    this.onCreated,
    this.except,
    this.libraries = true,
    super.key,
  });

  /// How many of the setlists used last are on the short list.
  static const lastUsed = 5;

  /// How many of the setlists that have the scores show, when there are
  /// too many for the short list.
  static const alreadyIn = 3;

  final List<int> scoreIds;

  /// The panel's width, and the most height it may take.
  final Size size;

  /// Closes it, once a new setlist was made.
  final VoidCallback onDone;

  /// The arrow before the heading: back to what it was opened from.
  final VoidCallback onBack;

  /// Given a setlist made here, after [onDone]. The reader opens it in the
  /// setlist editor.
  final ValueChanged<Setlist>? onCreated;
  final String? except;
  final bool libraries;

  @override
  State<AddToSetlistMenu> createState() => _AddToSetlistMenuState();
}

class _AddToSetlistMenuState extends State<AddToSetlistMenu> {
  /// Showing every setlist, not the short list.
  bool _full = false;
  String _query = '';
  SetlistFilters _filters = SetlistFilters.none;
  bool _filtersOpen = false;

  /// Bumped to clear the search: the header starts afresh.
  int _searchGeneration = 0;

  /// The short list's setlists, by id. Worked out when it opens and then
  /// kept, so no row moves from under the finger that added to it.
  ({String? library, List<String> already, List<String> recent})? _short;

  /// Every setlist that has the scores shows on the short list.
  bool _allAlready = false;

  SetlistBrowse get _view => SetlistBrowse.shared;

  bool get _narrowed => _query.isNotEmpty || !_filters.isEmpty;

  void _setFilters(SetlistFilters f) => setState(() => _filters = f);

  void _clearSearch() => setState(() {
    _query = '';
    _searchGeneration++;
  });

  /// To All setlists, or back to the short list, which starts afresh.
  void _showFull(bool full) => setState(() {
    _full = full;
    _query = '';
    _filters = SetlistFilters.none;
    _short = null;
    _allAlready = false;
  });

  bool _hasAll(Setlist l) => widget.scoreIds.every(l.scoreIds.contains);
  bool _hasAny(Setlist l) => widget.scoreIds.any(l.scoreIds.contains);

  void _toggle(Setlist l) {
    final library = Library.shared;
    if (!_hasAll(l)) return library.addToSetlist(l.id, widget.scoreIds);
    for (final id in widget.scoreIds) {
      library.removeFromSetlist(l.id, id);
    }
    final now = library.setlistById(l.id);
    showUndoToast(
      context,
      context.l10n.setlistRemovedFrom(l.name),
      () => library.saveSetlist(l),
      // Undo puts the whole setlist back: not over a later change.
      until: (
        on: library,
        stale: () => !identical(library.setlistById(l.id), now),
      ),
    );
  }

  void _create({String? name}) {
    final saved = newSetlistWith(widget.scoreIds, context.l10n, name: name);
    widget.onDone();
    widget.onCreated?.call(saved);
  }

  ({String? library, List<String> already, List<String> recent}) _shortList(
    List<Setlist> all,
  ) {
    final library = Library.shared.currentLibrary?.uid;
    if (_short case final short? when short.library == library) return short;
    final used = [
      for (final (i, l) in all.indexed)
        (i: i, l: l, at: RecentSearches.shared.lastUsed(l)),
    ];
    used.sort((a, b) {
      final (x, y) = (a.at, b.at);
      if (x == null || y == null) {
        if (x == null && y == null) return a.i.compareTo(b.i);
        return x == null ? 1 : -1;
      }
      final byTime = y.compareTo(x);
      return byTime != 0 ? byTime : a.i.compareTo(b.i);
    });
    return _short = (
      library: library,
      already: [
        for (final u in used)
          if (_hasAll(u.l)) u.l.id,
      ],
      recent: [
        for (final u in used)
          if (!_hasAll(u.l)) u.l.id,
      ].take(AddToSetlistMenu.lastUsed).toList(),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Library.shared,
    builder: (context, _) => _panel(context.l10n),
  );

  Widget _padded(double bottom, Widget sliver) => SliverPadding(
    padding: EdgeInsets.fromLTRB(
      ListPopoverPanel.pad,
      0,
      ListPopoverPanel.pad,
      bottom,
    ),
    sliver: sliver,
  );

  Widget _panel(AppLocalizations l10n) {
    final all = [
      for (final l in Library.shared.visibleSetlists)
        if (l.id != widget.except) l,
    ];
    final tree = setlistTree(all);
    final setlists = narrowSetlists(
      all,
      tree: tree,
      view: _view,
      query: _query,
      filters: _filters,
    );
    final active = setlistActiveFilters(
      l10n: l10n,
      filters: _filters,
      onChange: _setFilters,
    );
    final reset = _filters.isEmpty
        ? null
        : () => _setFilters(SetlistFilters.none);
    return ListPopoverPanel(
      // Each of the two lists starts at its top.
      key: ValueKey(_full),
      top: 0,
      size: widget.size,
      header: _header(l10n, active, searchable: all.isNotEmpty),
      list: SliverMainAxisGroup(
        slivers: [
          if (_narrowed) ...[
            if (setlists.isEmpty)
              NoMatches(
                title: _query.isNotEmpty
                    ? l10n.browseNoSetlistsMatch(_query)
                    : l10n.browseNoSetlistsMatchFilters,
                filters: active,
                onClearSearch: _query.isEmpty ? null : _clearSearch,
                onClearFilters: reset,
              )
            else
              _padded(8, _rows(setlists)),
            if (_query.isNotEmpty)
              _padded(
                12,
                SliverToBoxAdapter(
                  child: _newSetlist(
                    l10n.setlistAddNewNamed(_query),
                    () => _create(name: _query),
                  ),
                ),
              ),
          ] else if (all.isEmpty) ...[
            _padded(12, SliverToBoxAdapter(child: _newWithThese(l10n))),
            ..._libraries(),
          ] else if (_full) ...[
            _padded(
              20,
              _view.sort.inFolders ? _tree(all, tree) : _rows(setlists),
            ),
            ..._libraries(),
          ] else
            _padded(12, _shortRows(l10n, all)),
        ],
      ),
      overlays: [
        if (_filtersOpen)
          ...filterDrawerLayer(
            panel: widget.size,
            sections: setlistFilterSections(
              l10n: l10n,
              setlists: all,
              filters: _filters,
              onChange: _setFilters,
            ),
            active: active,
            showLabel: l10n.setlistFilterShow(setlists.length),
            onReset: reset,
            onClose: () => setState(() => _filtersOpen = false),
          ),
      ],
    );
  }

  List<Widget> _libraries() => [
    if (widget.libraries && !Library.shared.hasOneLibrary)
      _padded(
        16,
        SliverToBoxAdapter(
          child: ScoreLibraryOptions(scoreIds: widget.scoreIds),
        ),
      ),
  ];

  /// An upright phone: a panel this narrow is on one (it's at least 420
  /// wide where the screen has it).
  bool get _phone => widget.size.width < 420;

  Widget _header(
    AppLocalizations l10n,
    List<ActiveFilter> active, {
    required bool searchable,
  }) => BrowseHeader(
    key: ValueKey(_searchGeneration),
    above: Library.shared.hasOneLibrary ? null : const LibraryPicker(),
    phone: _phone,
    leading: HeaderIconButton(
      icon: TablerIcons.chevron_left,
      tooltip: l10n.commonBack,
      onTap: _full ? () => _showFull(false) : widget.onBack,
    ),
    title: _full ? l10n.setlistAddAll : l10n.setlistAddTo,
    count: null,
    detail: _what(l10n),
    tools: _full,
    searchShown: searchable,
    sort: SortChoice.setlists(
      _view,
      () => setState(() {}),
      order: _phone,
    ).menu(icon: _phone),
    action: const SizedBox.shrink(),
    searchHint: l10n.setlistSearchHint,
    onSearch: (q) => setState(() => _query = q),
    onFilters: () => setState(() => _filtersOpen = true),
    filtersOpen: _filtersOpen,
    activeFilters: active,
    onClearFilters: () => _setFilters(SetlistFilters.none),
  );

  /// What is being added: the score's title, or how many scores.
  Widget _what(AppLocalizations l10n) {
    final ids = widget.scoreIds;
    return Row(
      children: [
        AppIcon(
          TablerIcons.file_music,
          size: 14,
          color: EncoreColors.textTertiary,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            ids.length == 1
                ? Library.shared.tryById(ids.first)?.title ?? ''
                : l10n.commonScoreCount(ids.length),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: EncoreText.sans(
              size: TextSize.callout,
              color: EncoreColors.textTertiary,
            ),
          ),
        ),
      ],
    );
  }

  /// Already in, Last used, then a new setlist and All setlists.
  Widget _shortRows(AppLocalizations l10n, List<Setlist> all) {
    final byId = {for (final l in all) l.id: l};
    final short = _shortList(all);
    final already = [for (final id in short.already) ?byId[id]];
    final recent = [for (final id in short.recent) ?byId[id]];
    // One more is no longer than the row that says so.
    final folded =
        !_allAlready && already.length > AddToSetlistMenu.alreadyIn + 1;
    final shown = folded ? already.take(AddToSetlistMenu.alreadyIn) : already;
    return SliverList.list(
      children: [
        if (already.isNotEmpty) _label(l10n.setlistAddAlreadyIn),
        for (final l in shown) _row(l),
        if (folded)
          AddToSetlistLink(
            icon: TablerIcons.chevron_down,
            label: l10n.setlistAddMore(
              already.length - AddToSetlistMenu.alreadyIn,
            ),
            onTap: () => setState(() => _allAlready = true),
          ),
        if (recent.isNotEmpty) _label(l10n.setlistAddLastUsed),
        for (final l in recent) _row(l),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Divider(height: 1, color: EncoreColors.divider),
        ),
        _newWithThese(l10n),
        AddToSetlistLink(
          icon: TablerIcons.folder,
          label: l10n.setlistAddAll,
          count: all.length,
          onTap: () => _showFull(true),
        ),
      ],
    );
  }

  Widget _label(String text) => Padding(
    padding: const EdgeInsetsDirectional.fromSTEB(6, 6, 6, 2),
    child: Text(
      text,
      style: EncoreText.sans(
        size: TextSize.footnote,
        weight: FontWeight.w600,
        color: EncoreColors.textLabel,
      ),
    ),
  );

  Widget _newWithThese(AppLocalizations l10n) => _newSetlist(
    widget.scoreIds.length == 1
        ? l10n.scoreMenuNewSetlistWithThis
        : l10n.setlistAddNewWithThese,
    _create,
  );

  Widget _newSetlist(String label, VoidCallback onTap) => AddToSetlistLink(
    icon: TablerIcons.plus,
    label: label,
    color: EncoreColors.amber,
    onTap: onTap,
  );

  /// In their folders, which open in place.
  Widget _tree(List<Setlist> all, SetlistFolder tree) => SetlistTreeList(
    rows: setlistTreeRows(tree, setlistNodeOrder(_view), open: _view.open),
    prototype: _prototype,
    row: (node, {required target}) {
      switch (node) {
        case SetlistLeaf(:final setlist):
          return _row(setlist, inTree: true);
        case SetlistFolder(:final path):
          final open = _view.open.contains(path);
          bool holds(Setlist l) =>
              folderHolds(path, cleanFolder(l.folder)) && _hasAny(l);
          return SetlistFolderRow(
            folder: node,
            open: open,
            stacked: true,
            holding: open ? 0 : all.where(holds).length,
            onTap: () => setState(() => _view.toggle(path)),
          );
      }
    },
  );

  /// In one list, each saying which folder it's in.
  Widget _rows(List<Setlist> setlists) => fixedRows(
    count: setlists.length,
    gap: 2,
    prototype: _prototype,
    row: (i) => _row(setlists[i], folder: cleanFolder(setlists[i].folder)),
  );

  /// Any row: they are all as tall.
  Widget get _prototype => AddToSetlistRow(
    setlist: const Setlist(id: '', name: 'A', meta: '', scoreIds: []),
    scoreIds: widget.scoreIds,
    onToggle: () {},
  );

  Widget _row(Setlist l, {String folder = '', bool inTree = false}) =>
      AddToSetlistRow(
        key: ValueKey(l.id),
        setlist: l,
        scoreIds: widget.scoreIds,
        folder: folder,
        inTree: inTree,
        onToggle: () => _toggle(l),
      );
}
