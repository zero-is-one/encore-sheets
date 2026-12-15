import 'package:material_ui/material_ui.dart';

import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/category_colors.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/color_dot.dart';

/// A genre or tag in a score row, tinted with its tag group's [dot] color
/// when it has one.
class ScoreTag extends StatelessWidget {
  const ScoreTag({required this.text, this.dot, super.key});

  final String text;
  final Color? dot;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
    decoration: BoxDecoration(
      color: dot?.withValues(alpha: 0.14) ?? EncoreColors.fillRaised,
      borderRadius: BorderRadius.circular(10),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 5,
      children: [
        if (dot case final c?) ColorDot(color: c, size: 6),
        Flexible(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: EncoreText.sans(
              size: TextSize.caption,
              color: EncoreColors.textSecondary,
            ),
          ),
        ),
      ],
    ),
  );
}

/// [score]'s small chips, in order: the genre, its values in each category
/// (with the category's color), then its tags.
Iterable<(String, Color?)> scoreTags(Score score) sync* {
  if (score.era.isNotEmpty) yield (score.era, null);
  final lib = Library.shared;
  for (final c in lib.visibleCategories) {
    for (final v in lib.categoryValuesOf(score, c.uid)) {
      yield (v, categoryColor(c.color));
    }
  }
  for (final t in score.tags) {
    yield (t, null);
  }
}
