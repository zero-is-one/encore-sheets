import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../../core/widgets/score_cover.dart';
import '../open_reader.dart';

/// Shown after turning past the last (or before the first) page of a
/// setlist piece: the piece that a second turn will open. Tapping the card
/// opens it right away.
class UpNextCard extends StatelessWidget {
  const UpNextCard({
    required this.setlist,
    required this.next,
    required this.forward,
    required this.onOpen,
    super.key,
  });

  final Setlist setlist;
  final Score next;

  /// Up next (true) or the previous piece (false).
  final bool forward;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final position =
        '${setlistIndex(setlist, next) + 1} of ${setlist.scoreIds.length}';
    return Tap(
      onTap: onOpen,
      radius: 16,
      child: FrostedPanel(
        width: 320,
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            SizedBox(width: 52, child: ScoreCover(score: next)),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${forward ? 'UP NEXT' : 'PREVIOUS'} · $position',
                    style: EncoreText.label(color: EncoreColors.amber),
                  ),
                  const SizedBox(height: 4),
                  Text(next.title, style: EncoreText.serif(size: 19)),
                  Text(
                    next.composer,
                    style: EncoreText.sans(
                      size: 12,
                      color: EncoreColors.white(0.5),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      AppIcon(
                        forward
                            ? TablerIcons.arrow_right
                            : TablerIcons.arrow_left,
                        size: 10,
                        color: EncoreColors.white(0.6),
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          'Turn ${forward ? 'forward' : 'back'} again to open',
                          style: EncoreText.sans(
                            size: 11.5,
                            color: EncoreColors.white(0.6),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
