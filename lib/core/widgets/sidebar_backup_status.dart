import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/l10n.dart';
import '../models/relative_time.dart';
import '../storage/auto_backup.dart';
import '../theme/encore_colors.dart';
import '../theme/encore_theme.dart';
import 'encore_widgets.dart';

/// One quiet row on how automatic backups stand: when the last one was
/// made, that one is being made, or that the last one failed.
class SidebarBackupStatus extends StatelessWidget {
  const SidebarBackupStatus({required this.auto, this.onTap, super.key});

  final AutoBackup auto;
  final VoidCallback? onTap;

  static const _failedText = Color(0xFFFDA4B2);

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final failed = !auto.running && auto.error != null;
    final (icon, iconColor, text) = auto.running
        ? (
            TablerIcons.refresh,
            EncoreColors.amber,
            l10n.coreSidebarBackingUp,
          )
        : failed
        ? (
            TablerIcons.alert_circle,
            EncoreColors.rose,
            l10n.coreSidebarBackupFailed,
          )
        : auto.lastAutomatic == null
        ? (
            TablerIcons.clock,
            EncoreColors.white(0.6),
            l10n.coreSidebarNoBackupYet,
          )
        : (
            TablerIcons.circle_check,
            EncoreColors.emerald,
            l10n.coreSidebarBackedUp(relativeTime(l10n, auto.lastAutomatic)),
          );
    final fg = failed ? _failedText : EncoreColors.white(0.8);
    return SizedBox(
      height: 44,
      child: Tap(
        onTap: onTap,
        color: failed
            ? EncoreColors.rose.withValues(alpha: 0.1)
            : EncoreColors.white(0.04),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: [
              SizedBox(
                width: 16,
                child: Center(
                  child: AppIcon(icon, size: 14, color: iconColor),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: EncoreText.sans(size: 13, color: fg),
                ),
              ),
              if (!auto.running)
                AppIcon(
                  TablerIcons.chevron_right,
                  size: 12,
                  color: failed ? _failedText : EncoreColors.white(0.5),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
