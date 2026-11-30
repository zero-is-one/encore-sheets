import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../logbook_math.dart';
import '../logbook_models.dart';
import '../logbook_share.dart';
import 'goal_ring.dart';

/// Preview of one goal result as the image that would be shared, over a
/// dimmed backdrop. Share sends it as a picture.
class ShareProgressCard extends StatelessWidget {
  const ShareProgressCard({
    required this.goal,
    required this.result,
    required this.onClose,
    super.key,
  });

  final Goal goal;
  final GoalResult result;
  final VoidCallback onClose;

  /// What Share turns into an image.
  static final _shot = GlobalKey();

  @override
  Widget build(BuildContext context) {
    final f = goalFraction(goal, result.amount);
    return Stack(
      children: [
        Positioned.fill(
          child: GestureDetector(
            onTap: onClose,
            child: const ColoredBox(color: Color(0x88000000)),
          ),
        ),
        Center(
          child: FrostedPanel(
            width: 320,
            radius: 24,
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                RepaintBoundary(
                  key: _shot,
                  child: ColoredBox(
                    color: EncoreColors.ink,
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            termLabel(goal.term, result.start).toUpperCase(),
                            style: EncoreText.label(size: 11),
                          ),
                          const SizedBox(height: 16),
                          GoalRing(
                            fraction: f,
                            size: 140,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  '${(f * 100).round()}%',
                                  style: EncoreText.serif(size: 30),
                                ),
                                Text(
                                  formatAmount(result.amount, goal.measure),
                                  style: EncoreText.sans(
                                    size: 12,
                                    color: EncoreColors.white(0.55),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            goal.title,
                            textAlign: TextAlign.center,
                            style: EncoreText.serif(size: 18),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            f >= 1
                                ? 'Goal met · ${goal.summary}'
                                : goal.summary,
                            style: EncoreText.sans(
                              size: 12.5,
                              color: f >= 1
                                  ? EncoreColors.emerald
                                  : EncoreColors.white(0.5),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  spacing: 8,
                  children: [
                    Expanded(
                      child: SoftButton(
                        label: 'Cancel',
                        height: 44,
                        radius: 12,
                        onTap: onClose,
                      ),
                    ),
                    Expanded(
                      child: AmberButton(
                        label: 'Share',
                        icon: TablerIcons.share,
                        height: 44,
                        radius: 12,
                        expand: true,
                        onTap: () async {
                          await shareWidgetImage(_shot, goal.title);
                          onClose();
                        },
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
