import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../../widgets/import_menu_row.dart';
import '../cloud_service.dart';

/// The right side of the Cloud accounts window: [service]'s accounts in one
/// box whose last row adds another, or how to connect the first.
class CloudServicePane extends StatelessWidget {
  const CloudServicePane({
    required this.service,
    required this.accounts,
    required this.offline,
    required this.onClose,
    required this.onOpen,
    required this.onReconnect,
    required this.onConnect,
    required this.onDisconnect,
    super.key,
  });

  final CloudService service;
  final List<CloudAccount> accounts;
  final bool offline;
  final VoidCallback onClose;
  final ValueChanged<CloudAccount> onOpen;
  final ValueChanged<CloudAccount> onReconnect;

  /// Connects an account, or opens the file picker when that is how the
  /// service is reached.
  final VoidCallback onConnect;
  final ValueChanged<CloudAccount> onDisconnect;

  /// Panes at least this wide put an account's buttons beside its name.
  static const _buttonsBesideFrom = 300.0;

  /// Whether another account can be connected (or the picker opened) now.
  bool get _canConnect =>
      service.opensFilePicker ||
      (service.available && service.usable(offline: offline));

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(16, 10, 8, 4),
          child: Row(
            spacing: 4,
            children: [
              Expanded(
                child: Text(
                  service.label(l10n),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: EncoreText.sans(
                    size: TextSize.title,
                    weight: FontWeight.w600,
                  ),
                ),
              ),
              if (offline)
                ImportMenuBadge(
                  l10n.importCloudOffline,
                  icon: TablerIcons.wifi_off,
                ),
              Tap(
                onTap: onClose,
                tooltip: l10n.commonClose,
                child: const Padding(
                  padding: EdgeInsets.all(11),
                  child: AppIcon(TablerIcons.x, size: 16),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
            child: accounts.isEmpty ? _first(context) : _accounts(context),
          ),
        ),
      ],
    );
  }

  /// Nothing connected yet: what connecting takes, and the button.
  Widget _first(BuildContext context) {
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 16,
      children: [
        Text(
          service.hint(l10n),
          style: EncoreText.sans(
            size: TextSize.body,
            color: EncoreColors.textSecondary,
          ),
        ),
        AmberButton(
          label: service.opensFilePicker
              ? l10n.importCloudOpenFilePicker
              : service == CloudService.webDav
              ? l10n.cloudWebDavTitle
              : l10n.importCloudConnectService(service.label(l10n)),
          height: 44,
          radius: 12,
          onTap: _canConnect ? onConnect : null,
        ),
      ],
    );
  }

  Widget _accounts(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final beside = box.maxWidth >= _buttonsBesideFrom;
      return ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: ColoredBox(
          color: EncoreColors.fill,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final a in accounts) ...[
                _account(context, a, beside: beside),
                Divider(height: 1, color: EncoreColors.divider),
              ],
              _addAnother(context),
            ],
          ),
        ),
      );
    },
  );

  Widget _account(
    BuildContext context,
    CloudAccount a, {
    required bool beside,
  }) {
    final l10n = context.l10n;
    final name = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          a.name,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: EncoreText.sans(
            size: TextSize.callout,
            weight: FontWeight.w500,
          ),
        ),
        Text(
          a.signedOut
              ? l10n.importCloudStatusSignedOut
              : l10n.importCloudConnected,
          style: EncoreText.sans(
            size: TextSize.caption,
            color: a.signedOut ? EncoreColors.rose : EncoreColors.textTertiary,
          ),
        ),
      ],
    );
    final buttons = Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 4,
      children: [
        Flexible(
          child: AmberButton(
            label: a.signedOut
                ? l10n.importCloudSignIn
                : service == CloudService.googleDrive
                ? l10n.importCloudPickFiles
                : l10n.importCloudOpenFiles,
            height: 40,
            radius: 10,
            horizontal: 14,
            onTap: service.usable(offline: offline)
                ? () => a.signedOut ? onReconnect(a) : onOpen(a)
                : null,
          ),
        ),
        Tap(
          onTap: () => onDisconnect(a),
          tooltip: l10n.importCloudDisconnect,
          radius: 10,
          child: Padding(
            padding: const EdgeInsets.all(11),
            child: AppIcon(
              TablerIcons.logout,
              size: 16,
              color: EncoreColors.textSecondary,
              directional: true,
            ),
          ),
        ),
      ],
    );
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(14, 10, 6, 10),
      child: beside
          ? Row(
              spacing: 10,
              children: [
                Expanded(child: name),
                buttons,
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 8,
              children: [name, buttons],
            ),
    );
  }

  /// The box's last row.
  Widget _addAnother(BuildContext context) {
    final color = _canConnect ? EncoreColors.amber : EncoreColors.disabledText;
    return Tap(
      onTap: _canConnect ? onConnect : null,
      radius: 0,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
        child: Row(
          spacing: 12,
          children: [
            AppIcon(TablerIcons.plus, size: 14, color: color),
            Expanded(
              child: Text(
                context.l10n.importCloudAddAccount,
                style: EncoreText.sans(
                  size: TextSize.callout,
                  weight: FontWeight.w500,
                  color: color,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
