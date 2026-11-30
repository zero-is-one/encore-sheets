import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../../core/widgets/open_pill.dart';
import '../../../core/widgets/score_cover.dart';

/// Score row in the Scores popover: cover, title (+ OPEN pill), composer
/// and catalogue, then pages, notes, favorite and add-to-setlist. [compact]
/// drops the cover and puts title and composer on one line, keeping the
/// same buttons.
class ScoreListRow extends StatelessWidget {
  const ScoreListRow({
    required this.score,
    required this.favorite,
    required this.onTap,
    required this.onFavorite,
    required this.onAddTo,
    this.compact = false,
    super.key,
  });

  final Score score;
  final bool compact;
  final bool favorite;
  final VoidCallback onTap;
  final VoidCallback onFavorite;
  final ValueChanged<Rect> onAddTo;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    return Tap(
      onTap: onTap,
      radius: compact ? 10 : 16,
      child: Padding(
        padding: compact
            ? const EdgeInsets.fromLTRB(12, 4, 16, 4)
            : const EdgeInsets.fromLTRB(10, 10, 16, 10),
        child: Row(
          children: [
            if (!compact) ...[
              SizedBox(width: 48, child: ScoreCover(score: score)),
              const SizedBox(width: 16),
            ],
            Expanded(child: compact ? _compactText() : _text()),
            if (width >= 768)
              SizedBox(
                width: 220,
                child: Row(
                  spacing: 6,
                  children: [
                    for (final t in [score.era, ...score.tags].take(3))
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: EncoreColors.white(0.07),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          t,
                          style: EncoreText.sans(
                            size: 10.5,
                            color: EncoreColors.white(0.65),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            if (width >= 640)
              SizedBox(
                width: 56,
                child: Text(
                  '${score.pages} pp',
                  textAlign: TextAlign.right,
                  style: EncoreText.sans(
                    size: 12,
                    color: EncoreColors.white(0.5),
                  ),
                ),
              ),
            if (width >= 1024)
              SizedBox(
                width: 96,
                child: Text(
                  score.lastOpened,
                  textAlign: TextAlign.right,
                  style: EncoreText.sans(
                    size: 12,
                    color: EncoreColors.white(0.4),
                  ),
                ),
              ),
            SizedBox(
              width: 24,
              child: score.annotated
                  ? const Center(
                      child: Fa(
                        FontAwesomeIcons.penNib,
                        size: 11,
                        color: EncoreColors.amber,
                      ),
                    )
                  : null,
            ),
            RoundIconButton(
              size: 32,
              iconSize: 13,
              icon: favorite
                  ? FontAwesomeIcons.solidHeart
                  : FontAwesomeIcons.heart,
              background: Colors.transparent,
              foreground: favorite
                  ? EncoreColors.rose
                  : EncoreColors.white(0.3),
              onTap: onFavorite,
            ),
            Builder(
              builder: (context) => RoundIconButton(
                size: 32,
                icon: FontAwesomeIcons.plus,
                background: EncoreColors.white(0.07),
                foreground: EncoreColors.white(0.7),
                onTap: () => onAddTo(rectOf(context)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _title() => Text(
    score.title,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: EncoreText.sans(size: 14, weight: FontWeight.w600),
  );

  Widget _openPill() => const Padding(
    padding: EdgeInsets.only(left: 8),
    child: OpenPill(compact: true),
  );

  /// Title (+ open pill) over composer and subtitle.
  Widget _text() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        children: [
          Flexible(child: _title()),
          if (score.open) _openPill(),
        ],
      ),
      Text(
        '${score.composer} · ${score.subtitle}',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: EncoreText.sans(size: 12, color: EncoreColors.white(0.5)),
      ),
    ],
  );

  /// Title, then composer, on one line.
  Widget _compactText() => Row(
    children: [
      Flexible(flex: 3, child: _title()),
      if (score.open) _openPill(),
      const SizedBox(width: 10),
      Flexible(
        flex: 2,
        child: Text(
          score.composer,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: EncoreText.sans(size: 12, color: EncoreColors.white(0.5)),
        ),
      ),
    ],
  );
}
