import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/models/setlist_rearrange.dart';
import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/widgets/app_toast.dart';
import '../../../core/widgets/kept_popover.dart';
import '../../../core/widgets/open_pill.dart' show rectOf;
import '../../../core/window_mode.dart';
import '../../share/share_score_pdfs.dart';
import '../browse/batch_edit_layer.dart';
import '../browse/browse_header.dart';
import '../browse/delete_with_undo.dart';
import '../browse/drag_select.dart';
import '../browse/duplicate_score_action.dart';
import '../browse/filters/edit_fields.dart';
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
import '../widgets/leave_for_library.dart';
import '../widgets/score_dropdown.dart';
import '../widgets/setlist_progress_bar.dart';
import '../widgets/title_menu_parts.dart';
import 'setlist_actions_menu.dart';
import 'setlist_dropdown_bars.dart';
import 'setlist_piece_rows.dart';

part 'setlist_dropdown_edits.dart';
part 'setlist_dropdown_menus.dart';
part 'setlist_dropdown_views.dart';

/// The reader's title dropdown while reading a setlist: the setlist, or the
/// open score's menu ([ScoreDropdown]), with two tabs to switch between
/// them ([TitleMenuTabs]). It always opens on the setlist.
///
/// The setlist is laid out like the toolbar's Scores popover. On top the
/// tabs, search, Filters and Select, then, in amber, what acts on the
/// whole setlist: Share, Edit and a ⋯ menu ([SetlistActionsMenu]). Below,
/// its running order (always in the setlist's order), two lines a piece
/// with what its details say, opening on the open piece, which has a white
/// bar. A row's ⋯ is the score's own menu, as in the Scores popover. Along
/// the bottom are how far along the setlist is and Previous / Next.
///
/// Select mode (the Select icon, a long press or a row's ⋯ › Select
/// multiple) adds checks, grips to drag pieces to a new place (when no
/// search or filter hides any), and a bar to move, add to another setlist,
/// edit or remove the selected pieces. Changes are saved to the library at
/// once and reported through [onEdited]; the reader picks them up when the
/// dropdown closes. Taking out or deleting the open piece moves the reader
/// on to the one after it.
class SetlistDropdown extends StatefulWidget {
  const SetlistDropdown({
    required this.setlist,
    required this.slot,
    required this.top,
    required this.onPickPiece,
    required this.onEditScore,
    required this.onEditSetlist,
    required this.onAddScores,
    required this.onShareSetlist,
    required this.onEdited,
    required this.onDismiss,
    this.page = 0,
    this.onNewTab,
    this.onNewWindow,
    this.onNewSetlistTab,
    this.onNewSetlistWindow,
    super.key,
  });

  /// The dropdown's least width, where the screen has it.
  static const minWidth = ScoreDropdown.minWidth;

  /// Narrower than this, the tabs have a row of their own over the
  /// setlist's name and buttons.
  static const _tabsBeside = 500.0;

  /// Its left edge, centering it under the title.
  static double leftIn(BuildContext context) {
    final screen = MediaQuery.sizeOf(context).width;
    final width = ListPopoverPanel.widthIn(screen, minWidth: minWidth);
    return math.max(0, (screen - width) / 2);
  }

  /// The setlist as the reader is reading it.
  final Setlist setlist;

  /// The open piece's slot in [setlist].
  final int slot;

  /// The page the open piece is on.
  final int page;

  /// Distance from the top of the screen to the dropdown.
  final double top;

  /// Moves the reader to the piece at a slot of [setlist] (unchanged).
  final ValueChanged<int> onPickPiece;
  final ValueChanged<Score> onEditScore;
  final ValueChanged<Setlist> onEditSetlist;

  /// Opens the setlist editor with its Scores list down.
  final ValueChanged<Setlist> onAddScores;
  final ValueChanged<Setlist> onShareSetlist;

  /// Opens a piece's score, or the whole setlist, in a new tab or in a
  /// window of its own; no item without them.
  final ValueChanged<Score>? onNewTab;
  final void Function(Score score, int? page)? onNewWindow;
  final ValueChanged<Setlist>? onNewSetlistTab;
  final ValueChanged<Setlist>? onNewSetlistWindow;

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
  /// The open piece's slot in the setlist as saved now; -1 once it was
  /// taken out of it.
  late int _openSlot = _setlist.slotFrom(widget.setlist, widget.slot);

  /// Selected slots in select mode; null outside it.
  Set<int>? _selected;

  late final _drag = DragSelect<int>(
    order: () => [for (final p in _visible(_pieces())) p.slot],
    selected: () => _selected,
    onStart: () => _setSelecting(true),
    onChange: (slots) => setState(() => _selected = slots),
  );
  String _query = '';

  /// Shows the open score's menu instead of the setlist.
  bool _onScore = false;
  ScoreFilters _filters = ScoreFilters.none;
  bool _filtersOpen = false;
  bool _editing = false;
  _Menu? _menu;

  /// The button the setlist's own ⋯ menu hangs from, while it is open.
  Rect? _setlistMenu;
  final _edits = ScoreEdits();

  /// The running order the slots kept here ([_selected], [_menu]) are of.
  late List<int> _order;

  /// Saving here: the open slot is set from the change itself.
  bool _saving = false;

  /// Back on the setlist as it was left (search, filters), but out of
  /// select mode and with no menu or panel open.
  @override
  void reopened() {
    _onScore = false;
    _menu = null;
    _setlistMenu = null;
    _selected = null;
    _editing = false;
    _filtersOpen = false;
    _showOpenPiece();
  }

  final _scroll = ScrollController();

