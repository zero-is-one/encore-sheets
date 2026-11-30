import 'dart:math' as math;

import 'package:flutter/rendering.dart' show RenderAbstractViewport;
import 'package:material_ui/material_ui.dart';

import '../../../core/sample_data/sample_library.dart';
import '../open_reader.dart';
import '../widgets/score_menus.dart';
import 'browse_header.dart';
import 'browse_models.dart';
import 'list_popover_panel.dart';
import 'popover_controls.dart';
import 'score_filter.dart';
import 'score_index_rail.dart';
import 'score_list.dart';
import 'score_row_menu.dart';
import 'score_sections.dart';

/// All scores (search, import, sort, filter chips and the score list, full
/// or compact) in a popover under the toolbar's Scores button. Opening a
/// score replaces the reader with that score.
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
  final Set<int> _favorites = {
    for (final s in sampleScores)
      if (s.favorite) s.id,
  };

  /// Open menu, anchored to the button that opened it: the import menu (no
  /// scoreId), a row's ⋯ menu (actions), or "add to setlist" for a score.
  ({Rect anchor, int? scoreId, bool actions})? _menu;

  final _scroll = ScrollController();

  /// One key per list section, so the index rail can find where each starts.
  final List<GlobalKey> _sectionKeys = [];

  @override
  void dispose() {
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
    if (s.id == widget.current.id) {
      widget.onDismiss();
      return;
    }
    // Picked from the whole library, so it's read outside any setlist.
    replaceReader(context, s);
  }

  @override
  Widget build(BuildContext context) {
    final size = ListPopoverPanel.sizeOf(context, widget.top);
    final scores = filterScores(chip: _chip, query: _query, sort: _sort);
    final sections = scoreSections(scores, _sort);
    final indexed = sections != null && sections.isNotEmpty;
    while (_sectionKeys.length < (sections?.length ?? 0)) {
      _sectionKeys.add(GlobalKey());
    }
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
        title: 'Scores',
        count: scores.length,
        sort: _sort,
        layout: _layout,
        chip: _chip,
        onSort: (s) => setState(() => _sort = s),
        onLayout: (l) => setState(() => _layout = l),
        onChip: (c) => setState(() => _chip = c),
        action: PopoverCreateButton(
          label: 'Import',
          onTap: (r) => setState(
            () => _menu = (anchor: r, scoreId: null, actions: false),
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
        onOpen: _open,
        onMenu: (s, r) =>
            setState(() => _menu = (anchor: r, scoreId: s.id, actions: true)),
      ),
      overlays: _openMenu(size.width, size.height),
    );
  }

  /// The open menu: the import menu beside the Import button, to the
  /// panel's right; "add to setlist" right-aligned under (or above) its
  /// button, inside the panel ([width] × [height]).
  List<Widget> _openMenu(double width, double height) {
    final menu = _menu;
    final box = context.findRenderObject() as RenderBox?;
    if (menu == null || box == null) return const [];
    void close() => setState(() => _menu = null);
    final topLeft = box.globalToLocal(menu.anchor.topLeft);
    final bottomRight = box.globalToLocal(menu.anchor.bottomRight);
    final scoreId = menu.scoreId;
    final Positioned placed;
    if (scoreId == null) {
      const menuWidth = 260.0;
      placed = Positioned(
        // Beside the button, or as far right as the screen allows.
        left: math.min(
          bottomRight.dx + 12,
          math.max(8, box.size.width - menuWidth - 8),
        ),
        top: topLeft.dy,
        child: ImportMenu(onPick: close),
      );
    } else {
      // Right-aligned under its button, or above it near the bottom.
      final menuWidth = menu.actions ? ScoreRowMenu.width : 280.0;
      final menuHeight = menu.actions ? ScoreRowMenu.height : 330.0;
      final below = bottomRight.dy + 8 + menuHeight <= height;
      final favorite = _favorites.contains(scoreId);
      placed = Positioned(
        left: (bottomRight.dx - menuWidth).clamp(
          8,
          math.max(8, width - menuWidth - 8),
        ),
        top: below ? bottomRight.dy + 8 : null,
        bottom: below ? null : height - topLeft.dy + 8,
        child: menu.actions
            ? ScoreRowMenu(
                score: scoreById(scoreId),
                favorite: favorite,
                onFavorite: () => setState(() {
                  favorite
                      ? _favorites.remove(scoreId)
                      : _favorites.add(scoreId);
                  _menu = null;
                }),
                // The setlist picker takes the menu's place.
                onAddTo: () => setState(
                  () => _menu = (
                    anchor: menu.anchor,
                    scoreId: scoreId,
                    actions: false,
                  ),
                ),
              )
            : AddToSetlistMenu(scoreIds: [scoreId], onDone: close),
      );
    }
    return [
      Positioned.fill(
        child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: close),
      ),
      placed,
    ];
  }
}
