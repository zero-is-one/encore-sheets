import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../score_details/details_properties.dart' show formatLength;
import 'score_tags.dart';

/// What a score's details say about it, on one line: key, length, stars,
/// difficulty dots, then its genre, category values and tags. What isn't
/// set is left out, and what doesn't fit isn't shown.
class ScoreInfoLine extends StatelessWidget {
  const ScoreInfoLine({required this.score, super.key});

  final Score score;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final s = score;
    final key = s.keySignature.trim();
    // The same for every score, so the rows are all as tall.
    final height = MediaQuery.textScalerOf(context).scale(20);
    final items = [
      if (key.isNotEmpty) _text(key),
      if (s.seconds case final seconds?) _text(formatLength(seconds)),
      if (s.rating > 0)
        Semantics(
          label: l10n.scoreInfoRating(s.rating),
          excludeSemantics: true,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 3,
            children: [
              _text('${s.rating}'),
              const AppIcon(
                TablerIcons.star_filled,
                size: 11,
                color: EncoreColors.amber,
              ),
            ],
          ),
        ),
      if (s.difficulty > 0)
        Semantics(
          label: l10n.scoreInfoDifficulty(s.difficulty),
          excludeSemantics: true,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 3,
            children: [for (var i = 1; i <= 3; i++) _dot(i <= s.difficulty)],
          ),
        ),
      for (final (text, dot) in scoreTags(s)) ScoreTag(text: text, dot: dot),
    ];
    return SizedBox(
      height: height,
      // Whole items only: one that doesn't fit goes to a second line,
      // which is clipped.
      child: Wrap(
        clipBehavior: Clip.hardEdge,
        spacing: 10,
        children: [
          for (final item in items)
            SizedBox(
              height: height,
              child: Center(widthFactor: 1, child: item),
            ),
        ],
      ),
    );
  }

  Widget _text(String text) => Text(
    text,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: EncoreText.sans(
      size: TextSize.caption,
      color: EncoreColors.textSecondary,
    ),
  );

  Widget _dot(bool on) => Container(
    width: 8,
    height: 8,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: on ? EncoreColors.amber : EncoreColors.fillStrong,
    ),
  );
}