  /// Room under the last row.
  static const _listEnd = 20.0;

  /// Once laid out, scrolls the open piece to the middle (unless a search
  /// or filter is on, which keeps its place).
  void _showOpenPiece() {
    if (_query.isNotEmpty || !_filters.isEmpty) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      final all = _pieces();
      final open = all.indexWhere((p) => p.slot == _openSlot);
      final position = _scroll.position;
      // Nothing to scroll: every piece is in view.
      if (open < 0 || position.maxScrollExtent <= 0) return;
      const bar = SetlistStepBar.spaceWithProgress;
      final view = position.viewportDimension;
      // The rows are all as tall; under them, the list's end and the bar.
      final row =
          (position.maxScrollExtent + view - _listEnd - bar) / all.length;
      final to = row * (open + 0.5) - (view - bar) / 2;
      position.jumpTo(to.clamp(0.0, position.maxScrollExtent));
    });
  }

  @override
  void initState() {
    super.initState();
    _order = _setlist.scoreIds;
    _showOpenPiece();
    Library.shared.addListener(_libraryChanged);
  }

  @override
  void didUpdateWidget(SetlistDropdown old) {
    super.didUpdateWidget(old);
    // The reader moved on to another piece, or reads the setlist as it was
    // changed since.
    if (widget.slot != old.slot || !identical(widget.setlist, old.setlist)) {
      // Its slot as saved now: the reader still counts by the order before
      // a change made here.
      _openSlot = _setlist.slotFrom(widget.setlist, widget.slot);
    }
  }

  @override
  void dispose() {
    Library.shared.removeListener(_libraryChanged);
    _scroll.dispose();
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
    if (!_inLibrary) {
      _selected = null;
      _editing = false;
      _menu = null;
    }
    // Changed elsewhere (Undo, the editor): follow the open piece.
    if (!_saving) {
      _openSlot = _setlist.slotNear(_openId, _openSlot);
      _followOrder();
      _leaveTrashed();
    }
    _order = _setlist.scoreIds;
    rebuildWhenShown();
    // Shut, it only knows the piece it was last shown on.
    if (!_saving && _changed && popoverShown) widget.onEdited(_openSlot);
  }

  /// Every playable piece, numbered in running order.
  List<SetlistPiece> _pieces() => [
    for (final (i, e) in _setlist.availableEntries.indexed)
      (slot: e.slot, score: _edits.of(e.score), number: i + 1),
  ];

  /// [all] narrowed by the filters and search.
  List<SetlistPiece> _visible(List<SetlistPiece> all) {
    final words = searchWords(_query);
    if (words.isEmpty && _filters.isEmpty) return all;
    final now = DateTime.now();
    return [
      for (final p in all)
        if (_filters.matches(p.score, now: now) && matchesWords(p.score, words))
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
    final size = ListPopoverPanel.sizeOf(
      context,
      widget.top,
      minWidth: SetlistDropdown.minWidth,
    );
    final all = _pieces();
    final pieces = _visible(all);
    final narrowed = pieces.length != all.length || _query.isNotEmpty;
    final selected = _selected;
    final open = all.indexWhere((p) => p.slot == _openSlot);
    final score = _openScore;
    final tabs = score == null || selected != null ? null : _tabs();
    final beside = size.width >= SetlistDropdown._tabsBeside;
    final progress = selected == null && !narrowed && open >= 0;
    final header = BrowseHeader(
      above: tabs == null || beside
          ? null
          : Padding(padding: const EdgeInsets.only(bottom: 10), child: tabs),
      heading: beside ? tabs : null,
      tools: selected == null,
      title: selected == null
          ? _setlist.name
          : l10n.browseSelectedCount(selected.length),
      count: selected == null ? pieces.length : null,
      action: _canRearrange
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
              trailing: _setlistButtons(),
            )
          : Row(mainAxisSize: MainAxisSize.min, children: _setlistButtons()),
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
    // The header stays at the top, progress and Previous / Next at the
    // bottom; a long running order scrolls between them.
    final list = ListPopoverPanel(
      top: widget.top,
      minWidth: SetlistDropdown.minWidth,
      controller: _scroll,
      pinHeader: true,
      footerSpace: progress
          ? SetlistStepBar.spaceWithProgress
          : ListPopoverPanel.defaultFooterSpace,
      header: header,
      list: SliverPadding(
        padding: const EdgeInsets.fromLTRB(
          ListPopoverPanel.pad,
          0,
          ListPopoverPanel.pad,
          _listEnd,
        ),
        sliver: SliverMainAxisGroup(
          slivers: [
            SetlistPieceRows(
              pieces: pieces,
              openSlot: _openSlot,
              selected: selected,
              drag: _canRearrange ? _drag : null,
              onTap: _tap,
              onMenu: (p, r) => _openMenu(r, ScoresMenuKind.actions, p),
              onReorder: selected != null && !narrowed
                  ? (from, to) => _reorder(all, from, to)
                  : null,
            ),
          ],
        ),
      ),
      footer: _footer(all, open, progress: progress),
      overlays: [
        ..._menuLayer(size),
        ..._setlistMenuLayer(size),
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
    final onScore = _onScore && score != null;
    // The setlist stays built under the score, to come back to as it was.
    return Stack(
      children: [
        Visibility(
          visible: !onScore,
          maintainState: true,
          child: ExcludeFocus(excluding: onScore, child: list),
        ),
        if (onScore) _scoreView(score, size),
      ],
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
        onEdit: _canEdit
            ? editFieldsOf(
                context,
                filters: () => _filters,
                onChange: _setFilters,
              )
            : null,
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
