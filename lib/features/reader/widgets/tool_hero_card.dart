import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';

/// Large card for a main action at the top of the reader's Tools menu
/// (Annotate, Display): a big icon over its label. [accent] tints it amber.
class ToolHeroCard extends StatelessWidget {
  const ToolHeroCard({
    required this.icon,
    required this.label,
    required this.onTap,
    this.accent = false,
    super.key,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    return Tap(
      onTap: onTap,
      radius: 14,
      color: accent
          ? EncoreColors.amber.withValues(alpha: 0.14)
          : EncoreColors.white(0.06),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppIcon(
              icon,
              size: 20,
              color: accent ? EncoreColors.amber : Colors.white,
            ),
            const SizedBox(height: 18),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: EncoreText.sans(size: 13.5, weight: FontWeight.w500),
            ),
          ],
        ),
      ),
    );
  }
}
