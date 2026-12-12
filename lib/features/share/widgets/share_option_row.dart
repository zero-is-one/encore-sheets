import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';

/// A selectable choice: icon tile, title and a one-line description, with
/// an amber edge and check when selected.
class ShareOptionRow extends StatelessWidget {
  const ShareOptionRow({
    required this.icon,
    required this.title,
    required this.description,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final IconData icon;
  final String title;
  final String description;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tap(
      onTap: onTap,
      radius: 14,
      color: selected ? EncoreColors.fillRaised : EncoreColors.fillFaint,
      border: Border.all(
        color: selected ? EncoreColors.amber : EncoreColors.divider,
        width: selected ? 1.5 : 1,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: selected
                    ? EncoreColors.amber.withValues(alpha: 0.15)
                    : EncoreColors.fill,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Center(
                child: AppIcon(
                  icon,
                  size: 15,
                  color: selected
                      ? EncoreColors.amber
                      : EncoreColors.textPrimary,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: EncoreText.sans(
                      size: TextSize.body,
                      weight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    description,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: EncoreText.sans(
                      size: TextSize.footnote,
                      color: EncoreColors.textMuted,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            AppIcon(
              selected ? TablerIcons.circle_check_filled : TablerIcons.circle,
              size: 16,
              color: selected ? EncoreColors.amber : EncoreColors.iconFaint,
            ),
          ],
        ),
      ),
    );
  }
}
