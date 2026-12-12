import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart' show RenderAbstractViewport;
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../library/categories/categories_dialog.dart';
import '../../reader/browse/below_header.dart';
import '../../reader/browse/browse_controls.dart';
import '../../reader/browse/browse_header.dart';
import '../../reader/browse/browse_models.dart';
import '../../reader/browse/filters/filter_drawer.dart';
import '../../reader/browse/filters/score_filter_drawer.dart';
import '../../reader/browse/filters/score_filters.dart';
import '../../reader/browse/score_filter.dart';
import '../../reader/browse/score_index_rail.dart';
import '../../reader/browse/score_list.dart';
import '../../reader/browse/score_sections.dart';
import '../setlist_editor_model.dart';

/// Whether drags start on press (mouse) rather than on long press (touch).
bool get _pointerDrag => switch (defaultTargetPlatform) {
  TargetPlatform.windows ||
  TargetPlatform.macOS ||
  TargetPlatform.linux => true,
  _ => false,
};

/// The setlist editor's Scores list: the Scores popover's list (heading
/// and count, sort, search, Filters with tag groups, letter sections and
/// the index rail), sharing its sort and filters. Each row ends in + to
/// add the score, or its place in the order ("#3"), which takes it out
/// again. Tapping a row adds it too; with [draggable], rows drag into the
/// running order. [onDone] shows a Done button (the narrow layout's
/// bottom sheet).
class ScorePickerPane extends StatefulWidget {
  const ScorePickerPane({
    required this.model,
    this.draggable = true,
    this.onDone,
    super.key,
  });

  final SetlistEditorModel model;
  final bool draggable;
  final VoidCallback? onDone;

  @override
  State<ScorePickerPane> createState() => _ScorePickerPaneState();
}

class _ScorePickerPaneState extends State<ScorePickerPane> {
  static const _pad = 16.0;

  String _query = '';
  bool _filtersOpen = false;
  final _scroll = ScrollController();
  final _headerHeight = HeaderHeight();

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

  /// The list and its sections, worked out again only when the search,
  /// filters, sort or library changed: not for a tap, a reorder or a
  /// layout.
  final _list = FilteredScores();

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    // Rows pick their layout from the screen width; here that is the
    // pane's.
    builder: (context, c) => MediaQuery(
      data: MediaQuery.of(context).copyWith(size: c.biggest),
      child: ListenableBuilder(
        listenable: widget.model,
        builder: (context, _) => _pane(context, c.biggest),
      ),
    ),
  );

  Widget _pane(BuildContext context, Size size) {
    final l10n = context.l10n;
    final view = _view;
    final (:scores, :sections) = _list.of(
      filters: view.filters,
      query: _query,
      sort: view.sort,
      ascending: view.ascending,
    );
    final indexed = sections != null && sections.isNotEmpty;
    while (_sectionKeys.length < (sections?.length ?? 0)) {
      _sectionKeys.add(GlobalKey());
    }
    return Stack(
      children: [
        Positioned.fill(
          child: CustomScrollView(
            controller: _scroll,
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(_pad, 16, _pad, 12),
                sliver: SliverToBoxAdapter(
                  child: ReportHeaderHeight(
                    into: _headerHeight,
                    child: _header(l10n, scores.length),
                  ),
                ),
              ),
              if (scores.isEmpty && _query.isNotEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      l10n.setlistNoMatches(_query),
                      textAlign: TextAlign.center,
                      style: EncoreText.sans(
                        size: TextSize.callout,
                        color: EncoreColors.textMuted,
                      ),
                    ),
                  ),
                ),
              ScoreList(
                scores: scores,
                padding: _pad - 8,
                sections: sections,
                sectionKeys: _sectionKeys,
                endInset: indexed ? ScoreIndexRail.width : 0,
                onOpen: (s) {
                  if (!widget.model.contains(s.id)) widget.model.add(s.id);
                },
                trailing: (s) => _AddButton(score: s, model: widget.model),
                wrapRow: widget.draggable ? _draggable : null,
              ),
            ],
          ),
        ),
        // After the list, so its header is laid out (and measured) first.
        if (indexed)
          PositionedDirectional(
            end: 4,
            width: ScoreIndexRail.width,
            top: 16,
            bottom: 16,
            child: BelowHeader(
              from: _headerHeight,
              gap: 8,
              child: ScoreIndexRail(
                letters: railLetters([for (final s in sections) s.letter]),
                available: {for (final s in sections) s.letter},
                reversed: !_view.ascending,
                onLetter: (l) => _jumpToSection(
                  sectionForLetter(sections, l, ascending: _view.ascending),
                ),
              ),
            ),
          ),
        if (_filtersOpen) ..._filterDrawer(l10n, size, scores.length),
      ],
    );
  }

  Widget _header(AppLocalizations l10n, int count) => BrowseHeader(
    title: l10n.browseScoresTitle,
    count: count,
    sort: SortChoice.scores(_view, () => setState(() {})).menu(),
    action: switch (widget.onDone) {
      final done? => Padding(
        padding: const EdgeInsetsDirectional.only(start: 6),
        child: AmberButton(
          label: l10n.commonDone,
          height: 32,
          radius: 10,
          fontSize: 12.5,
          onTap: done,
        ),
      ),
      null => const SizedBox.shrink(),
    },
    searchHint: l10n.browseSearchScoresHint,
    onSearch: (q) => setState(() => _query = q),
    onFilters: () => setState(() => _filtersOpen = true),
    filtersOpen: _filtersOpen,
    activeFilters: scoreActiveFilters(
      l10n: l10n,
      filters: _view.filters,
      onChange: _setFilters,
    ),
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
          onManageCategories: switch (Library.shared.categoriesLibrary) {
            final lib? => () => showCategoriesDialog(context, lib.uid),
            null => null,
          },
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

  /// [row] as a drag into the running order; the drag data is the id.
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
    return _pointerDrag
        ? Draggable<int>(
            data: s.id,
            feedback: feedback,
            childWhenDragging: faded,
            child: row,
          )
        : LongPressDraggable<int>(
            data: s.id,
            feedback: feedback,
            childWhenDragging: faded,
            child: row,
          );
  }
}

/// A row's end: + adds the score; once it's in the order, its place
/// ("✓ #3"), which takes it out again.
class _AddButton extends StatelessWidget {
  const _AddButton({required this.score, required this.model});

  final Score score;
  final SetlistEditorModel model;

  @override
  Widget build(BuildContext context) {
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
        onTap: () => model.add(score.id),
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
          constraints: const BoxConstraints(minWidth: 36),
          padding: const EdgeInsets.symmetric(horizontal: 9),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: 3,
            children: [
              const AppIcon(
                TablerIcons.check,
                size: 12,
                color: EncoreColors.amber,
              ),
              Text(
                l10n.setlistPosition(at),
                style: EncoreText.sans(
                  size: TextSize.footnote,
                  weight: FontWeight.w600,
                  color: EncoreColors.amber,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Opens [ScorePickerPane] in a dark bottom sheet (narrow layout).
Future<void> showScorePickerSheet(
  BuildContext context,
  SetlistEditorModel model,
) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  backgroundColor: Colors.transparent,
  barrierColor: EncoreColors.scrim,
  builder: (context) => SizedBox(
    height: MediaQuery.sizeOf(context).height * 0.8,
    child: FrostedPanel(
      radius: 24,
      padding: EdgeInsets.zero,
      child: Material(
        color: Colors.transparent,
        child: ScorePickerPane(
          model: model,
          draggable: false,
          onDone: () => Navigator.of(context).pop(),
        ),
      ),
    ),
  ),
);
