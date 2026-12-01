import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../../core/widgets/score_cover.dart';

/// Top of the reader's title dropdown: cover, title, composer and
/// catalogue, length and last opened, tags, and an info button at the right
/// that opens the score details ([onInfo]).
class ScoreSummary extends StatelessWidget {
  const ScoreSummary({required this.score, required this.onInfo, super.key});

  final Score score;
  final VoidCallback onInfo;

  @override
  Widget build(BuildContext context) {
    final s = score;
    final muted = EncoreText.sans(size: 12, color: EncoreColors.white(0.5));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(width: 44, child: ScoreCover(score: s)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(s.title, style: EncoreText.serif(size: 18)),
                  const SizedBox(height: 2),
                  Text('${s.composer} · ${s.subtitle}', style: muted),
                  Text(
                    context.l10n.scoreMenuSummaryLine(
                      s.pages,
                      s.minutes,
                      s.lastOpened(context.l10n).toLowerCase(),
                    ),
                    style: muted,
                  ),
                ],
              ),
            ),
            InfoButton(onTap: onInfo),
          ],
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final t in [s.era, ...s.tags])
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 3,
                ),
                decoration: BoxDecoration(
                  color: EncoreColors.white(0.07),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  t,
                  style: EncoreText.sans(
                    size: 11.5,
                    color: EncoreColors.white(0.75),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

/// Round "i" button that opens the score details.
class InfoButton extends StatelessWidget {
  const InfoButton({required this.onTap, super.key});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: 32,
      child: Tap(
        onTap: onTap,
        radius: 16,
        child: const Center(
          child: AppIcon(
            TablerIcons.info_circle,
            size: 15,
            color: EncoreColors.amber,
          ),
        ),
      ),
    );
  }
}
