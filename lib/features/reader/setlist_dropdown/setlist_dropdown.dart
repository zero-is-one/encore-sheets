import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/models/setlist_rearrange.dart';
import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/values/value_match.dart';
import '../../../core/widgets/app_toast.dart';
import '../../../core/widgets/kept_popover.dart';
import '../../../core/window_mode.dart';
import '../../library/categories/categories_dialog.dart';
import '../browse/batch_edit_layer.dart';
import '../browse/browse_header.dart';
import '../browse/filters/filter_drawer.dart';
import '../browse/filters/filter_header_controls.dart';
import '../browse/filters/score_filter_drawer.dart';
import '../browse/filters/score_filters.dart';
import '../browse/list_popover_panel.dart';
import '../browse/row_menu_layer.dart';
import '../browse/score_filter.dart';
import '../browse/score_selection.dart';
import '../browse/scores_menu_layer.dart';
import '../browse/select_header_actions.dart';
import '../open_reader.dart';
import '../widgets/setlist_progress_bar.dart';
import 'setlist_dropdown_bars.dart';
import 'setlist_piece_rows.dart';

part 'setlist_dropdown_edits.dart';

/// The Setlist tab of the reader's title dropdown (see TitleDropdown),
/// laid out like the toolbar's Setlists popover: the [tabs] across the
/// top, then the setlist's name and piece count, search,
/// Filters, Select and an amber pencil that opens the setlist editor; then
/// its running order (always in the setlist's order), the open piece
/// tinted amber, every piece with its ⋯ menu; and Previous / Next along
/// the bottom.
///
/// Select mode (the Select icon, a long press or a row's ⋯ › Select
/// multiple) adds checks, grips to drag pieces to a new place (when no
/// search or filter hides any), and a bar to move, add to another setlist,
/// edit or remove the selected pieces. Changes are saved to the library at
/// once and reported through [onEdited]; the reader picks them up when the
/// dropdown closes.
class SetlistDropdown extends StatefulWidget {
  const SetlistDropdown({
    required this.setlist,
    required this.slot,
    required this.top,
    required this.onPickPiece,
    required this.onEditScore,
    required this.onEditSetlist,
    required this.onEdited,
    required this.onDismiss,
    this.tabs,
    super.key,
  });

  /// The This score | Setlist switcher, full width above the header.
  final Widget? tabs;

  /// The setlist as the reader is reading it.
  final Setlist setlist;

  /// The open piece's slot in [setlist].
  final int slot;

  /// Distance from the top of the screen to the dropdown.
  final double top;

  /// Moves the reader to the piece at a slot of [setlist] (unchanged).
  final ValueChanged<int> onPickPiece;
  final ValueChanged<Score> onEditScore;
  final ValueChanged<Setlist> onEditSetlist;

  /// The running order changed here; the open piece is now at this slot.
  final ValueChanged<int> onEdited;
  final VoidCallback onDismiss;

  @override
  State<SetlistDropdown> createState() => _SetlistDropdownState();
}

/// A menu open over the dropdown: a row's ⋯ menu (or the pickers that
/// take its place) for the piece at [slot], or "Move to…" ([move]).
typedef _Menu = ({
  Rect anchor,
  ScoresMenuKind kind,
  List<int> scoreIds,
  int slot,
  bool move,
});

class _SetlistDropdownState extends State<SetlistDropdown> with ReopenAware {
  /// The open piece's slot in the setlist as saved now.
  late int _openSlot = widget.slot;

  /// Selected slots in select mode; null outside it.
  Set<int>? _selected;
  String _query = '';
  ScoreFilters _filters = ScoreFilters.none;
  bool _filtersOpen = false;
  bool _editing = false;
  _Menu? _menu;
  final _edits = ScoreEdits();

  /// Saving here: the open slot is set from the change itself.
  bool _saving = false;

  /// Back as it was left (search, filters), but out of select mode and
  /// with no menu or panel open.
  @override
  void reopened() {
    _menu = null;
    _selected = null;
    _editing = false;
    _filtersOpen = false;
  }

  @override
  void initState() {
    super.initState();
    Library.shared.addListener(_libraryChanged);
  }

  @override
  void didUpdateWidget(SetlistDropdown old) {
    super.didUpdateWidget(old);
    // The reader moved on to another piece.
    if (widget.slot != old.slot || widget.setlist.id != old.setlist.id) {
      _openSlot = widget.slot;
    }
  }

