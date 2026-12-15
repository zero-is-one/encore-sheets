import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../../../reader/settings/settings_rows.dart';
import '../../backup_actions.dart';
import '../../backup_labels.dart';
import '../cloud_backup_folder.dart';

String _holds(AppLocalizations l10n, CloudBackupInfo b) =>
    l10n.cloudBackupHolds(
      l10n.cloudRestoreHolds(
        l10n.commonScoreCount(b.scores),
        l10n.cloudRestoreSetlists(b.setlists),
      ),
      formatBytes(b.bytes, l10n.localeName),
    );

/// One cloud backup in a box: the device it's of, when it was made and
/// what it holds.
class CloudBackupSummary extends StatelessWidget {
  const CloudBackupSummary({required this.backup, super.key});

  final CloudBackupInfo backup;

  @override
  Widget build(BuildContext context) => SettingsGroup(
    title: backup.deviceName.toUpperCase(),
    rows: [CloudBackupRow(backup: backup)],
  );
}

/// Every backup found, under the device it's of; the devices with the
/// newest backups first.
class CloudBackupList extends StatelessWidget {
  const CloudBackupList({
    required this.backups,
    required this.chosen,
    required this.onChoose,
    super.key,
  });

  /// Newest first.
  final List<CloudBackupInfo> backups;
  final CloudBackupInfo chosen;
  final ValueChanged<CloudBackupInfo> onChoose;

  @override
  Widget build(BuildContext context) {
    final devices = <String, List<CloudBackupInfo>>{};
    for (final b in backups) {
      (devices[b.deviceId] ??= []).add(b);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final of in devices.values)
          SettingsGroup(
            title: of.first.deviceName.toUpperCase(),
            rows: [
              for (final b in of)
                CloudBackupRow(
                  backup: b,
                  chosen: identical(b, chosen),
                  onTap: () => onChoose(b),
                ),
            ],
          ),
      ],
    );
  }
}

/// When a backup was made and what it holds; ticked when [chosen], null
/// where there's nothing to choose.
class CloudBackupRow extends StatelessWidget {
  const CloudBackupRow({
    required this.backup,
    this.chosen,
    this.onTap,
    super.key,
  });

  final CloudBackupInfo backup;
  final bool? chosen;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final row = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
          SizedBox(
            width: 22,
            child: AppIcon(
              TablerIcons.cloud,
              size: 15,
              color: EncoreColors.textPrimary,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  backupTime(l10n, backup.made),
                  style: EncoreText.sans(size: TextSize.body),
                ),
                Text(
                  _holds(l10n, backup),
                  style: EncoreText.sans(
                    size: TextSize.footnote,
                    color: EncoreColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
          if (chosen ?? false)
            const AppIcon(
              TablerIcons.check,
              size: 15,
              color: EncoreColors.amber,
            ),
        ],
      ),
    );
    return onTap == null
        ? row
        : Tap(onTap: onTap, radius: 14, selected: chosen, child: row);
  }
}
