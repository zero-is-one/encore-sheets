import 'dart:async';

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/app_toast.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../import/cloud/cloud_accounts.dart';
import '../../import/cloud/cloud_connect.dart';
import '../../import/cloud/cloud_service.dart';
import '../../reader/settings/settings_rows.dart';
import '../cloud/icloud_drive.dart';

/// Where backups go, or are looked for: the accounts connected already,
/// then each service to sign in to. [onAccount] gets the account once
/// it's signed in.
class ServiceList extends StatelessWidget {
  const ServiceList({
    required this.title,
    required this.onAccount,
    this.used = const {},
    this.onFolder,
    this.onFile,
    super.key,
  });

  final String title;
  final ValueChanged<CloudAccount> onAccount;

  /// The ids of accounts that are left out: backups go there already.
  final Set<String> used;

  /// Adds "A folder on a drive or network" at the end.
  final VoidCallback? onFolder;

  /// Adds "A backup file" at the end.
  final VoidCallback? onFile;

  Future<void> _iCloud(BuildContext context) async {
    final on = await ICloud.signedIn();
    if (!context.mounted) return;
    if (on) return onAccount(ICloud.account);
    showAppToast(context, context.l10n.cloudICloudOff);
  }

  Future<void> _pick(BuildContext context, CloudAccount account) async {
    final ready = account.signedOut
        ? await reconnectCloud(context, account)
        : account;
    if (ready != null && context.mounted) onAccount(ready);
  }

  Future<void> _connect(BuildContext context, CloudService service) async {
    final account = await connectCloud(context, service);
    if (account != null && context.mounted) onAccount(account);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: CloudAccounts.shared,
    builder: (context, _) {
      final l10n = context.l10n;
      return SettingsGroup(
        title: title,
        rows: [
          if (ICloud.offered && !used.contains(ICloud.account.id))
            _Row(
              icon: TablerIcons.cloud,
              title: CloudService.iCloudDrive.label(l10n),
              subtitle: l10n.cloudICloudHint,
              onTap: () => unawaited(_iCloud(context)),
            ),
          for (final a in CloudAccounts.shared.all)
            if (!used.contains(a.id))
              _Row(
                icon: a.service.icon,
                tint: a.service.tint,
                title: a.service.label(l10n),
                subtitle: a.name,
                onTap: () => unawaited(_pick(context, a)),
              ),
          for (final s in CloudService.values)
            if (s.available)
              _Row(
                icon: TablerIcons.plus,
                title: s.connectLabel(l10n),
                subtitle:
                    CloudAccounts.shared.all.any(
                      (a) => a.service == s && used.contains(a.id),
                    )
                    ? l10n.backupSecondAccount
                    : s.hint(l10n),
                onTap: () => unawaited(_connect(context, s)),
              ),
          if (onFolder case final onFolder?)
            SettingsRow(
              icon: TablerIcons.folder,
              label: l10n.backupElsewhereFolder,
              opens: true,
              onTap: onFolder,
            ),
          if (onFile case final onFile?)
            SettingsRow(
              icon: TablerIcons.file_zip,
              label: l10n.cloudRestoreFile,
              opens: true,
              onTap: onFile,
            ),
        ],
      );
    },
  );
}

class _Row extends StatelessWidget {
  const _Row({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.tint,
  });

  final IconData icon;
  final Color? tint;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tap(
    onTap: onTap,
    radius: 14,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
      child: Row(
        children: [
          SizedBox(
            width: 22,
            child: AppIcon(
              icon,
              size: 15,
              color: tint ?? EncoreColors.textPrimary,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: EncoreText.sans(size: TextSize.body)),
                if (subtitle.isNotEmpty)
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
          const SizedBox(width: 8),
          AppIcon(
            TablerIcons.chevron_right,
            size: 11,
            color: EncoreColors.iconFaint,
            directional: true,
          ),
        ],
      ),
    ),
  );
}