  @override
  void dispose() {
    Library.shared.removeListener(_libraryChanged);
    super.dispose();
  }

  /// The setlist as the library has it now (edits included).
  Setlist get _setlist =>
      Library.shared.setlistById(widget.setlist.id) ?? widget.setlist;

  /// The open score's id.
  int get _openId {
    final ids = widget.setlist.scoreIds;
    return widget.slot >= 0 && widget.slot < ids.length ? ids[widget.slot] : -1;
  }

  /// The running order differs from the one the reader is reading.
  bool get _changed => !_setlist.sameOrderAs(widget.setlist);

  /// A score window only reads the library.
  bool get _canEdit => !WindowMode.scoreWindow;

  void _libraryChanged() {
    if (!mounted) return;
    setState(() {
      // Changed elsewhere (Undo, the editor): follow the open piece.
      if (!_saving) {
        final at = _setlist.slotNear(_openId, _openSlot);
        if (at >= 0) _openSlot = at;
      }
    });
    if (!_saving && _changed) widget.onEdited(_openSlot);
  }

  /// Every playable piece, numbered in running order.
  List<SetlistPiece> _pieces() => [
    for (final (i, e) in _setlist.availableEntries.indexed)
      (slot: e.slot, score: _edits.of(e.score), number: i + 1),
  ];

  /// [all] narrowed by the filters and search.
  List<SetlistPiece> _visible(List<SetlistPiece> all) {
    final q = foldValue(_query);
    if (q.isEmpty && _filters.isEmpty) return all;
    final now = DateTime.now();
    return [
      for (final p in all)
        if (_filters.matches(p.score, now: now) &&
            (q.isEmpty || searchText(p.score).contains(q)))
          p,
    ];
  }

  /// setState, for the edits in [_Edits].
  void _update(VoidCallback change) => setState(change);

  void _setFilters(ScoreFilters f) => setState(() => _filters = f);

  void _setSelecting(bool on, [int? first]) => setState(() {
    _selected = on ? {?first} : null;
    _menu = null;
    _editing = false;
  });

  void _tap(SetlistPiece p) {
    if (_selected case final selected?) {
      setState(
        () => selected.contains(p.slot)
            ? selected.remove(p.slot)
            : selected.add(p.slot),
      );
      return;
    }
    _go(p.slot);
  }

