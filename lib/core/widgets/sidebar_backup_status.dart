import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/l10n.dart';
import '../models/relative_time.dart';
import '../storage/auto_backup.dart';
import '../theme/encore_colors.dart';
import '../theme/encore_theme.dart';
import 'encore_widgets.dart';

/// One quiet row on how the backup files stand: when the last one was
/// made, that one is being made, that there was no room for one, or that
/// the last one failed. Never green: they're lost with the device.
class SidebarBackupStatus extends StatelessWidget {
  const SidebarBackupStatus({required this.auto, this.onTap, super.key});

  final AutoBackup auto;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final failed = !auto.running && auto.error != null;
    final noRoom = !auto.running && !failed && auto.noRoom != null;
    final last = auto.lastAutomatic;
    final (icon, iconColor, text) = auto.running
        ? (TablerIcons.refresh, EncoreColors.amber, l10n.coreSidebarBackingUp)
        : failed
        ? (
            TablerIcons.alert_circle,
            EncoreColors.rose,
            l10n.coreSidebarBackupFailed,
          )
        : noRoom
        ? (TablerIcons.alert_circle, EncoreColors.amber, l10n.coreSidebarNoRoom)
        : last == null
        ? (
            TablerIcons.clock,
            EncoreColors.textTertiary,
            l10n.coreSidebarNoBackupYet,
          )
        : (
            TablerIcons.circle_check,
            EncoreColors.textTertiary,
            auto.ownFolder
                ? l10n.coreSidebarBackedUpFolder(relativeTime(l10n, last))
                : l10n.coreSidebarBackedUpHere(relativeTime(l10n, last)),
          );
    return SidebarStatusRow(
      icon: icon,
      color: iconColor,
      text: text,
      detail: noRoom && last != null && auto.noRoom!.kept
          ? l10n.coreSidebarLastBackup(relativeTime(l10n, last))
          : null,
      // It says where the backup is first, and that mustn't be cut off.
      lines: 2,
      alert: failed,
      opens: !auto.running,
      onTap: onTap,
    );
  }
}

/// One line on how backups stand in the Tools menu: an icon, the words,
/// a second line if there's more to say; red when it's an [alert].
class SidebarStatusRow extends StatelessWidget {
  const SidebarStatusRow({
    required this.icon,
    required this.color,
    required this.text,
    this.detail,
    this.lines = 1,
    this.alert = false,
    this.opens = true,
    this.onTap,
    super.key,
  });

  final IconData icon;

  /// The icon's color.
  final Color color;
  final String text;
  final String? detail;

  /// The most lines [text] takes.
  final int lines;
  final bool alert;

  /// Shows a chevron: tapping opens more.
  final bool opens;
  final VoidCallback? onTap;

  static const _alertText = Color(0xFFFDA4B2);

  @override
  Widget build(BuildContext context) {
    final fg = alert ? _alertText : EncoreColors.textPrimary;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 44),
      child: Tap(
        onTap: onTap,
        color: alert
            ? EncoreColors.rose.withValues(alpha: 0.1)
            : EncoreColors.fillFaint,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            children: [
              SizedBox(
                width: 16,
                child: Center(child: AppIcon(icon, size: 14, color: color)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      text,
                      maxLines: lines,
                      overflow: TextOverflow.ellipsis,
                      style: EncoreText.sans(size: TextSize.callout, color: fg),
                    ),
                    if (detail case final d?)
                      Text(
                        d,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: EncoreText.sans(
                          size: TextSize.footnote,
                          color: fg,
                        ),
                      ),
                  ],
                ),
              ),
              if (opens)
                AppIcon(
                  TablerIcons.chevron_right,
                  size: 12,
                  color: alert ? _alertText : EncoreColors.textMuted,
                  directional: true,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
