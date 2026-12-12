import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_switch.dart';
import '../../../core/widgets/encore_widgets.dart';

/// A switch row with a subtitle under its label ("Two-device spread").
class SwitchTile extends StatelessWidget {
  const SwitchTile({
    required this.icon,
    required this.label,
    required this.subtitle,
    required this.value,
    required this.onToggle,
    super.key,
  });

  final IconData icon;
  final String label;
  final String subtitle;
  final bool value;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: Semantics(
        toggled: value,
        child: Tap(
          onTap: onToggle,
          radius: 14,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              children: [
                SizedBox(
                  width: 22,
                  child: AppIcon(
                    icon,
                    size: 15,
                    color: EncoreColors.textPrimary,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(label, style: EncoreText.sans(size: TextSize.body)),
                      Text(
                        subtitle,
                        style: EncoreText.sans(
                          size: TextSize.footnote,
                          color: EncoreColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                EncoreSwitch(value: value, onTap: onToggle, standalone: false),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
