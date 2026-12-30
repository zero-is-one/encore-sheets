import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/models/setlist_folders.dart';
import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../library/widgets/library_options.dart';
import '../../library/widgets/library_picker.dart';
import '../widgets/score_menus.dart';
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
import 'popover_controls.dart';
import 'setlist_browse_list.dart';
import 'setlist_folder_row.dart';
import 'setlist_list_row.dart';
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

/// Picks the setlists that hold the given scores, laid out like the Setlists
/// popover and sharing its order and open folders ([SetlistBrowse]): a tap
/// on a setlist puts the scores at its end, or takes them out when they are
/// all in it. The libraries follow, unless [libraries] is false. [except]
/// (the setlist the scores come from) isn't listed.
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

  final List<int> scoreIds;

  /// The panel's width, and the most height it may take.
  final Size size;

  /// Closes it, once a new setlist was made.
  final VoidCallback onDone;

  /// The arrow before the heading: back to what it was opened from.
  final VoidCallback onBack;

  /// New setlist with this: given the saved setlist, after [onDone]. The
  /// reader opens it in the setlist editor.
  final ValueChanged<Setlist>? onCreated;
  final String? except;
  final bool libraries;

  @override
  State<AddToSetlistMenu> createState() => _AddToSetlistMenuState();
}

class _AddToSetlistMenuState extends State<AddToSetlistMenu> {
  String _query = '';
  SetlistFilters _filters = SetlistFilters.none;
  bool _filtersOpen = false;

  /// Bumped to clear the search: the header starts afresh, its field shut.
  int _searchGeneration = 0;

  SetlistBrowse get _view => SetlistBrowse.shared;

  bool get _narrowed => _query.isNotEmpty || !_filters.isEmpty;

  void _setFilters(SetlistFilters f) => setState(() => _filters = f);

  void _clearSearch() => setState(() {
    _query = '';
    _searchGeneration++;
  });

  bool _hasAll(Setlist l) => widget.scoreIds.every(l.scoreIds.contains);
  bool _hasAny(Setlist l) => widget.scoreIds.any(l.scoreIds.contains);

  void _toggle(Setlist l) {
    final library = Library.shared;
    if (_hasAll(l)) {
      for (final id in widget.scoreIds) {
        library.removeFromSetlist(l.id, id);
      }
    } else {
      library.addToSetlist(l.id, widget.scoreIds);
    }
  }

  void _create() {
    final saved = newSetlistWith(widget.scoreIds, context.l10n);
    widget.onDone();
    widget.onCreated?.call(saved);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Library.shared,
    builder: (context, _) => _panel(context.l10n),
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
    Widget padded(double bottom, Widget sliver) => SliverPadding(
      padding: EdgeInsets.fromLTRB(
        ListPopoverPanel.pad,
        0,
        ListPopoverPanel.pad,
        bottom,
      ),
      sliver: sliver,
    );
    return ListPopoverPanel(
      top: 0,
      size: widget.size,
      header: _header(l10n, active),
      list: SliverMainAxisGroup(
        slivers: [
          if (setlists.isEmpty && _narrowed)
            NoMatches(
              title: _query.isNotEmpty
                  ? l10n.browseNoSetlistsMatch(_query)
                  : l10n.browseNoSetlistsMatchFilters,
              filters: active,
              onClearSearch: _query.isEmpty ? null : _clearSearch,
              onClearFilters: reset,
            )
          else if (all.isEmpty)
            padded(
              20,
              SliverToBoxAdapter(
                child: NewSetlistWithThisButton(onTap: _create),
              ),
            )
          else
            padded(
              20,
              _view.sort.inFolders && !_narrowed
                  ? _tree(l10n, all, tree)
                  : _rows(l10n, setlists),
            ),
          if (widget.libraries && !_narrowed && !Library.shared.hasOneLibrary)
            padded(
              16,
              SliverToBoxAdapter(
                child: ScoreLibraryOptions(scoreIds: widget.scoreIds),
              ),
            ),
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

  /// Laid out as the Setlists popover is on an upright phone: a panel this
  /// narrow is on one (it's at least 420 wide where the screen has it).
  bool get _phone => widget.size.width < 420;

  Widget _header(AppLocalizations l10n, List<ActiveFilter> active) =>
      BrowseHeader(
        key: ValueKey(_searchGeneration),
        above: const LibraryPicker(),
        phone: _phone,
        leading: HeaderIconButton(
          icon: TablerIcons.chevron_left,
          tooltip: l10n.commonBack,
          onTap: widget.onBack,
        ),
        title: l10n.setlistAddTo,
        count: null,
        detail: _what(l10n),
        // Its order button would leave the heading too little room; on a
        // phone the order is in the same menu.
        sort: SortChoice.setlists(
          _view,
          () => setState(() {}),
          order: _phone,
        ).menu(icon: _phone),
        action: PopoverCreateButton(
          label: l10n.scoreMenuNewSetlistWithThis,
          onTap: (_) => _create(),
        ),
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

  /// In their folders, which open in place.
  Widget _tree(AppLocalizations l10n, List<Setlist> all, SetlistFolder tree) =>
      SetlistTreeList(
        rows: setlistTreeRows(tree, setlistNodeOrder(_view), open: _view.open),
        prototype: _prototype,
        row: (node, {required target}) {
          switch (node) {
            case SetlistLeaf(:final setlist):
              return _row(l10n, setlist, inTree: true);
            case SetlistFolder(:final path):
              final open = _view.open.contains(path);
              bool holds(Setlist l) =>
                  folderHolds(path, cleanFolder(l.folder)) && _hasAny(l);
              return SetlistFolderRow(
                folder: node,
                open: open,
                stacked: _phone,
                holding: open ? 0 : all.where(holds).length,
                onTap: () => setState(() => _view.toggle(path)),
              );
          }
        },
      );

  /// In one list, each saying which folder it's in.
  Widget _rows(AppLocalizations l10n, List<Setlist> setlists) => fixedRows(
    count: setlists.length,
    gap: 2,
    prototype: _prototype,
    row: (i) =>
        _row(l10n, setlists[i], folder: cleanFolder(setlists[i].folder)),
  );

  /// Any row: they are all as tall.
  Widget get _prototype => SetlistListRow.choice(
    setlist: const Setlist(id: '', name: 'A', meta: '', scoreIds: []),
    selected: false,
    stacked: _phone,
    onTap: () {},
  );

  Widget _row(
    AppLocalizations l10n,
    Setlist l, {
    String folder = '',
    bool inTree = false,
  }) {
    final all = _hasAll(l);
    String? place;
    if (all && widget.scoreIds.length == 1) {
      final at = l.placeOf(l.scoreIds.indexOf(widget.scoreIds.first));
      place = l10n.scoreMenuPosition(at.number, at.of);
    }
    return SetlistListRow.choice(
      setlist: l,
      folder: folder,
      icon: inTree,
      stacked: _phone,
      selected: all,
      partly: !all && _hasAny(l),
      place: place,
      onTap: () => _toggle(l),
    );
  }
}
