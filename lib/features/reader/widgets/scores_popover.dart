import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/sample_data/sample_library.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../library/library_filter.dart';
import '../../library/library_view.dart';
import '../../library/widgets/library_menus.dart';
import '../../library/widgets/score_collection.dart';
import '../../library/widgets/scores_header.dart';
import '../reader_screen.dart';

/// The library's "All scores" section (sort, filter chips and the score
/// list, full or compact) in a popover under the toolbar's scores button.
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
  static const _pad = 16.0;
  static const _menuWidth = 280.0;
  static const _menuHeight = 330.0;

  String _chip = 'All';
  ScoreSort _sort = ScoreSort.recent;
  ScoreLayout _layout = ScoreLayout.list;
  final Set<int> _favorites = {
    for (final s in sampleScores)
      if (s.favorite) s.id,
  };
  ({int id, Rect anchor})? _addTo;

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
    final media = MediaQuery.of(context);
    // About half the screen, but never narrower than the header needs.
    final width = math.min(
      media.size.width - 24,
      math.max(media.size.width * 0.55, 420.0),
    );
    final height = media.size.height - widget.top - media.padding.bottom - 16;
    final scores = filterScores(
      setlist: null,
      kind: LibraryViewKind.all,
      favorites: _favorites,
      chip: _chip,
      query: '',
      sort: _sort,
    );
    // Score rows and grid pick their layout from the screen width; inside
    // the popover that is the popover's width.
    return MediaQuery(
      data: media.copyWith(size: Size(width, height)),
      child: SizedBox(
        width: width,
        height: height,
        child: Stack(
          children: [
            Positioned.fill(
              child: FrostedPanel(
                padding: EdgeInsets.zero,
                child: CustomScrollView(
                  slivers: [
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(_pad, 20, _pad, 0),
                      sliver: SliverToBoxAdapter(
                        child: ScoresHeader(
                          title: libraryViewTitles[LibraryViewKind.all]!,
                          count: scores.length,
                          editing: false,
                          sort: _sort,
                          layout: _layout,
                          chip: _chip,
                          onSort: (s) => setState(() => _sort = s),
                          onLayout: (l) => setState(() => _layout = l),
                          onChip: (c) => setState(() => _chip = c),
                          layouts: const [
                            ScoreLayout.list,
                            ScoreLayout.compact,
                          ],
                        ),
                      ),
                    ),
                    const SliverToBoxAdapter(child: SizedBox(height: 16)),
                    ScoreCollection(
                      scores: scores,
                      layout: _layout,
                      width: width,
                      padding: _pad,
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
                      onAddTo: (s, r) =>
                          setState(() => _addTo = (id: s.id, anchor: r)),
                    ),
                  ],
                ),
              ),
            ),
            ..._addToMenu(width, height),
          ],
        ),
      ),
    );
  }

  /// "Add to setlist" menu next to the tapped score, kept inside the panel.
  List<Widget> _addToMenu(double width, double height) {
    final addTo = _addTo;
    final box = context.findRenderObject() as RenderBox?;
    if (addTo == null || box == null) return const [];
    final topLeft = box.globalToLocal(addTo.anchor.topLeft);
    final bottomRight = box.globalToLocal(addTo.anchor.bottomRight);
    final below = bottomRight.dy + 8 + _menuHeight <= height;
    void close() => setState(() => _addTo = null);
    return [
      Positioned.fill(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: close,
        ),
      ),
      Positioned(
        left: (bottomRight.dx - _menuWidth).clamp(
          8,
          math.max(8, width - _menuWidth - 8),
        ),
        top: below ? bottomRight.dy + 8 : null,
        bottom: below ? null : height - topLeft.dy + 8,
        child: AddToSetlistMenu(scoreIds: [addTo.id], onDone: close),
      ),
    ];
  }
}
