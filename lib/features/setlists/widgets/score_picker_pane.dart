import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart' show RenderAbstractViewport;
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/app_toast.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../library/widgets/library_picker.dart';
import '../../reader/browse/browse_controls.dart';
import '../../reader/browse/browse_header.dart';
import '../../reader/browse/browse_models.dart';
import '../../reader/browse/filters/edit_fields.dart';
import '../../reader/browse/filters/filter_drawer.dart';
import '../../reader/browse/filters/filter_header_controls.dart';
import '../../reader/browse/filters/score_filter_drawer.dart';
import '../../reader/browse/filters/score_filters.dart';
import '../../reader/browse/floating_header.dart';
import '../../reader/browse/list_popover_panel.dart';
import '../../reader/browse/no_matches.dart';
import '../../reader/browse/score_filter.dart';
import '../../reader/browse/score_index_rail.dart';
import '../../reader/browse/score_list.dart';
import '../../reader/browse/score_sections.dart';
import '../setlist_editor_model.dart';
import 'next_score_row.dart';

/// Whether a drag in any direction picks a row up (mouse). By touch, up and
/// down scrolls the list: rows are picked up sideways or by a long press.
bool get _pointerDrag => switch (defaultTargetPlatform) {
  TargetPlatform.windows ||
  TargetPlatform.macOS ||
  TargetPlatform.linux => true,
  _ => false,
};

/// The setlist editor's Scores dropdown: the Scores popover's list (library
/// picker, count, sort, search, Filters, letter sections and the index
/// rail) in the same panel, sharing its sort and filters. Each row starts
/// with + to add the score, or its place in the order ("#3"), which takes it
/// out again. Tapping a row adds it too. It stays open while adding.
///
/// With [beside], the running order shows next to it: rows drag into it.
/// Without (a narrow window, where this covers the order), it says where
/// scores go in, and a toast confirms each one.
///
/// It sizes itself to the MediaQuery's size, like the popover.
class ScorePickerPane extends StatefulWidget {
  const ScorePickerPane({required this.model, this.beside = true, super.key});

  final SetlistEditorModel model;
  final bool beside;

  @override
  State<ScorePickerPane> createState() => _ScorePickerPaneState();
}

class _ScorePickerPaneState extends State<ScorePickerPane> {
  String _query = '';
  bool _filtersOpen = false;
  final _scroll = ScrollController();
  final _headerAway = FloatingHeaderController();

  /// Bumped to clear the search: the header starts afresh, its field shut.
  int _searchGeneration = 0;

  /// One key per list section, so the index rail can find where each starts.
  final List<GlobalKey> _sectionKeys = [];

  /// The Scores popover's filters and sort for the current library.
  ScoreBrowse get _view => ScoreBrowse.of(Library.shared.current);

  @override
  void initState() {
    super.initState();
    Library.shared.addListener(_changed);
  }

  void _changed() => setState(() {});

  @override
  void dispose() {
    Library.shared.removeListener(_changed);
    _scroll.dispose();
    super.dispose();
  }

  void _clearSearch() => setState(() {
    _query = '';
    _searchGeneration++;
  });

  void _add(Score s) {
    final undo = widget.model.add(s.id);
    if (widget.beside) return;
    showUndoToast(
      context,
      context.l10n.setlistScoreAdded(s.title),
      undo,
      about: widget.model,
    );
  }

  void _setFilters(ScoreFilters f) => setState(() => _view.filters = f);

