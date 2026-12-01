import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../open_reader.dart';

/// Bottom of the reader's title dropdown in a setlist: the setlist's name
/// and position, its pieces (played ones checked, the open one in amber;
/// tapping another opens it), and Previous / Next.
class SetlistRunningOrder extends StatelessWidget {
  const SetlistRunningOrder({
    required this.setlist,
    required this.current,
    super.key,
  });

  final Setlist setlist;

  /// The score open in the reader.
  final Score current;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final l = setlist;
    final index = setlistIndex(l, current);
    void go(int i) {
      if (i >= 0 && i < l.scoreIds.length && i != index) {
        replaceReader(context, l.scores[i], setlist: l, continuing: true);
      }
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 4, 8, 6),
          child: Row(
            children: [
              const AppIcon(
                TablerIcons.playlist,
                size: 11,
                color: EncoreColors.amber,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  l.name.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: EncoreText.label(color: EncoreColors.amber),
                ),
              ),
              Text(
                l10n.scoreMenuPosition(index + 1, l.scoreIds.length),
                style: EncoreText.sans(
                  size: 11,
                  color: EncoreColors.white(0.45),
                ),
              ),
            ],
          ),
        ),
        for (var i = 0; i < l.scores.length; i++)
          Tap(onTap: () => go(i), radius: 12, child: _row(l, i, index)),
        const SizedBox(height: 8),
        Row(
          spacing: 8,
          children: [
            Expanded(
              child: SoftButton(
                icon: TablerIcons.player_track_prev,
                label: l10n.runningOrderPrevious,
                height: 40,
                radius: 12,
                fontSize: 13,
                bordered: false,
                onTap: () => go(index - 1),
              ),
            ),
            Expanded(
              child: AmberButton(
                label: l10n.runningOrderNext,
                height: 40,
                radius: 12,
                fontSize: 13,
                expand: true,
                onTap: () => go(index + 1),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _row(Setlist l, int i, int index) {
    final done = i < index;
    final now = i == index;
    final color = now
        ? EncoreColors.amber
        : done
        ? EncoreColors.white(0.55)
        : Colors.white;
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: now
            ? EncoreColors.amber.withValues(alpha: 0.15)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 20,
            child: Text(
              '${i + 1}',
              textAlign: TextAlign.center,
              style: EncoreText.sans(
                size: 11,
                color: now ? color : EncoreColors.white(0.45),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              l.scores[i].title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: EncoreText.sans(
                size: 13,
                weight: now ? FontWeight.w500 : FontWeight.w400,
                color: color,
              ),
            ),
          ),
          if (done) AppIcon(TablerIcons.check, size: 11, color: color),
          if (now) AppIcon(TablerIcons.volume, size: 11, color: color),
        ],
      ),
    );
  }
}
