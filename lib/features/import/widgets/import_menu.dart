import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../cloud/cloud_service.dart';
import '../other_apps/other_app.dart';
import 'import_menu_row.dart';
import 'import_menu_shelf.dart';

/// Where a new score comes from without a cloud account: this device's
/// files, the camera, iCloud Drive (the system file picker, which lists
/// it) or the Google Drive app's own picker (Android).
enum ImportSource { files, scan, iCloud, googleDrive }

/// Dropdown beside the Scores popover's Import button: every way to add
/// scores. This device (files, scan) first, then the services the file
/// picker reaches ([CloudService.inFilePicker]), connected cloud accounts
/// and a way to connect one. A quiet shelf holds the rarely used ways in:
/// blank paper and other apps' backups. It sits beside the list on a
/// wide screen and under it on a narrow one. Connecting and
/// disconnecting happen in the Cloud accounts window.
class ImportMenu extends StatelessWidget {
  const ImportMenu({
    required this.onSource,
    required this.onBlankPaper,
    this.accounts = const [],
    this.offline = false,
    this.onAccount,
    this.onConnectCloud,
    this.onManageCloud,
    this.onReconnect,
    this.onOtherApp,
    super.key,
  });

  final ValueChanged<ImportSource> onSource;

  /// Opens the Blank templates window.
  final VoidCallback onBlankPaper;

  /// Connected cloud accounts, each shown as a source.
  final List<CloudAccount> accounts;

  /// No network: cloud accounts are dimmed and can't be opened, but for
  /// those that may be reached all the same ([CloudService.usable]).
  final bool offline;
  final ValueChanged<CloudAccount>? onAccount;

  /// Opens the Cloud accounts window to connect a service.
  final VoidCallback? onConnectCloud;

  /// Opens the Cloud accounts window on the connected accounts.
  final VoidCallback? onManageCloud;

  /// Sign a [CloudAccount.signedOut] account in again.
  final ValueChanged<CloudAccount>? onReconnect;

  /// Imports a library from another app's backup file.
  final ValueChanged<OtherApp>? onOtherApp;

  /// Screens at least this wide show the shelf beside the list.
  static const sideShelfFrom = 520.0;

  /// The list and its shelf: side by side when the screen has room.
  @override
  Widget build(BuildContext context) {
    final side = MediaQuery.sizeOf(context).width >= ImportMenu.sideShelfFrom;
    final list = Padding(
      padding: const EdgeInsets.all(8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: _main(context),
      ),
    );
    final shelf = ImportMenuShelf(
      side: side,
      onBlankPaper: onBlankPaper,
      onOtherApp: onOtherApp,
    );
    return FrostedPanel(
      width: side ? 470 : 290,
      padding: EdgeInsets.zero,
      // In a short window it scrolls.
      child: SingleChildScrollView(
        primary: false,
        child: side
            ? IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: list),
                    SizedBox(width: 180, child: shelf),
                  ],
                ),
              )
            : Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [list, shelf],
              ),
      ),
    );
  }

  List<Widget> _main(BuildContext context) {
    final l10n = context.l10n;
    final listed = accounts.isNotEmpty;
    return [
      ImportMenuHeading(l10n.importSectionDevice),
      ImportMenuRow(
        icon: TablerIcons.file_type_pdf,
        title: l10n.importFromFilesTitle,
        detail: l10n.importFromFilesFormats,
        detailLines: 2,
        onTap: () => onSource(ImportSource.files),
      ),
      ImportMenuRow(
        icon: TablerIcons.camera_filled,
        title: l10n.importScanTitle,
        detail: l10n.importScanDetail,
        onTap: () => onSource(ImportSource.scan),
      ),
      const ImportMenuDivider(),
      ImportMenuHeading(
        l10n.importSectionCloud,
        action: offline
            ? ImportMenuBadge(
                l10n.importCloudOffline,
                icon: TablerIcons.wifi_off,
              )
            : accounts.isEmpty
            ? null
            : ImportMenuTextAction(l10n.importCloudManage, onManageCloud),
      ),
      for (final s in CloudService.values)
        if (s.inFilePicker)
          ImportMenuRow(
            icon: s.icon,
            tint: s.tint,
            title: s.label(l10n),
            detail: l10n.importCloudFilePickerDetail,
            onTap: () => onSource(
              s == CloudService.iCloudDrive
                  ? ImportSource.iCloud
                  : ImportSource.googleDrive,
            ),
            trailing: _chevron(TablerIcons.external_link),
          ),
      for (final a in accounts) _account(context, a),
      ImportMenuRow(
        icon: TablerIcons.plus,
        accent: true,
        title: listed
            ? l10n.importCloudConnectAnother
            : l10n.importCloudConnect,
        detail: listed ? null : l10n.importCloudConnectDetail,
        onTap: CloudService.values.any((s) => s.usable(offline: offline))
            ? onConnectCloud
            : null,
      ),
    ];
  }

  /// A connected account as a source: opens it, or signs it in again.
  Widget _account(BuildContext context, CloudAccount a) {
    final l10n = context.l10n;
    final open = onAccount;
    final reconnect = onReconnect;
    final usable = a.service.usable(offline: offline);
    if (a.signedOut) {
      final signIn = reconnect == null || !usable ? null : () => reconnect(a);
      return ImportMenuRow(
        icon: a.service.icon,
        tint: a.service.tint,
        title: a.service.label(l10n),
        detail: l10n.importCloudSignedOut,
        detailColor: EncoreColors.rose,
        onTap: signIn,
        trailing: ImportMenuTextAction(
          l10n.importCloudSignIn,
          signIn,
          color: EncoreColors.amber,
        ),
      );
    }
    return ImportMenuRow(
      icon: a.service.icon,
      tint: a.service.tint,
      title: a.service.label(l10n),
      detail: a.name,
      onTap: open == null || !usable ? null : () => open(a),
      // Google's files are picked on its own page, in the browser.
      trailing: _chevron(
        a.service == CloudService.googleDrive
            ? TablerIcons.external_link
            : TablerIcons.chevron_right,
      ),
    );
  }

  Widget _chevron(IconData icon) => AppIcon(
    icon,
    size: 14,
    color: EncoreColors.textTertiary,
    directional: icon == TablerIcons.chevron_right,
  );
}
