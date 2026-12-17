import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../cloud/cloud_service.dart';
import 'import_menu_row.dart';

/// The Import menu's cloud list: the connected accounts (each can be
/// disconnected), then every service this build can connect, each with a
/// line on what connecting does. Services it can't are left out.
class ImportCloudList extends StatelessWidget {
  const ImportCloudList({
    required this.accounts,
    required this.onBack,
    required this.onPickFiles,
    this.offline = false,
    this.onConnect,
    this.onDisconnect,
    this.onReconnect,
    this.onPickGoogle,
    super.key,
  });

  final List<CloudAccount> accounts;
  final VoidCallback onBack;

  /// Opens the system file picker (iCloud Drive).
  final VoidCallback onPickFiles;

  /// No network: services can't be connected (iCloud Drive's picker still
  /// opens).
  final bool offline;
  final ValueChanged<CloudService>? onConnect;
  final ValueChanged<CloudAccount>? onDisconnect;
  final ValueChanged<CloudAccount>? onReconnect;

  /// Opens Google Drive's own picker for more files of an account.
  final ValueChanged<CloudAccount>? onPickGoogle;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final disconnect = onDisconnect;
    final services = [
      for (final s in CloudService.values)
        if (s.available || s.opensFilePicker) s,
    ];
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ImportMenuRow(
          icon: TablerIcons.chevron_left,
          directionalIcon: true,
          title: l10n.importSectionCloud,
          detail: l10n.importCloudPick,
          onTap: onBack,
        ),
        if (accounts.isNotEmpty) ...[
          ImportMenuHeading(l10n.importCloudConnected),
          for (final a in accounts) ...[
            ImportMenuRow(
              icon: a.service.icon,
              tint: a.service.tint,
              title: a.service.label(l10n),
              detail: a.signedOut ? l10n.importCloudSignedOut : a.name,
              detailColor: a.signedOut ? EncoreColors.rose : null,
              onTap: a.signedOut && onReconnect != null && !offline
                  ? () => onReconnect!(a)
                  : null,
              trailing: disconnect == null
                  ? null
                  : ImportMenuTextAction(
                      l10n.importCloudDisconnect,
                      () => disconnect(a),
                    ),
            ),
            if (a.service == CloudService.googleDrive && !a.signedOut)
              _GoogleNote(
                onPickMore: offline || onPickGoogle == null
                    ? null
                    : () => onPickGoogle!(a),
              ),
          ],
          const ImportMenuDivider(),
        ],
        for (final s in services)
          ImportMenuRow(
            icon: s.icon,
            title: s.connectLabel(l10n),
            detail: s.hint(l10n),
            onTap: s.opensFilePicker
                ? onPickFiles
                : onConnect == null || offline
                ? null
                : () => onConnect!(s),
            trailing: AppIcon(
              s.opensFilePicker
                  ? TablerIcons.external_link
                  : TablerIcons.chevron_right,
              size: 14,
              color: EncoreColors.textTertiary,
              directional: !s.opensFilePicker,
            ),
          ),
      ],
    );
  }
}

/// Under a Google Drive account: Google lets the app see only what was
/// picked for it, and a way to pick more.
class _GoogleNote extends StatelessWidget {
  const _GoogleNote({this.onPickMore});

  final VoidCallback? onPickMore;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final style = EncoreText.sans(
      size: TextSize.caption,
      color: EncoreColors.textTertiary,
    );
    return Container(
      margin: const EdgeInsetsDirectional.fromSTEB(10, 0, 10, 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: EncoreColors.fill,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 8,
        children: [
          AppIcon(
            TablerIcons.info_circle,
            size: 14,
            color: EncoreColors.textMuted,
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 4,
              children: [
                Text(l10n.importCloudGoogleNote, style: style),
                if (onPickMore != null)
                  Tap(
                    onTap: onPickMore,
                    radius: 6,
                    child: Text(
                      l10n.importCloudGooglePickMore,
                      style: style.copyWith(
                        color: EncoreColors.amber,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
