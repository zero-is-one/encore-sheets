import 'package:material_ui/material_ui.dart';

import '../../../core/sample_data/sample_library.dart';
import 'browse_models.dart';
import 'score_list_row.dart';

/// The Scores popover's scores as a sliver of rows, full or compact
/// ([layout]).
class ScoreList extends StatelessWidget {
  const ScoreList({
    required this.scores,
    required this.layout,
    required this.padding,
    required this.favorites,
    required this.onOpen,
    required this.onFavorite,
    required this.onAddTo,
    super.key,
  });

  final List<Score> scores;
  final ListLayout layout;

  /// Horizontal padding.
  final double padding;
  final Set<int> favorites;
  final ValueChanged<Score> onOpen;
  final ValueChanged<Score> onFavorite;
  final void Function(Score score, Rect anchor) onAddTo;

  @override
  Widget build(BuildContext context) {
    final compact = layout == ListLayout.compact;
    return SliverPadding(
      padding: EdgeInsets.fromLTRB(padding, 0, padding, 20),
      sliver: SliverList.separated(
        itemCount: scores.length,
        separatorBuilder: (_, _) => SizedBox(height: compact ? 2 : 4),
        itemBuilder: (_, i) {
          final s = scores[i];
          return ScoreListRow(
            score: s,
            compact: compact,
            favorite: favorites.contains(s.id),
            onTap: () => onOpen(s),
            onFavorite: () => onFavorite(s),
            onAddTo: (r) => onAddTo(s, r),
          );
        },
      ),
    );
  }
}
