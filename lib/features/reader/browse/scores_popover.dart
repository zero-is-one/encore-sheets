import 'dart:async';

import 'package:flutter/rendering.dart' show RenderAbstractViewport;
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/phone.dart';
import '../../../core/sample_data/sample_library.dart';
import '../../../core/widgets/kept_popover.dart';
import '../../../core/window_mode.dart';
import '../../library/widgets/library_picker.dart';
import '../../share/share_score_pdfs.dart';
import '../open_reader.dart';
import '../tabs/reader_tabs.dart';
import 'batch_edit_layer.dart';
import 'browse_controls.dart';
import 'browse_header.dart';
import 'browse_models.dart';
import 'delete_with_undo.dart';
import 'drag_select.dart';
import 'duplicate_score_action.dart';
import 'filters/edit_fields.dart';
import 'filters/filter_drawer.dart';
import 'filters/score_filter_drawer.dart';
import 'filters/score_filters.dart';
import 'floating_header.dart';
import 'list_popover_panel.dart';
import 'no_matches.dart';
import 'score_filter.dart';
import 'score_index_rail.dart';
import 'score_list.dart';
import 'score_sections.dart';
import 'score_selection.dart';
import 'scores_menu_layer.dart';
import 'select_bar.dart';
import 'select_header_actions.dart';

part 'scores_popover_actions.dart';

/// All scores (search, sort, filter chips and the score list) in a
/// popover under the toolbar's Scores button. Opening a
/// score replaces the reader with that score. Select mode adds checkboxes
/// (tapped, or dragged over: [DragSelect]) and a bar of batch actions (edit details, add to setlist, share,
/// delete), saved to the library.
class ScoresPopover extends StatefulWidget {
  const ScoresPopover({
    required this.current,
    required this.top,
    required this.onDismiss,
    required this.onEditMetadata,
    this.onEditSetlist,
    this.onNewTab,
    this.onNewWindow,
    this.inSetlist = false,
    super.key,
  });

  /// The score open in the reader.
  final Score current;

  /// [current] is being read as part of a setlist, so it isn't marked open
  /// here: the list only marks a score read on its own.
  final bool inSetlist;

  /// Distance from the top of the screen to the popover.
  final double top;
  final VoidCallback onDismiss;

  /// A row's ⋯ › Edit metadata: the reader closes this popover and opens
  /// the score's Metadata popup.
  final ValueChanged<Score> onEditMetadata;

  /// Add to setlist › New setlist with this: the reader closes this
  /// popover and opens the new setlist in the setlist editor.
  final ValueChanged<Setlist>? onEditSetlist;

  /// A row's menu › New tab: the reader opens the score in a new tab.
  final ValueChanged<Score>? onNewTab;

  /// A row's menu › New window: the reader opens the score in a window of
  /// its own, on a 0-based page (null: where it was left). No item without
  /// it.
  final void Function(Score score, int? page)? onNewWindow;

  @override
  State<ScoresPopover> createState() => _ScoresPopoverState();
}

class _ScoresPopoverState extends State<ScoresPopover> with ReopenAware {
  /// The filtered list and its sections, as last worked out.
  final _list = FilteredScores();

  /// Back as it was left (search, filters, scroll), but out of select
  /// mode and with no menu or panel open.
  @override
  void reopened() {
    _menu = null;
    _selected = null;
    _editing = false;
    _filtersOpen = false;
    if (_view.filters.justAdded case final added?
        when !identical(added, _shownAdded)) {
      _shownAdded = added;
      // "Show them" after an import: all of them, from the top.
      if (_query.isNotEmpty) _searchGeneration++;
      _query = '';
      if (_scroll.hasClients) _scroll.jumpTo(0);
    }
  }

  /// The import the list last opened on ([ScoreBrowse.showJustAdded]).
  Set<int>? _shownAdded;

  ({List<Score> scores, List<ScoreSection>? sections}) _filtered() {
    final view = _view;
    return _list.of(
      filters: view.filters,
      query: _query,
      sort: view.sort,
      ascending: view.ascending,
    );
  }

  String _query = '';

  /// Bumped to clear the search: the header starts afresh, its field shut.
  int _searchGeneration = 0;

  void _clearSearch() => setState(() {
    _query = '';
    _searchGeneration++;
  });

  /// Filters and sort: the current library's, kept per library.
  ScoreBrowse get _view => ScoreBrowse.of(Library.shared.current);
  bool _filtersOpen = false;

  ScoresMenu? _menu;

  void _closeMenu() => setState(() => _menu = null);

  /// Selected ids in select mode; null outside it.
  Set<int>? _selected;

