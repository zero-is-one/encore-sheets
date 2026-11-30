import 'package:material_ui/material_ui.dart';

import '../../../core/sample_data/sample_library.dart';
import '../library_view.dart';
import 'score_list_row.dart';
import 'score_tiles.dart';

/// The scores of the library view as a sliver: a grid of cover cards or a
/// list of rows, depending on [layout].
class ScoreCollection extends StatelessWidget {
  const ScoreCollection({
    required this.scores,
    required this.layout,
    required this.width,
    required this.padding,
    required this.favorites,
    required this.selecting,
    required this.selected,
    required this.onOpen,
    required this.onFavorite,
    required this.onAddTo,
    this.bottomPadding = 128,
    super.key,
  });

  final List<Score> scores;
  final ScoreLayout layout;

  /// Screen width, which sets the number of grid columns.
  final double width;

  /// Horizontal page padding.
  final double padding;
  final Set<int> favorites;
  final bool selecting;
  final Set<int> selected;
  final ValueChanged<Score> onOpen;
  final ValueChanged<Score> onFavorite;
  final void Function(Score score, Rect anchor) onAddTo;

  /// Space below the last score (room for the floating selection bar).
  final double bottomPadding;

  @override
  Widget build(BuildContext context) {
    final pad = padding;
    final columns = width >= 1280
        ? 5
        : width >= 768
        ? 4
        : width >= 640
        ? 3
        : 2;
    return SliverPadding(
      padding: EdgeInsets.fromLTRB(pad, 0, pad, bottomPadding),
      sliver: layout == ScoreLayout.grid
          ? SliverGrid.builder(
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: columns,
                crossAxisSpacing: 20,
                mainAxisSpacing: 32,
                mainAxisExtent: _gridItemExtent(width, pad, columns),
              ),
              itemCount: scores.length,
              itemBuilder: (_, i) => _gridCard(scores[i]),
            )
          : SliverList.separated(
              itemCount: scores.length,
              separatorBuilder: (_, _) =>
                  SizedBox(height: layout == ScoreLayout.compact ? 2 : 4),
              itemBuilder: (_, i) => _listRow(scores[i]),
            ),
    );
  }

  /// Cover (3:4) plus three lines of text below it.
  double _gridItemExtent(double width, double pad, int columns) {
    final main = width >= 1024 ? width - 248 : width;
    final cell = (main - pad * 2 - 20 * (columns - 1)) / columns;
    return cell * 4 / 3 + 72;
  }

  Widget _gridCard(Score s) => ScoreGridCard(
    score: s,
    favorite: favorites.contains(s.id),
    selecting: selecting,
    selected: selected.contains(s.id),
    onTap: () => onOpen(s),
    onFavorite: () => onFavorite(s),
    onAddTo: (r) => onAddTo(s, r),
  );

  Widget _listRow(Score s) => ScoreListRow(
    score: s,
    compact: layout == ScoreLayout.compact,
    favorite: favorites.contains(s.id),
    selecting: selecting,
    selected: selected.contains(s.id),
    onTap: () => onOpen(s),
    onFavorite: () => onFavorite(s),
    onAddTo: (r) => onAddTo(s, r),
  );
}
