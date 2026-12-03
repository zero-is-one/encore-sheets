import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../cloud/cloud_service.dart';
import '../cloud/picker_services.dart';
import '../templates.dart';
import 'import_menu_row.dart';

/// Where a new score comes from on this device.
enum ImportSource { files, scan }

/// What the Import menu shows.
enum _View { main, cloud, templates }

/// Dropdown beside the Scores popover's Import button: every way to add
/// scores. This device (files, scan) first, then connected cloud accounts
/// and a way to connect one, then blank templates. Cloud services and
/// templates open their lists in place; the cloud list also disconnects
/// accounts.
class ImportMenu extends StatefulWidget {
  const ImportMenu({
    required this.onSource,
    required this.onTemplate,
    this.accounts = const [],
    this.onAccount,
    this.onConnect,
    this.onDisconnect,
    this.picker = PickerServices.none,
    super.key,
  });

  final ValueChanged<ImportSource> onSource;
  final ValueChanged<ScoreTemplate> onTemplate;

  /// Connected cloud accounts, each shown as a source.
  final List<CloudAccount> accounts;
  final ValueChanged<CloudAccount>? onAccount;

  /// Connect a new account of an [CloudService.available] service.
  final ValueChanged<CloudService>? onConnect;

  /// Forget a connected account (from the cloud list).
  final ValueChanged<CloudAccount>? onDisconnect;

  /// Cloud services the system file picker already opens: listed under
  /// Cloud, each opening the picker ("via Files").
  final PickerServices picker;

  @override
  State<ImportMenu> createState() => _ImportMenuState();
}

class _ImportMenuState extends State<ImportMenu> {
  _View _view = _View.main;

  void _show(_View v) => setState(() => _view = v);

  @override
  Widget build(BuildContext context) => FrostedPanel(
    width: 290,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: switch (_view) {
        _View.main => _main(context),
        _View.cloud => _cloud(context),
        _View.templates => _templates(context),
      },
    ),
  );

  List<Widget> _main(BuildContext context) {
    final l10n = context.l10n;
    final accounts = widget.accounts;
    final connected = {for (final a in accounts) a.service};
    final viaFiles = [
      for (final s in CloudService.values)
        if (_inPicker(s) && !connected.contains(s)) s,
    ];
    final listed = accounts.isNotEmpty || viaFiles.isNotEmpty;
    return [
      ImportMenuHeading(l10n.importSectionDevice),
      ImportMenuRow(
        icon: TablerIcons.file_type_pdf,
        title: l10n.importFromFilesTitle,
        detail: l10n.importFromFilesDetail,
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
        action: accounts.isEmpty
            ? null
            : _TextAction(l10n.importCloudManage, () => _show(_View.cloud)),
      ),
      for (final a in accounts)
        ImportMenuRow(
          icon: a.service.icon,
          tint: a.service.tint,
          title: a.service.label(l10n),
          detail: a.name,
          onTap: widget.onAccount == null ? null : () => widget.onAccount!(a),
          trailing: AppIcon(
            TablerIcons.chevron_right,
            size: 14,
            color: EncoreColors.white(0.55),
            directional: true,
          ),
        ),
      // Services the system file picker already opens, reached through it.
      for (final s in viaFiles)
        ImportMenuRow(
          icon: s.icon,
          tint: s.tint,
          title: s.label(l10n),
          onTap: () => widget.onSource(ImportSource.files),
          trailing: _Badge(l10n.importCloudViaFiles),
        ),
      ImportMenuRow(
        icon: TablerIcons.plus,
        accent: true,
        title: listed
            ? l10n.importCloudConnectAnother
            : l10n.importCloudConnect,
        detail: listed ? null : l10n.importCloudConnectDetail,
        onTap: () => _show(_View.cloud),
      ),
      const ImportMenuDivider(),
      ImportMenuFooter(
        text: l10n.importTemplatesMore,
        onTap: () => _show(_View.templates),
      ),
    ];
  }

  List<Widget> _cloud(BuildContext context) {
    final l10n = context.l10n;
    final accounts = widget.accounts;
    final disconnect = widget.onDisconnect;
    final connect = widget.onConnect;
    return [
      _back(l10n.importSectionCloud, l10n.importCloudPick),
      if (accounts.isNotEmpty) ...[
        ImportMenuHeading(l10n.importCloudConnected),
        for (final a in accounts)
          ImportMenuRow(
            icon: a.service.icon,
            tint: a.service.tint,
            title: a.service.label(l10n),
            detail: a.name,
            trailing: disconnect == null
                ? null
                : _TextAction(l10n.importCloudDisconnect, () => disconnect(a)),
          ),
        const ImportMenuDivider(),
      ],
      // Services that can be connected first, then those the file picker
      // already opens, then the rest.
      for (final s in [
        ...CloudService.values.where((s) => s.available),
        ...CloudService.values.where((s) => !s.available && _inPicker(s)),
        ...CloudService.values.where((s) => !s.available && !_inPicker(s)),
      ])
        if (s.available)
          ImportMenuRow(
            icon: s.icon,
            title: s.label(l10n),
            onTap: connect == null ? null : () => connect(s),
            trailing: AppIcon(
              TablerIcons.chevron_right,
              size: 14,
              color: EncoreColors.white(0.55),
              directional: true,
            ),
          )
        else if (_inPicker(s))
          ImportMenuRow(
            icon: s.icon,
            title: s.label(l10n),
            onTap: () => widget.onSource(ImportSource.files),
            trailing: _Badge(l10n.importCloudInFiles),
          )
        else
          ImportMenuRow(
            icon: s.icon,
            title: s.label(l10n),
            trailing: _Badge(l10n.importCloudComingSoon),
          ),
    ];
  }

  bool _inPicker(CloudService s) => widget.picker.services.contains(s);

  List<Widget> _templates(BuildContext context) {
    final l10n = context.l10n;
    return [
      _back(l10n.importTemplatesTitle, l10n.importTemplatesPick),
      for (final t in ScoreTemplate.values)
        ImportMenuRow(
          icon: TablerIcons.file_music,
          title: t.label(l10n),
          detail: t.detail(l10n),
          onTap: () => widget.onTemplate(t),
        ),
    ];
  }

  Widget _back(String title, String detail) => ImportMenuRow(
    icon: TablerIcons.chevron_left,
    directionalIcon: true,
    title: title,
    detail: detail,
    onTap: () => _show(_View.main),
  );
}

/// A small text button at the end of a heading ("Manage").
class _TextAction extends StatelessWidget {
  const _TextAction(this.text, this.onTap);

  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tap(
    onTap: onTap,
    radius: 8,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      child: Text(
        text,
        style: EncoreText.sans(
          size: 11,
          weight: FontWeight.w500,
          color: EncoreColors.white(0.6),
        ),
      ),
    ),
  );
}

/// A pill at the end of a cloud service row ("Coming soon").
class _Badge extends StatelessWidget {
  const _Badge(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: EncoreColors.white(0.08),
      borderRadius: BorderRadius.circular(999),
    ),
    child: Text(
      text,
      style: EncoreText.sans(size: 10, color: EncoreColors.white(0.7)),
    ),
  );
}
