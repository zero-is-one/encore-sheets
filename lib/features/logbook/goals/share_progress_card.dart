import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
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
    final l10n = context.l10n;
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
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: FrostedPanel(
              width: 320,
              radius: 24,
              padding: const EdgeInsets.all(20),
              // Higher than a phone held sideways.
              child: SingleChildScrollView(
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
                                termLabel(
                                  l10n,
                                  goal.term,
                                  result.start,
                                ).toUpperCase(),
                                style: EncoreText.label(),
                              ),
                              const SizedBox(height: 16),
                              GoalRing(
                                fraction: f,
                                size: 140,
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      NumberFormat.percentPattern(
                                        l10n.localeName,
                                      ).format(f),
                                      style: EncoreText.serif(
                                        size: TextSize.display,
                                      ),
                                    ),
                                    Text(
                                      formatAmount(
                                        l10n,
                                        result.amount,
                                        goal.measure,
                                      ),
                                      style: EncoreText.sans(
                                        size: TextSize.footnote,
                                        color: EncoreColors.textTertiary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 16),
                              Text(
                                goal.title(l10n),
                                textAlign: TextAlign.center,
                                style: EncoreText.serif(size: TextSize.title),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                f >= 1
                                    ? l10n.logbookGoalMet(goal.summary(l10n))
                                    : goal.summary(l10n),
                                style: EncoreText.sans(
                                  size: TextSize.footnote,
                                  color: f >= 1
                                      ? EncoreColors.emerald
                                      : EncoreColors.textMuted,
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
                            label: l10n.commonCancel,
                            height: 44,
                            radius: 12,
                            onTap: onClose,
                          ),
                        ),
                        Expanded(
                          child: AmberButton(
                            label: l10n.commonShare,
                            icon: TablerIcons.share,
                            height: 44,
                            radius: 12,
                            expand: true,
                            onTap: () async {
                              await shareWidgetImage(_shot, goal.title(l10n));
                              // The logbook may be closed by now.
                              if (context.mounted) onClose();
                            },
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
