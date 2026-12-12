import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../cloud/cloud_service.dart';
import '../other_apps/other_app.dart';
import '../templates.dart';
import 'import_menu_cloud.dart';
import 'import_menu_row.dart';
import 'import_menu_shelf.dart';

/// Where a new score comes from without a cloud account: this device's
/// files, the camera, iCloud Drive (the system file picker, which lists
/// it) or the Google Drive app's own picker (Android).
enum ImportSource { files, scan, iCloud, googleDrive }

/// What the Import menu shows.
enum _View { main, cloud, templates }

/// Dropdown beside the Scores popover's Import button: every way to add
/// scores. This device (files, scan) first, then the services the file
/// picker reaches ([CloudService.inFilePicker]), connected cloud accounts
/// and a way to connect one. A quiet shelf holds the rarely used ways in:
/// blank templates, IMSLP and other apps' backups. It sits beside the list on a
/// wide screen and under it on a narrow one. Cloud services and templates
/// open their lists in place; the cloud list also disconnects accounts.
class ImportMenu extends StatefulWidget {
  const ImportMenu({
    required this.onSource,
    required this.onTemplate,
    this.accounts = const [],
    this.offline = false,
    this.onAccount,
    this.onConnect,
    this.onDisconnect,
    this.onReconnect,
    this.onPickGoogle,
    this.onImslp,
    this.onOtherApp,
    super.key,
  });

  final ValueChanged<ImportSource> onSource;
  final ValueChanged<ScoreTemplate> onTemplate;

  /// Connected cloud accounts, each shown as a source.
  final List<CloudAccount> accounts;

  /// No network: cloud accounts are dimmed and can't be opened.
  final bool offline;
  final ValueChanged<CloudAccount>? onAccount;

  /// Connect a new account of an [CloudService.available] service.
  final ValueChanged<CloudService>? onConnect;

  /// Forget a connected account (from the cloud list).
  final ValueChanged<CloudAccount>? onDisconnect;

  /// Sign a [CloudAccount.signedOut] account in again.
  final ValueChanged<CloudAccount>? onReconnect;

  /// Pick more files in Google Drive's own picker.
  final VoidCallback? onPickGoogle;

  /// Opens the IMSLP popup (free scores); dimmed while offline.
  final VoidCallback? onImslp;

  /// Imports a library from another app's backup file.
  final ValueChanged<OtherApp>? onOtherApp;

  /// Screens at least this wide show the shelf beside the list.
  static const sideShelfFrom = 520.0;

  @override
  State<ImportMenu> createState() => _ImportMenuState();
}

class _ImportMenuState extends State<ImportMenu> {
  _View _view = _View.main;

  void _show(_View v) => setState(() => _view = v);

  @override
  Widget build(BuildContext context) => _view == _View.main
      ? _mainPanel(context)
      : FrostedPanel(width: 290, child: _subView(context));

  /// The list and its shelf: side by side when the screen has room.
  Widget _mainPanel(BuildContext context) {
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
      onTemplates: () => _show(_View.templates),
      onImslp: widget.offline ? null : widget.onImslp,
      onOtherApp: widget.onOtherApp,
    );
    return FrostedPanel(
      width: side ? 470 : 290,
      padding: EdgeInsets.zero,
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
    );
  }

  /// The cloud list or the templates, in place of the main view.
  Widget _subView(BuildContext context) => switch (_view) {
    _View.main => const SizedBox.shrink(),
    _View.cloud => ImportCloudList(
      accounts: widget.accounts,
      offline: widget.offline,
      onBack: () => _show(_View.main),
      onPickFiles: () => widget.onSource(ImportSource.iCloud),
      onConnect: widget.onConnect,
      onDisconnect: widget.onDisconnect,
      onReconnect: widget.onReconnect,
      onPickGoogle: widget.onPickGoogle,
    ),
    _View.templates => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: _templates(context),
    ),
  };

  List<Widget> _main(BuildContext context) {
    final l10n = context.l10n;
    final accounts = widget.accounts;
    final offline = widget.offline;
    final listed = accounts.isNotEmpty;
    return [
      ImportMenuHeading(l10n.importSectionDevice),
      ImportMenuRow(
        icon: TablerIcons.file_type_pdf,
        title: l10n.importFromFilesTitle,
        detail: l10n.importFromFilesFormats,
        detailLines: 2,
        onTap: () => widget.onSource(ImportSource.files),
      ),
      ImportMenuRow(
        icon: TablerIcons.camera_filled,
        title: l10n.importScanTitle,
        detail: l10n.importScanDetail,
        onTap: () => widget.onSource(ImportSource.scan),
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
            : ImportMenuTextAction(
                l10n.importCloudManage,
                () => _show(_View.cloud),
              ),
      ),
      for (final s in CloudService.values)
        if (s.inFilePicker)
          ImportMenuRow(
            icon: s.icon,
            tint: s.tint,
            title: s.label(l10n),
            detail: l10n.importCloudFilePickerDetail,
            onTap: () => widget.onSource(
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
        onTap: offline ? null : () => _show(_View.cloud),
      ),
    ];
  }

  /// A connected account as a source: opens it, or signs it in again.
  Widget _account(BuildContext context, CloudAccount a) {
    final l10n = context.l10n;
    final open = widget.onAccount;
    final reconnect = widget.onReconnect;
    if (a.signedOut) {
      final signIn = reconnect == null || widget.offline
          ? null
          : () => reconnect(a);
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
      onTap: open == null || widget.offline ? null : () => open(a),
      trailing: _chevron(TablerIcons.chevron_right),
    );
  }

  Widget _chevron(IconData icon) => AppIcon(
    icon,
    size: 14,
    color: EncoreColors.textTertiary,
    directional: icon == TablerIcons.chevron_right,
  );

  List<Widget> _templates(BuildContext context) {
    final l10n = context.l10n;
    return [
      ImportMenuRow(
        icon: TablerIcons.chevron_left,
        directionalIcon: true,
        title: l10n.importTemplatesTitle,
        detail: l10n.importTemplatesPick,
        onTap: () => _show(_View.main),
      ),
      for (final t in ScoreTemplate.values)
        ImportMenuRow(
          icon: TablerIcons.file_music,
          title: t.label(l10n),
          detail: t.detail(l10n),
          onTap: () => widget.onTemplate(t),
        ),
    ];
  }
}
