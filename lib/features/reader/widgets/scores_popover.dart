import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/sample_data/sample_library.dart';
import '../../library/library_filter.dart';
import '../../library/library_view.dart';
import '../../library/widgets/library_menus.dart';
import '../../library/widgets/score_collection.dart';
import '../../library/widgets/scores_header.dart';
import '../reader_screen.dart';
import 'list_popover_panel.dart';
import 'popover_controls.dart';

/// The library's "Scores" section (search, import, sort, filter chips and
/// the score list, full or compact) in a popover under the toolbar's
/// scores button.
/// Opening a score replaces the reader with that score.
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
  ScoreLayout _layout = ScoreLayout.list;
  final Set<int> _favorites = {
    for (final s in sampleScores)
      if (s.favorite) s.id,
  };

  /// Open menu: the import menu (no [scoreId]) or "add to setlist" for a
  /// score, anchored to the button that opened it.
  ({Rect anchor, int? scoreId})? _menu;

  void _open(Score s) {
    if (s.id == widget.current.id) {
      widget.onDismiss();
      return;
    }
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(builder: (_) => ReaderScreen(score: s)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = ListPopoverPanel.sizeOf(context, widget.top);
    final scores = filterScores(
      setlist: null,
      kind: LibraryViewKind.all,
      favorites: _favorites,
      chip: _chip,
      query: _query,
      sort: _sort,
    );
    return ListPopoverPanel(
      top: widget.top,
      header: ScoresHeader(
        title: libraryViewTitles[LibraryViewKind.all]!,
        count: scores.length,
        sort: _sort,
        layout: _layout,
        chip: _chip,
        onSort: (s) => setState(() => _sort = s),
        sortInChips: true,
        onLayout: (l) => setState(() => _layout = l),
        onChip: (c) => setState(() => _chip = c),
        layouts: const [ScoreLayout.list, ScoreLayout.compact],
        layoutBesideTitle: true,
        action: PopoverCreateButton(
          label: 'Import',
          onTap: (r) => setState(() => _menu = (anchor: r, scoreId: null)),
        ),
        toolbar: PopoverSearchField(
          hint: 'Search title, composer, tag…',
          onSearch: (q) => setState(() => _query = q),
        ),
      ),
      list: ScoreCollection(
        scores: scores,
        layout: _layout,
        width: size.width,
        padding: ListPopoverPanel.pad,
        favorites: _favorites,
        selecting: false,
        selected: const {},
        bottomPadding: 20,
        onOpen: _open,
        onFavorite: (s) => setState(
          () => _favorites.contains(s.id)
              ? _favorites.remove(s.id)
              : _favorites.add(s.id),
        ),
        onAddTo: (s, r) => setState(() => _menu = (anchor: r, scoreId: s.id)),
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
      const menuWidth = 280.0;
      final below = bottomRight.dy + 8 + 330 <= height;
      placed = Positioned(
        left: (bottomRight.dx - menuWidth).clamp(
          8,
          math.max(8, width - menuWidth - 8),
        ),
        top: below ? bottomRight.dy + 8 : null,
        bottom: below ? null : height - topLeft.dy + 8,
        child: AddToSetlistMenu(scoreIds: [scoreId], onDone: close),
      );
    }
    return [
      Positioned.fill(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: close,
        ),
      ),
      placed,
    ];
  }
}
