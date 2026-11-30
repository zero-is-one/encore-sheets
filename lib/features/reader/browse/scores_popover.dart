import 'package:flutter/rendering.dart' show RenderAbstractViewport;
import 'package:material_ui/material_ui.dart';

import '../../../core/sample_data/sample_library.dart';
import '../../../core/widgets/app_toast.dart';
import '../../import/import_actions.dart';
import '../../import/scan/scan_screen.dart';
import '../../import/widgets/import_menu.dart';
import '../open_reader.dart';
import '../settings/app_prefs.dart';
import 'batch_edit_panel.dart';
import 'browse_header.dart';
import 'browse_models.dart';
import 'list_popover_panel.dart';
import 'popover_controls.dart';
import 'score_filter.dart';
import 'score_index_rail.dart';
import 'score_list.dart';
import 'score_sections.dart';
import 'score_selection.dart';
import 'scores_menu_layer.dart';
import 'select_bar.dart';
import 'select_header_actions.dart';

/// All scores (search, import, sort, filter chips and the score list, full
/// or compact) in a popover under the toolbar's Scores button. Opening a
/// score replaces the reader with that score. Select mode adds checkboxes
/// and a bar of batch actions (edit details, add to setlist, share,
/// delete), saved to the library.
class ScoresPopover extends StatefulWidget {
  const ScoresPopover({
    required this.current,
    required this.top,
    required this.onDismiss,
    super.key,
  });

  /// The score open in the reader.
  final Score current;

  /// Distance from the top of the screen to the popover.
  final double top;
  final VoidCallback onDismiss;

  @override
  State<ScoresPopover> createState() => _ScoresPopoverState();
}

class _ScoresPopoverState extends State<ScoresPopover> {
  String _query = '';
  String _chip = 'All';
  ScoreSort _sort = ScoreSort.recent;
  ListLayout _layout = ListLayout.list;
  Set<int> get _favorites => {
    for (final s in Library.shared.scores)
      if (s.favorite) s.id,
  };

  ScoresMenu? _menu;

  /// Selected ids in select mode; null outside it.
  Set<int>? _selected;

  /// The batch Edit details panel is open.
  bool _editing = false;
  final _edits = ScoreEdits();

  final _scroll = ScrollController();

  /// One key per list section, so the index rail can find where each starts.
  final List<GlobalKey> _sectionKeys = [];

  @override
  void initState() {
    super.initState();
    Library.shared.addListener(_libraryChanged);
  }

  void _libraryChanged() => setState(() {});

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
    if ((target - position.pixels).abs() < 0.5) return;
    position.jumpTo(target);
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
    if (s.id == widget.current.id) {
      widget.onDismiss();
      return;
    }
    // Picked from the whole library, so it's read outside any setlist.
    replaceReader(context, s);
  }

  void _setSelecting(bool on) => setState(() {
    _selected = on ? {} : null;
    _menu = null;
    _editing = false;
  });

  Future<void> _import(ImportSource source) async {
    if (Restrictions.shared.locks(Restriction.importShare)) {
      return showAppToast(context, 'Imports are locked by Restrictions');
    }
    switch (source) {
      case ImportSource.scan:
        await ScanScreen.open(context);
      case ImportSource.catalog:
        await openCatalog();
      case ImportSource.files || ImportSource.cloud:
        await _imported(importFromFiles());
    }
  }

  /// Waits for [scores] to import, then opens the only one, or names how
  /// many were added.
  Future<void> _imported(Future<List<Score>> scores) async {
    final List<Score> added;
    try {
      added = await scores;
    } on Object catch (e) {
      if (mounted) showAppToast(context, 'Import failed: $e');
      return;
    }
    if (!mounted || added.isEmpty) return;
    if (added.length == 1) return replaceReader(context, added.first);
    showAppToast(context, 'Added ${added.length} scores');
  }

  @override
  Widget build(BuildContext context) {
    final size = ListPopoverPanel.sizeOf(context, widget.top);
    final scores = filterScores(
      chip: _chip,
      query: _query,
      sort: _sort,
      from: _edits.visible(Library.shared.scores),
    );
    final sections = scoreSections(scores, _sort);
    final indexed = sections != null && sections.isNotEmpty;
    while (_sectionKeys.length < (sections?.length ?? 0)) {
      _sectionKeys.add(GlobalKey());
    }
    final selected = _selected;
    return ListPopoverPanel(
      top: widget.top,
      controller: _scroll,
      railWidth: ScoreIndexRail.width,
      rail: indexed
          ? ScoreIndexRail(
              available: {for (final s in sections) s.letter},
              onLetter: (l) => _jumpToSection(sectionForLetter(sections, l)),
            )
          : null,
      header: BrowseHeader(
        title: selected == null ? 'Scores' : '${selected.length} selected',
        count: selected == null ? scores.length : null,
        sort: _sort,
        layout: _layout,
        chip: _chip,
        onSort: (s) => setState(() => _sort = s),
        onLayout: (l) => setState(() => _layout = l),
        onChip: (c) => setState(() => _chip = c),
        action: SelectHeaderActions(
          selecting: selected != null,
          onSelect: _setSelecting,
          onSelectAll: () =>
              setState(() => selected?.addAll([for (final s in scores) s.id])),
          import: PopoverCreateButton(
            label: 'Import',
            onTap: (r) => setState(
              () => _menu = (anchor: r, scoreIds: null, actions: false),
            ),
          ),
        ),
        search: PopoverSearchField(
          hint: 'Search title, composer, tag…',
          onSearch: (q) => setState(() => _query = q),
        ),
      ),
      list: ScoreList(
        scores: scores,
        layout: _layout,
        padding: ListPopoverPanel.pad,
        sections: sections,
        sectionKeys: _sectionKeys,
        endInset: indexed ? 10 : 0,
        favorites: _favorites,
        selected: selected,
        onOpen: _open,
        onMenu: (s, r) => setState(
          () => _menu = (anchor: r, scoreIds: [s.id], actions: true),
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
                  actions: false,
                ),
              ),
              onDelete: () => setState(() {
                _edits.delete(selected);
                _selected = null;
              }),
            ),
      overlays: [
        ..._openMenu(size.width, size.height),
        if (_editing && selected != null) ..._batchEditor(size, selected),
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
      favorites: _favorites,
      onImport: _import,
      onTemplate: (t) => _imported(createFromTemplate(t).then((s) => [s])),
      onClose: () => setState(() => _menu = null),
      onFavorite: (id) {
        Library.shared.toggleFavorite(id);
        setState(() => _menu = null);
      },
      onAddTo: (id) => setState(
        () => _menu = (anchor: menu.anchor, scoreIds: [id], actions: false),
      ),
    );
  }

  /// The batch Edit details panel, centered over a dimmed panel.
  List<Widget> _batchEditor(Size size, Set<int> selected) {
    void close() => setState(() => _editing = false);
    return [
      Positioned(
        left: 0,
        top: 0,
        width: size.width,
        height: size.height,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: close,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: const Color(0x99000000),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Center(
              child: GestureDetector(
                onTap: () {},
                child: BatchEditPanel(
                  scores: [for (final id in selected) _edits.of(scoreById(id))],
                  edits: _edits,
                  onCancel: close,
                  onSave: (edit) => setState(() {
                    _edits.apply(selected, edit);
                    _editing = false;
                  }),
                ),
              ),
            ),
          ),
        ),
      ),
    ];
  }
}
