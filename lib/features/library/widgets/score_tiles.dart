import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../../core/widgets/score_cover.dart';
import 'score_tile_parts.dart';

/// True when the score is in the setlist that is currently playing.
bool inActiveSetlist(Score s) =>
    sampleSetlists.any((l) => l.active && l.scoreIds.contains(s.id));

/// Grid card: cover with badges, then title / composer / last opened.
class ScoreGridCard extends StatelessWidget {
  const ScoreGridCard({
    required this.score,
    required this.favorite,
    required this.selecting,
    required this.selected,
    required this.onTap,
    required this.onFavorite,
    required this.onAddTo,
    super.key,
  });

  final Score score;
  final bool favorite;
  final bool selecting;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback onFavorite;
  final ValueChanged<Rect> onAddTo;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            decoration: selected
                ? BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: EncoreColors.amber, width: 3),
                  )
                : null,
            padding: selected ? const EdgeInsets.all(4) : EdgeInsets.zero,
            child: Stack(
              children: [
                ScoreCover(score: score),
                ..._badges(context),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Text(
            score.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: EncoreText.sans(
              size: 14,
              weight: FontWeight.w600,
              height: 1.3,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            '${score.composer} · ${score.pages} pp',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: EncoreText.sans(size: 12, color: EncoreColors.white(0.5)),
          ),
          const SizedBox(height: 4),
          Text(
            score.lastOpened,
            style: EncoreText.sans(size: 11, color: EncoreColors.white(0.35)),
          ),
        ],
      ),
    );
  }

  List<Widget> _badges(BuildContext context) {
    final extras = <Widget>[
      if (score.annotated)
        const ScoreBadge(icon: FontAwesomeIcons.penNib, label: 'Notes'),
      if (inActiveSetlist(score))
        const ScoreBadge(icon: FontAwesomeIcons.listOl, label: 'Recital'),
    ];
    return [
      if (selecting)
        Positioned(top: 8, left: 8, child: SelectCircle(on: selected, size: 28))
      else if (score.open)
        const Positioned(top: 8, left: 8, child: OpenPill()),
      if (favorite || selecting)
        Positioned(
          top: 8,
          right: selecting ? 8 : 44,
          child: RoundIconButton(
            icon: favorite
                ? FontAwesomeIcons.solidHeart
                : FontAwesomeIcons.heart,
            foreground: favorite ? EncoreColors.rose : EncoreColors.white(0.8),
            onTap: onFavorite,
          ),
        ),
      if (!selecting)
        Positioned(
          top: 8,
          right: 8,
          child: Builder(
            builder: (context) => RoundIconButton(
              icon: FontAwesomeIcons.plus,
              background: const Color(0x73000000),
              onTap: () => onAddTo(rectOf(context)),
            ),
          ),
        ),
      if (extras.isNotEmpty)
        Positioned(
          left: 8,
          bottom: 8,
          child: Row(spacing: 4, children: extras),
        ),
    ];
  }
}
