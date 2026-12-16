import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/models/relative_time.dart';
import '../../../../core/storage/auto_backup.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/widgets/sidebar_backup_status.dart';
import '../../../import/cloud/cloud_accounts.dart';
import '../cloud_backup.dart';
import '../cloud_backup_texts.dart';
import '../cloud_restore.dart';

/// The backup lines at the bottom of the Tools menu. Cloud backup comes
/// first; the backup files on this device show beside it only when they
/// fail, and in its place while it isn't set up. With neither, a quiet
/// reminder once the user has put off setting it up.
class BackupSidebarStatus extends StatelessWidget {
  const BackupSidebarStatus({this.onTap, super.key});

  /// Opens Backup.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([
      CloudBackup.shared,
      CloudRestore.shared,
      CloudAccounts.shared,
      AutoBackup.shared,
    ]),
    builder: (context, _) {
      final l10n = context.l10n;
      final cloud = CloudBackup.shared;
      final local = AutoBackup.shared;
      final lines = [
        if (CloudRestore.shared.active)
          SidebarStatusRow(
            icon: TablerIcons.cloud_download,
            color: EncoreColors.amber,
            text: l10n.cloudSidebarRestoring(
              (CloudRestore.shared.progress * 100).floor(),
            ),
            onTap: onTap,
          )
        else if (cloud.setUp)
          _cloud(l10n, cloud),
        if (local.on &&
            (!cloud.setUp || local.error != null || local.noRoom != null))
          SidebarBackupStatus(auto: local, onTap: onTap),
        if (!cloud.setUp && !local.on && cloud.prompted)
          SidebarStatusRow(
            icon: TablerIcons.clock,
            color: EncoreColors.textTertiary,
            text: l10n.cloudSidebarNone,
            onTap: onTap,
          ),
      ];
      if (lines.isEmpty) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Column(spacing: 6, children: lines),
      );
    },
  );

  Widget _cloud(AppLocalizations l10n, CloudBackup cloud) {
    if (cloud.running) {
      final done = cloud.progress;
      return SidebarStatusRow(
        icon: TablerIcons.cloud_upload,
        color: EncoreColors.amber,
        text: done == null
            ? l10n.coreSidebarBackingUp
            : l10n.cloudSidebarRunning((done * 100).floor()),
        onTap: onTap,
      );
    }
    if (cloud.failing) {
      return SidebarStatusRow(
        icon: TablerIcons.alert_circle,
        color: EncoreColors.rose,
        text: cloudFailingTitle(l10n, cloud),
        detail: cloudFailingDetail(l10n, cloud, cloud.account!.service),
        alert: true,
        onTap: onTap,
      );
    }
    final last = cloud.last;
    final skipped = cloud.lastSkipped;
    final (icon, color, text) = CloudBackup.libraryEmpty
        ? (TablerIcons.clock, EncoreColors.textTertiary, l10n.cloudBackupEmpty)
        : cloud.paused
        ? (
            TablerIcons.player_pause,
            EncoreColors.textTertiary,
            l10n.cloudBackupPaused,
          )
        : last == null
        ? (
            TablerIcons.clock,
            EncoreColors.textTertiary,
            l10n.coreSidebarNoBackupYet,
          )
        : (
            // Late, and about to be made: not well, not yet a warning.
            cloud.late
                ? TablerIcons.clock
                : skipped > 0
                ? TablerIcons.alert_circle
                : TablerIcons.circle_check,
            cloud.late
                ? EncoreColors.textTertiary
                : skipped > 0
                ? EncoreColors.amber
                : EncoreColors.emerald,
            l10n.coreSidebarBackedUp(relativeTime(l10n, last)),
          );
    return SidebarStatusRow(
      icon: icon,
      color: color,
      text: text,
      detail: skipped > 0 && last != null && !CloudBackup.libraryEmpty
          ? l10n.cloudSidebarSkipped(skipped)
          : null,
      onTap: onTap,
    );
  }
}
