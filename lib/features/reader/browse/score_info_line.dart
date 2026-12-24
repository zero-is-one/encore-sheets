import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../score_details/details_properties.dart' show formatLength;

/// What a score's details say about it, on one line: composer, key, length,
/// stars and difficulty dots, with a "·" between them. What isn't set is
/// left out, and what doesn't fit isn't shown. A long composer is cut at
/// half the line when anything follows it.
class ScoreInfoLine extends StatelessWidget {
  const ScoreInfoLine({required this.score, super.key});

  final Score score;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final s = score;
    final composer = s.composer.trim();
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
            children: [for (var i = 1; i <= 5; i++) _dot(i <= s.difficulty)],
          ),
        ),
    ];
    return SizedBox(
      height: height,
      // Whole items only: one that doesn't fit goes to a second line,
      // which is clipped.
      child: LayoutBuilder(
        builder: (context, box) => Wrap(
          clipBehavior: Clip.hardEdge,
          children: [
            for (final (i, item) in [
              if (composer.isNotEmpty)
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: items.isEmpty ? box.maxWidth : box.maxWidth / 2,
                  ),
                  child: _text(composer),
                ),
              ...items,
            ].indexed)
              SizedBox(
                height: height,
                // The dot stays with the item after it, so a line never
                // ends in one.
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (i > 0) _separator(),
                    Flexible(child: item),
                  ],
                ),
              ),
          ],
        ),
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

  Widget _separator() => ExcludeSemantics(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Text(
        '·',
        style: EncoreText.sans(
          size: TextSize.caption,
          color: EncoreColors.textMuted,
        ),
      ),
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
