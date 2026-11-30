import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';

/// A score in the reader's library popover: page thumbnail, title, details
/// and an "Open" marker for the score in the reader.
class LibraryScoreRow extends StatelessWidget {
  const LibraryScoreRow({required this.score, super.key});

  final Score score;

  @override
  Widget build(BuildContext context) {
    final s = score;
    return Tap(
      onTap: () {},
      color: s.open ? EncoreColors.white(0.07) : Colors.transparent,
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Row(
          children: [
            const PageThumb(),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    s.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: EncoreText.sans(size: 13, weight: FontWeight.w500),
                  ),
                  Text(
                    '${s.composer} · ${s.pages} pages · ${[s.era, ...s.tags].take(2).join(', ')}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: EncoreText.sans(
                      size: 11,
                      color: EncoreColors.white(0.5),
                    ),
                  ),
                ],
              ),
            ),
            if (s.open) ...[
              const Fa(
                FontAwesomeIcons.solidCirclePlay,
                size: 10,
                color: EncoreColors.amber,
              ),
              const SizedBox(width: 4),
              Text(
                'Open',
                style: EncoreText.sans(
                  size: 10,
                  weight: FontWeight.w600,
                  color: EncoreColors.amber,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// A setlist in the reader's library popover; the active one is highlighted.
class LibrarySetlistRow extends StatelessWidget {
  const LibrarySetlistRow({required this.setlist, super.key});

  final Setlist setlist;

  @override
  Widget build(BuildContext context) {
    final l = setlist;
    return Tap(
      onTap: () {},
      color: l.active
          ? EncoreColors.amber.withValues(alpha: 0.1)
          : Colors.transparent,
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 44,
              decoration: BoxDecoration(
                color: l.active ? EncoreColors.amber : EncoreColors.white(0.08),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Center(
                child: Fa(
                  FontAwesomeIcons.listOl,
                  size: 13,
                  color: l.active ? EncoreColors.ink : EncoreColors.white(0.7),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l.name,
                    style: EncoreText.sans(
                      size: 13,
                      weight: FontWeight.w500,
                      color: l.active ? EncoreColors.amber : Colors.white,
                    ),
                  ),
                  Text(
                    '${l.scoreIds.length} scores · ${l.minutes} min',
                    style: EncoreText.sans(
                      size: 11,
                      color: EncoreColors.white(0.5),
                    ),
                  ),
                ],
              ),
            ),
            if (l.active)
              Text(
                'Playing · 2/5',
                style: EncoreText.sans(
                  size: 10,
                  weight: FontWeight.w600,
                  color: EncoreColors.amber,
                ),
              )
            else
              Fa(
                FontAwesomeIcons.chevronRight,
                size: 11,
                color: EncoreColors.white(0.3),
              ),
          ],
        ),
      ),
    );
  }
}

/// Tiny blank page with ruled lines, used as a score thumbnail.
class PageThumb extends StatelessWidget {
  const PageThumb({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 36,
      height: 44,
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
      decoration: BoxDecoration(
        color: EncoreColors.paperWhite,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          for (var i = 0; i < 6; i++)
            Container(height: 1, color: const Color(0xFFC9C9C9)),
        ],
      ),
    );
  }
}
