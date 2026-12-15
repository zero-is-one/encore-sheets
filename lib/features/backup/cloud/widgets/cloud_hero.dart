import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_widgets.dart';

/// The box at the top of the Backup card that says how cloud backup
/// stands: an icon, a heading and a line, then (when given) a progress
/// bar and buttons.
class CloudHero extends StatelessWidget {
  const CloudHero({
    required this.icon,
    required this.color,
    required this.title,
    required this.body,
    this.progress,
    this.actions = const [],
    super.key,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String body;
  final Widget? progress;

  /// The buttons, at the end edge.
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          border: Border.all(color: color.withValues(alpha: 0.25)),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.16),
                    shape: BoxShape.circle,
                  ),
                  child: Center(child: AppIcon(icon, size: 18, color: color)),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 4,
                    children: [
                      Text(
                        title,
                        style: EncoreText.sans(
                          size: TextSize.subhead,
                          weight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        body,
                        style: EncoreText.sans(
                          size: TextSize.callout,
                          height: 1.45,
                          color: EncoreColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (progress case final p?) ...[const SizedBox(height: 14), p],
            if (actions.isNotEmpty) ...[
              const SizedBox(height: 14),
              Wrap(
                alignment: WrapAlignment.end,
                spacing: 8,
                runSpacing: 8,
                children: actions,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// A thin amber progress bar with a line under it. [value] null: not
/// known yet.
class CloudProgress extends StatelessWidget {
  const CloudProgress({required this.value, required this.text, super.key});

  final double? value;
  final String text;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 8,
    children: [
      ClipRRect(
        borderRadius: BorderRadius.circular(3),
        child: LinearProgressIndicator(
          value: value,
          minHeight: 6,
          color: EncoreColors.amber,
          backgroundColor: EncoreColors.fillActive,
        ),
      ),
      Text(
        text,
        style: EncoreText.sans(
          size: TextSize.footnote,
          color: EncoreColors.textTertiary,
        ),
      ),
    ],
  );
}
