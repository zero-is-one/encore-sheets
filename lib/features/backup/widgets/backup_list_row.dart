import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';

/// Two-line row in a backup list (a snapshot, a deleted score) with an
/// amber action on the right ("Restore", "Recover").
class BackupListRow extends StatelessWidget {
  const BackupListRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.action,
    this.onAction,
    super.key,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String action;

  /// Null: the action is grayed out (another one is running).
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(14, 8, 6, 8),
      child: Row(
        children: [
          SizedBox(
            width: 22,
            child: AppIcon(icon, size: 15, color: EncoreColors.textPrimary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: EncoreText.sans(size: TextSize.body),
                ),
                Text(
                  subtitle,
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
          SizedBox(
            height: 34,
            child: Tap(
              onTap: onAction,
              radius: 9,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Center(
                  child: Text(
                    action,
                    style: EncoreText.sans(
                      size: TextSize.callout,
                      weight: FontWeight.w500,
                      color: onAction == null
                          ? EncoreColors.disabledText
                          : EncoreColors.amber,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
