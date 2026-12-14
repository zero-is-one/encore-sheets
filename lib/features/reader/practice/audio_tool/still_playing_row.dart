import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../practice_tools.dart';

/// A track from an earlier score, set to Keep playing across scores, still
/// playing here: its name and Stop, above this score's own audio.
class StillPlayingRow extends StatelessWidget {
  const StillPlayingRow({required this.tools, super.key});

  final PracticeTools tools;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = tools.carried;
    if (c == null) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsetsDirectional.fromSTEB(12, 8, 8, 8),
      decoration: BoxDecoration(
        color: EncoreColors.amber.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: EncoreColors.amber.withValues(alpha: 0.5)),
      ),
      child: Row(
        children: [
          const AppIcon(
            TablerIcons.player_play_filled,
            size: 14,
            color: EncoreColors.amber,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  l10n.audioStillPlaying(c.name ?? ''),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: EncoreText.sans(
                    size: TextSize.callout,
                    weight: FontWeight.w600,
                  ),
                ),
                Text(
                  l10n.audioStillPlayingDetail,
                  style: EncoreText.sans(
                    size: TextSize.caption,
                    color: EncoreColors.textTertiary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          SoftButton(
            label: l10n.audioStopStillPlaying,
            icon: TablerIcons.player_stop_filled,
            height: 36,
            radius: 10,
            horizontal: 12,
            onTap: tools.stopCarried,
          ),
        ],
      ),
    );
  }
}