  /// Reads the piece at [slot], on [page] if given. The open piece
  /// without a page just closes the dropdown.
  void _go(int slot, {int? page}) {
    if (slot == _openSlot && page == null) return widget.onDismiss();
    if (!_changed && page == null) return widget.onPickPiece(slot);
    // The order changed (or a page was picked): a new reader, on the
    // setlist as saved now.
    final l = _setlist;
    final score = Library.shared.tryById(l.scoreIds[slot]);
    if (score == null) return;
    replaceReader(
      context,
      score,
      setlist: l,
      setlistSlot: slot,
      continuing: true,
      page: page,
      direction: slot == _openSlot ? 0 : (slot > _openSlot ? 1 : -1),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final size = ListPopoverPanel.sizeOf(context, widget.top);
    final all = _pieces();
    final pieces = _visible(all);
    final narrowed = pieces.length != all.length || _query.isNotEmpty;
    final selected = _selected;
    final open = all.indexWhere((p) => p.slot == _openSlot);
    final header = BrowseHeader(
      tools: selected == null,
      title: selected == null
          ? _setlist.name
          : l10n.browseSelectedCount(selected.length),
      count: selected == null ? pieces.length : null,
      action: _canEdit
          ? SelectHeaderActions(
              selecting: selected != null,
              onSelect: (on) => _setSelecting(on),
              onSelectAll: () => setState(
                () => selected?.addAll([for (final p in pieces) p.slot]),
              ),
              allSelected:
                  selected != null &&
                  pieces.isNotEmpty &&
                  pieces.every((p) => selected.contains(p.slot)),
              onSelectNone: () => setState(() => selected?.clear()),
              trailing: [
                HeaderIconButton(
                  icon: TablerIcons.pencil,
                  tooltip: l10n.setlistMenuEdit,
                  color: EncoreColors.amber,
                  onTap: () => widget.onEditSetlist(_setlist),
                ),
              ],
            )
          : const SizedBox.shrink(),
      searchHint: l10n.setlistPiecesSearchHint,
      onSearch: (q) => setState(() => _query = q),
      onFilters: () => setState(() => _filtersOpen = true),
      filtersOpen: _filtersOpen,
      activeFilters: scoreActiveFilters(
        l10n: l10n,
        filters: _filters,
        onChange: _setFilters,
      ),
      onClearFilters: () => _setFilters(ScoreFilters.none),
    );
    final tabs = widget.tabs;
    return ListPopoverPanel(
      top: widget.top,
      header: tabs == null
          ? header
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 14,
              children: [tabs, header],
            ),
      list: SliverPadding(
        padding: const EdgeInsets.fromLTRB(
          ListPopoverPanel.pad,
          0,
          ListPopoverPanel.pad,
          20,
        ),
        sliver: SliverMainAxisGroup(
          slivers: [
            if (selected == null && !narrowed && open >= 0)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: SetlistProgressBar(count: all.length, index: open),
                ),
              ),
            SetlistPieceRows(
              pieces: pieces,
              openSlot: _openSlot,
              selected: selected,
              onTap: _tap,
              onLongPress: selected != null || !_canEdit
                  ? null
                  : (p, _) => _setSelecting(true, p.slot),
              onMenu: (p, r) => _openMenu(r, ScoresMenuKind.actions, p),
              onReorder: selected != null && !narrowed
                  ? (from, to) => _reorder(all, from, to)
                  : null,
            ),
          ],
        ),
      ),
      footer: _footer(all, open),
      overlays: [
        ..._menuLayer(size),
        if (_editing && selected != null && selected.isNotEmpty)
          ...batchEditLayer(
            size: size,
            ids: [for (final s in selected) _setlist.scoreIds[s]],
            edits: _edits,
            onClose: () => setState(() => _editing = false),
          ),
        if (_filtersOpen) ..._filterDrawer(size, all, pieces.length),
      ],
    );
  }

  /// Previous / Next, or in select mode the bar of actions (once a piece
  /// is selected).
  Widget? _footer(List<SetlistPiece> all, int open) {
    final selected = _selected;
    if (selected != null) {
      if (selected.isEmpty) return null;
      final removable = selected.any((s) => s != _openSlot);
      return SetlistPieceSelectBar(
        onMove: (r) => setState(
          () => _menu = (
            anchor: r,
            kind: ScoresMenuKind.actions,
            scoreIds: const [],
            slot: -1,
            move: true,
          ),
        ),
        onAddTo: (r) => setState(
          () => _menu = (
            anchor: r,
            kind: ScoresMenuKind.addTo,
            scoreIds: [for (final s in selected) _setlist.scoreIds[s]],
            slot: -1,
            move: false,
          ),
        ),
        onEdit: () => setState(() => _editing = true),
        onRemove: removable ? () => _remove(selected) : null,
      );
    }
    if (open < 0) return null;
    final hasNext = open < all.length - 1;
    return SetlistStepBar(
      nextTitle: hasNext ? all[open + 1].score.title : null,
      onPrevious: open > 0 ? () => _go(all[open - 1].slot) : null,
      onNext: hasNext ? () => _go(all[open + 1].slot) : null,
    );
  }

  /// The Filters panel over the dropdown: score filters, counted over the
  /// setlist's pieces ([all]); [matching] pass them and the search.
  List<Widget> _filterDrawer(Size size, List<SetlistPiece> all, int matching) {
    final l10n = context.l10n;
    return filterDrawerLayer(
      panel: size,
      sections: scoreFilterSections(
        l10n: l10n,
        scores: [for (final p in all) p.score],
        filters: _filters,
        onChange: _setFilters,
        categories: Library.shared.visibleCategories,
        onManageCategories: switch (Library.shared.categoriesLibrary) {
          final lib? => () => showCategoriesDialog(context, lib.uid),
          null => null,
        },
      ),
      active: scoreActiveFilters(
        l10n: l10n,
        filters: _filters,
        onChange: _setFilters,
      ),
      showLabel: l10n.browseFilterShowScores(matching),
      onReset: _filters.isEmpty ? null : () => _setFilters(ScoreFilters.none),
      onClose: () => setState(() => _filtersOpen = false),
    );
  }
}
