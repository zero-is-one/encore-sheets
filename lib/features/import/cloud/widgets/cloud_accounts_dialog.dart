import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/net/network_status.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../cloud_accounts.dart';
import '../cloud_service.dart';
import 'cloud_service_pane.dart';

/// Opens the Cloud accounts window on [initial] (null: the first connected
/// account's service). Every choice but Disconnect closes it first, then
/// runs its callback.
Future<void> showCloudAccountsDialog(
  BuildContext context, {
  required ValueChanged<CloudAccount> onOpen,
  required ValueChanged<CloudAccount> onReconnect,
  required ValueChanged<CloudService> onConnect,
  required VoidCallback onPickFiles,
  required ValueChanged<CloudAccount> onDisconnect,
  CloudService? initial,
}) => showDialog<void>(
  context: context,
  barrierColor: EncoreColors.scrim,
  builder: (context) {
    void leave(VoidCallback then) {
      Navigator.of(context).pop();
      then();
    }

    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.all(24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 600, maxHeight: 380),
        child: FrostedPanel(
          padding: EdgeInsets.zero,
          child: ListenableBuilder(
            listenable: Listenable.merge([
              CloudAccounts.shared,
              NetworkStatus.shared,
            ]),
            builder: (context, _) => CloudAccountsPanel(
              accounts: CloudAccounts.shared.all,
              offline: NetworkStatus.shared.offline,
              initial: initial,
              onClose: () => Navigator.of(context).pop(),
              onOpen: (a) => leave(() => onOpen(a)),
              onReconnect: (a) => leave(() => onReconnect(a)),
              onConnect: (s) => leave(() => onConnect(s)),
              onPickFiles: () => leave(onPickFiles),
              onDisconnect: onDisconnect,
            ),
          ),
        ),
      ),
    );
  },
);

/// The Cloud accounts window: the services down the left, and the picked
/// one's accounts on the right. Narrow, the left side is icons only.
class CloudAccountsPanel extends StatefulWidget {
  const CloudAccountsPanel({
    required this.accounts,
    required this.onClose,
    required this.onOpen,
    required this.onReconnect,
    required this.onConnect,
    required this.onPickFiles,
    required this.onDisconnect,
    this.offline = false,
    this.initial,
    super.key,
  });

  final List<CloudAccount> accounts;

  /// No network: only iCloud Drive's file picker opens (and what's
  /// [CloudService.usable]), and accounts can still be disconnected.
  final bool offline;

  /// The service shown first.
  final CloudService? initial;
  final VoidCallback onClose;
  final ValueChanged<CloudAccount> onOpen;

  /// Signs a [CloudAccount.signedOut] account in again.
  final ValueChanged<CloudAccount> onReconnect;

  /// Connects a first or another account of a service.
  final ValueChanged<CloudService> onConnect;

  /// Opens the system file picker (iCloud Drive).
  final VoidCallback onPickFiles;
  final ValueChanged<CloudAccount> onDisconnect;

  /// Panels at least this wide name the services beside their icons.
  static const namesFrom = 480.0;

  @override
  State<CloudAccountsPanel> createState() => _CloudAccountsPanelState();
}

class _CloudAccountsPanelState extends State<CloudAccountsPanel> {
  late CloudService? _picked =
      widget.initial ?? widget.accounts.firstOrNull?.service;

  List<CloudAccount> _of(CloudService s) => [
    for (final a in widget.accounts)
      if (a.service == s) a,
  ];

  @override
  Widget build(BuildContext context) {
    // Services this build can't connect are left out, unless an account of
    // one is here (from a backup), so it can be disconnected.
    final services = [
      for (final s in CloudService.values)
        if (s.available || s.opensFilePicker || _of(s).isNotEmpty) s,
    ];
    final picked = services.contains(_picked) ? _picked! : services.first;
    return LayoutBuilder(
      builder: (context, box) {
        final names = box.maxWidth >= CloudAccountsPanel.namesFrom;
        return Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              width: names ? 210 : 64,
              child: ColoredBox(
                color: EncoreColors.fillFaint,
                child: _services(services, picked, names: names),
              ),
            ),
            VerticalDivider(width: 1, color: EncoreColors.divider),
            Expanded(
              child: CloudServicePane(
                key: ValueKey(picked),
                service: picked,
                accounts: _of(picked),
                offline: widget.offline,
                onClose: widget.onClose,
                onOpen: widget.onOpen,
                onReconnect: widget.onReconnect,
                onConnect: () => picked.opensFilePicker
                    ? widget.onPickFiles()
                    : widget.onConnect(picked),
                onDisconnect: widget.onDisconnect,
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _services(
    List<CloudService> services,
    CloudService picked, {
    required bool names,
  }) => ListView(
    padding: const EdgeInsets.all(8),
    children: [
      if (names)
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(8, 10, 8, 12),
          child: Text(
            context.l10n.importCloudAccounts,
            style: EncoreText.serif(size: TextSize.title),
          ),
        ),
      for (final s in services)
        Padding(
          padding: const EdgeInsets.only(bottom: 2),
          child: _ServiceRow(
            service: s,
            accounts: _of(s),
            picked: s == picked,
            named: names,
            onTap: () => setState(() => _picked = s),
          ),
        ),
    ],
  );
}

/// A service on the left: its icon (tinted once connected), its name when
/// [named], and a dot: green connected, rose when an account is signed out.
class _ServiceRow extends StatelessWidget {
  const _ServiceRow({
    required this.service,
    required this.accounts,
    required this.picked,
    required this.named,
    required this.onTap,
  });

  final CloudService service;
  final List<CloudAccount> accounts;
  final bool picked;
  final bool named;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final name = service.label(l10n);
    final connected = accounts.isNotEmpty;
    final signedOut = accounts.any((a) => a.signedOut);
    final icon = Container(
      width: 36,
      height: 36,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: connected
            ? service.tint.withValues(alpha: 0.16)
            : EncoreColors.fillRaised,
        borderRadius: BorderRadius.circular(8),
      ),
      child: AppIcon(
        service.icon,
        size: 14,
        color: connected ? service.tint : Colors.white,
      ),
    );
    final dot = !connected
        ? null
        : Semantics(
            label: signedOut
                ? l10n.importCloudStatusSignedOut
                : l10n.importCloudConnected,
            child: Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: signedOut ? EncoreColors.rose : EncoreColors.emerald,
              ),
            ),
          );
    return Tap(
      onTap: onTap,
      radius: 10,
      selected: picked,
      tooltip: named ? null : name,
      color: picked ? EncoreColors.fillActive : Colors.transparent,
      child: SizedBox(
        height: 48,
        child: named
            ? Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Row(
                  spacing: 10,
                  children: [
                    icon,
                    Expanded(
                      child: Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: EncoreText.sans(
                          size: TextSize.callout,
                          weight: FontWeight.w500,
                        ),
                      ),
                    ),
                    ?dot,
                  ],
                ),
              )
            : Stack(
                alignment: Alignment.center,
                children: [
                  icon,
                  if (dot != null)
                    PositionedDirectional(top: 4, end: 4, child: dot),
                ],
              ),
      ),
    );
  }
}