  late final _drag = DragSelect<int>(
    order: () => [for (final s in _filtered().scores) s.id],
    selected: () => _selected,
    onStart: () => _setSelecting(true),
    onChange: (ids) => setState(() => _selected = ids),
  );

  /// The batch Edit details panel is open.
  bool _editing = false;
  final _edits = ScoreEdits();

  final _scroll = ScrollController();
  final _header = FloatingHeaderController();

  /// One key per list section, so the index rail can find where each starts.
  final List<GlobalKey> _sectionKeys = [];

  @override
  void initState() {
    super.initState();
    Library.shared.addListener(_libraryChanged);
  }

  /// Hidden, it waits to be shown again (the list is worked out afresh
  /// then, the library having moved on).
  void _libraryChanged() {
    // A sync may have erased some for good.
    bool gone(int id) => Library.shared.tryById(id) == null;
    if (_selected case final selected?) {
      selected.removeWhere(gone);
      if (selected.isEmpty) _editing = false;
    }
    if (_menu case final menu? when menu.scoreIds.any(gone)) _menu = null;
    rebuildWhenShown();
  }

  @override
  void dispose() {
    Library.shared.removeListener(_libraryChanged);
    _scroll.dispose();
    super.dispose();
  }

  /// Scrolls so section [i] starts at the top, its header pinned there.
  void _jumpToSection(int i, {bool settle = true}) {
    final sliver = _sectionKeys[i].currentContext?.findRenderObject();
    if (sliver == null || !_scroll.hasClients) return;
    final position = _scroll.position;
    final viewport = RenderAbstractViewport.of(sliver);
    final target = viewport
        .getOffsetToReveal(sliver, 0)
        .offset
        .clamp(0.0, position.maxScrollExtent);
    final there = (target - position.pixels).abs() < 0.5;
    if (!there) position.jumpTo(target);
    _header.hide();
    if (there) return;
    // Rows not built yet were estimated; once they are, jump again to land
    // exactly.
    if (settle) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => mounted ? _jumpToSection(i, settle: false) : null,
      );
    }
  }

  void _open(Score s) {
    if (_selected case final selected?) {
      setState(
        () => selected.contains(s.id)
            ? selected.remove(s.id)
            : selected.add(s.id),
      );
      return;
    }
    if (s.id == widget.current.id && !widget.inSetlist) {
      ReaderTabs.shared.fill();
      widget.onDismiss();
      return;
    }
    // Picked from the whole library, so it's read outside any setlist.
    replaceReader(context, s);
  }

  void _setFilters(ScoreFilters f) => setState(() => _view.filters = f);

  void _closeFilters() => setState(() => _filtersOpen = false);

  void _setSelecting(bool on, [Score? first]) => setState(() {
    _selected = on ? {?first?.id} : null;
    _menu = null;
    _editing = false;
  });

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    // Asked here: inside the panel, the screen is said to be its size.
    final phone = PhoneScreen.upright(context);
    final size = ListPopoverPanel.sizeOf(context, widget.top);
    final (:scores, :sections) = _filtered();
    final indexed = sections != null && sections.isNotEmpty;
    while (_sectionKeys.length < (sections?.length ?? 0)) {
      _sectionKeys.add(GlobalKey());
    }
    final selected = _selected;
    final active = scoreActiveFilters(
      l10n: l10n,
      filters: _view.filters,
      onChange: _setFilters,
    );
    return ListPopoverPanel(
      top: widget.top,
      controller: _scroll,
      headerController: _header,
      railWidth: ScoreIndexRail.width,
      rail: indexed
          ? ScoreIndexRail(
              letters: railLetters([for (final s in sections) s.letter]),
              available: {for (final s in sections) s.letter},
              reversed: !_view.ascending,
              onLetter: (l) => _jumpToSection(
                sectionForLetter(sections, l, ascending: _view.ascending),
              ),
            )
          : null,
      header: BrowseHeader(
        key: ValueKey(_searchGeneration),
        above: LibraryPicker(
          onShareList: Library.shared.visibleScores.isEmpty
              ? null
              : () => _shareList(scores),
        ),
        phone: phone,
        tools: selected == null,
        title: selected == null
            ? l10n.browseScoresTitle
            : l10n.browseSelectedCount(selected.length),
        count: selected == null ? scores.length : null,
        sort: SortChoice.scores(_view, () => setState(() {})).menu(icon: phone),
        action: SelectHeaderActions(
          inMenu: phone,
          selecting: selected != null,
          onSelect: _setSelecting,
          onSelectAll: () =>
              setState(() => selected?.addAll([for (final s in scores) s.id])),
          allSelected:
              selected != null &&
              scores.isNotEmpty &&
              scores.every((s) => selected.contains(s.id)),
          onSelectNone: () => setState(() => selected?.clear()),
        ),
        searchHint: l10n.browseSearchScoresHint,
        onSearch: (q) => setState(() => _query = q),
        onFilters: () => setState(() => _filtersOpen = true),
        filtersOpen: _filtersOpen,
        activeFilters: active,
        onClearFilters: () => _setFilters(ScoreFilters.none),
      ),
      list: scores.isEmpty && (_query.isNotEmpty || active.isNotEmpty)
          ? NoMatches(
              title: _query.isNotEmpty
                  ? l10n.browseNoScoresMatch(_query)
                  : l10n.browseNoScoresMatchFilters,
              filters: active,
              onClearSearch: _query.isEmpty ? null : _clearSearch,
              onClearFilters: active.isEmpty
                  ? null
                  : () => _setFilters(ScoreFilters.none),
            )
          : ScoreList(
              scores: scores,
              stacked: phone,
              padding: ListPopoverPanel.pad,
              sections: sections,
              sectionKeys: _sectionKeys,
              endInset: indexed ? 10 : 0,
              openId: widget.inSetlist ? null : widget.current.id,
              selected: selected,
              wrapRow: WindowMode.scoreWindow
                  ? null
                  : (s, row) =>
                        DragSelectRow(drag: _drag, id: s.id, child: row),
              onOpen: _open,
              // Elsewhere, holding a row selects it ([_drag]).
              onLongPress: !WindowMode.scoreWindow
                  ? null
                  : (s, r) => setState(
                      () => _menu = (
                        anchor: r,
                        scoreIds: [s.id],
                        kind: ScoresMenuKind.actions,
                      ),
                    ),
              onMenu: (s, r) => setState(
                () => _menu = (
                  anchor: r,
                  scoreIds: [s.id],
                  kind: ScoresMenuKind.actions,
                ),
              ),
            ),
      footer: selected == null || selected.isEmpty
          ? null
          : SelectBar(
              count: selected.length,
              onEdit: () => setState(() => _editing = true),
              onAddTo: (r) => setState(
                () => _menu = (
                  anchor: r,
                  scoreIds: selected.toList(),
                  kind: ScoresMenuKind.addTo,
                ),
              ),
              onDelete: () => setState(() {
                trashScoresWithUndo(context, selected);
                _selected = null;
              }),
              onShare: () => unawaited(
                shareScores(context, [
                  for (final id in selected) scoreById(id),
                ]),
              ),
            ),
      overlays: [
        ..._openMenu(size.width, size.height),
        if (_editing && selected != null) ..._batchEditor(size, selected),
        if (_filtersOpen) ..._filterDrawer(size, scores.length),
      ],
    );
  }

  List<Widget> _openMenu(double width, double height) {
    final menu = _menu;
    final box = context.findRenderObject() as RenderBox?;
    if (menu == null || box == null) return const [];
    return scoresMenuLayer(
      menu: menu,
      box: box,
      width: width,
      height: height,
      onClose: _closeMenu,
      // Back to the row's menu, or to the selected rows.
      onBack: _selected != null
          ? _closeMenu
          : () => setState(
              () => _menu = (
                anchor: menu.anchor,
                scoreIds: menu.scoreIds,
                kind: ScoresMenuKind.actions,
              ),
            ),
      onAddTo: (id) => setState(
        () => _menu = (
          anchor: menu.anchor,
          scoreIds: [id],
          kind: ScoresMenuKind.addTo,
        ),
      ),
      onLibraries: (id) => setState(
        () => _menu = (
          anchor: menu.anchor,
          scoreIds: [id],
          kind: ScoresMenuKind.libraries,
        ),
      ),
      onEditMetadata: (id) => widget.onEditMetadata(scoreById(id)),
      onNewSetlist: widget.onEditSetlist,
      // Open always starts on the first page; the preview is to look.
      onOpen: (id) => replaceReader(context, scoreById(id), page: 0),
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
      onSelect: (id) => _setSelecting(true, scoreById(id)),
      onDelete: (id) {
        _closeMenu();
        trashScoresWithUndo(context, {id});
      },
    );
  }

  /// The batch Edit details panel, centered over a dimmed panel.
  List<Widget> _batchEditor(Size size, Set<int> selected) => batchEditLayer(
    size: size,
    ids: selected,
    edits: _edits,
    onClose: () => setState(() => _editing = false),
  );
}