  /// Scrolls so section [i] starts at the top, its header pinned there.
  void _jumpToSection(int i, {bool settle = true}) {
    final sliver = _sectionKeys[i].currentContext?.findRenderObject();
    if (sliver == null || !_scroll.hasClients) return;
    final position = _scroll.position;
    final target = RenderAbstractViewport.of(sliver)
        .getOffsetToReveal(sliver, 0)
        .offset
        .clamp(0.0, position.maxScrollExtent);
    final there = (target - position.pixels).abs() < 0.5;
    if (!there) position.jumpTo(target);
    _headerAway.hide();
    if (there) return;
    // Rows not built yet were estimated; once they are, jump again to land
    // exactly.
    if (settle) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => mounted ? _jumpToSection(i, settle: false) : null,
      );
    }
  }

  /// The list and its sections, worked out again only when the search,
  /// filters, sort or library changed: not for a tap, a reorder or a
  /// layout.
  final _list = FilteredScores();

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.model,
    builder: (context, _) => _panel(context),
  );

  Widget _panel(BuildContext context) {
    final l10n = context.l10n;
    final view = _view;
    final size = ListPopoverPanel.sizeOf(context, 0);
    final (:scores, :sections) = _list.of(
      filters: view.filters,
      query: _query,
      sort: view.sort,
      ascending: view.ascending,
    );
    // A keyboard may leave little: the list and its search come first.
    final height = MediaQuery.heightOf(context);
    final indexed = height >= 260 && sections != null && sections.isNotEmpty;
    while (_sectionKeys.length < (sections?.length ?? 0)) {
      _sectionKeys.add(GlobalKey());
    }
    final active = scoreActiveFilters(
      l10n: l10n,
      filters: view.filters,
      onChange: _setFilters,
    );
    return ListPopoverPanel(
      top: 0,
      controller: _scroll,
      headerController: _headerAway,
      railWidth: ScoreIndexRail.width,
      rail: indexed
          ? ScoreIndexRail(
              letters: railLetters([for (final s in sections) s.letter]),
              available: {for (final s in sections) s.letter},
              reversed: !view.ascending,
              onLetter: (l) => _jumpToSection(
                sectionForLetter(sections, l, ascending: view.ascending),
              ),
            )
          : null,
      header: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _header(l10n, scores.length, active),
          if (!widget.beside) ...[
            const SizedBox(height: 8),
            NextScoreBar(model: widget.model),
          ],
        ],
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
              padding: ListPopoverPanel.pad,
              sections: sections,
              sectionKeys: _sectionKeys,
              endInset: indexed ? 10 : 0,
              onOpen: (s) {
                if (!widget.model.contains(s.id)) _add(s);
              },
              leading: (s) => _AddButton(
                score: s,
                model: widget.model,
                onAdd: () => _add(s),
              ),
              wrapRow: widget.beside ? _draggable : null,
            ),
      overlays: [if (_filtersOpen) ..._filterDrawer(l10n, size, scores.length)],
    );
  }

  Widget _header(AppLocalizations l10n, int count, List<ActiveFilter> active) =>
      BrowseHeader(
        key: ValueKey(_searchGeneration),
        above: MediaQuery.heightOf(context) < 200
            ? null
            : const LibraryPicker(),
        title: l10n.browseScoresTitle,
        count: count,
        sort: SortChoice.scores(_view, () => setState(() {})).menu(),
        action: const SizedBox.shrink(),
        searchHint: l10n.browseSearchScoresHint,
        onSearch: (q) => setState(() => _query = q),
        onFilters: () => setState(() => _filtersOpen = true),
        filtersOpen: _filtersOpen,
        activeFilters: active,
        onClearFilters: () => _setFilters(ScoreFilters.none),
      );

  List<Widget> _filterDrawer(AppLocalizations l10n, Size size, int matching) =>
      filterDrawerLayer(
        panel: size,
        sections: scoreFilterSections(
          l10n: l10n,
          scores: Library.shared.visibleScores,
          filters: _view.filters,
          onChange: _setFilters,
          categories: Library.shared.visibleCategories,
          onEdit: editFieldsOf(
            context,
            filters: () => _view.filters,
            onChange: _setFilters,
          ),
        ),
        active: scoreActiveFilters(
          l10n: l10n,
          filters: _view.filters,
          onChange: _setFilters,
        ),
        showLabel: l10n.browseFilterShowScores(matching),
        onReset: _view.filters.isEmpty
            ? null
            : () => _setFilters(ScoreFilters.none),
        onClose: () => setState(() => _filtersOpen = false),
      );

  /// [row] as a drag into the running order; the drag data is the id. By
  /// touch it starts sideways, towards the order, or with a long press.
  Widget _draggable(Score s, Widget row) {
    final feedback = Material(
      color: Colors.transparent,
      child: FrostedPanel(
        width: 280,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Text(
          s.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: EncoreText.sans(
            size: TextSize.callout,
            weight: FontWeight.w600,
          ),
        ),
      ),
    );
    final faded = Opacity(opacity: 0.4, child: row);
    return Draggable<int>(
      data: s.id,
      affinity: _pointerDrag ? null : Axis.horizontal,
      feedback: feedback,
      childWhenDragging: faded,
      child: _pointerDrag
          ? row
          : LongPressDraggable<int>(
              data: s.id,
              feedback: feedback,
              childWhenDragging: faded,
              child: row,
            ),
    );
  }
}

/// A row's start: + adds the score; once it's in the order, its place
/// ("#3"), which takes it out again. Both take the same width, so titles
/// line up and stay put.
class _AddButton extends StatelessWidget {
  const _AddButton({
    required this.score,
    required this.model,
    required this.onAdd,
  });

  final Score score;
  final SetlistEditorModel model;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsetsDirectional.only(end: 10),
    child: SizedBox(width: 44, child: Center(child: _button(context))),
  );

  Widget _button(BuildContext context) {
    final l10n = context.l10n;
    final at = model.positionOf(score.id);
    if (at == null) {
      return RoundIconButton(
        tooltip: l10n.setlistAddTo,
        key: ValueKey('add-${score.id}'),
        size: 36,
        iconSize: 14,
        icon: TablerIcons.plus,
        background: EncoreColors.fillRaised,
        onTap: onAdd,
      );
    }
    return Tooltip(
      message: l10n.setlistTakeOut,
      child: Tap(
        key: ValueKey('added-${score.id}'),
        onTap: () => model.removeScore(score.id),
        radius: 18,
        color: EncoreColors.amber.withValues(alpha: 0.15),
        child: Container(
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 6),
          alignment: Alignment.center,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              l10n.setlistPosition(at),
              style: EncoreText.sans(
                size: TextSize.footnote,
                weight: FontWeight.w600,
                color: EncoreColors.amber,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
