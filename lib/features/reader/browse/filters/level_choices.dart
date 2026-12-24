import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import 'filter_choices.dart';

/// "★ 4".
String starsLabel(int rating) => '★ $rating';

/// The Difficulty filter: 1 to 5 dots, drawn small enough that all five
/// sit on one line beside the title. Any number can be on.
class DifficultyChoices extends StatelessWidget {
  const DifficultyChoices({
    required this.selected,
    required this.onToggle,
    super.key,
  });

  final Set<int> selected;
  final ValueChanged<int> onToggle;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 6,
    runSpacing: 6,
    children: [
      for (var d = 1; d <= 5; d++)
        ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 32),
          child: FilterChoiceChip(
            label: '${context.l10n.browseFieldDifficulty} $d',
            selected: selected.contains(d),
            onTap: () => onToggle(d),
            padding: 8,
            content: (color) => Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 2,
              children: [
                for (var i = 0; i < d; i++)
                  Container(
                    width: 5,
                    height: 5,
                    decoration: BoxDecoration(
                      color: color,
                      shape: BoxShape.circle,
                    ),
                  ),
              ],
            ),
          ),
        ),
    ],
  );
}

/// The Rating filter: 1 to 5 stars, sharing one line. Any number can be
/// on; each means exactly that many.
class RatingChoices extends StatelessWidget {
  const RatingChoices({
    required this.selected,
    required this.onToggle,
    super.key,
  });

  final Set<int> selected;
  final ValueChanged<int> onToggle;

  @override
  Widget build(BuildContext context) => Row(
    spacing: 6,
    children: [
      for (var r = 1; r <= 5; r++)
        Expanded(
          child: FilterChoiceChip(
            label: starsLabel(r),
            selected: selected.contains(r),
            onTap: () => onToggle(r),
            padding: 4,
          ),
        ),
    ],
  );
}
