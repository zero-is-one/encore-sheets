import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/friendly_error.dart';
import '../../../../core/l10n/l10n.dart';
import '../../../../core/own_route.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../../../report/problem_messages.dart';
import '../cloud_accounts.dart';
import '../cloud_drive.dart';
import '../cloud_service.dart';
import '../webdav_drive.dart';
import 'cloud_dialog.dart';
import 'cloud_field.dart';

/// Asks for a WebDAV server's address and login, checks it answers, and
/// saves the account. Returns it, or null if cancelled.
Future<CloudAccount?> connectWebDav(
  BuildContext context, {
  CloudAccounts? accounts,
  http.Client? client,
}) => showCloudDialog<CloudAccount>(
  context,
  child: WebDavConnectForm(
    accounts: accounts ?? CloudAccounts.shared,
    client: client,
  ),
);

class WebDavConnectForm extends StatefulWidget {
  const WebDavConnectForm({required this.accounts, this.client, super.key});

  final CloudAccounts accounts;
  final http.Client? client;

  @override
  State<WebDavConnectForm> createState() => _WebDavConnectFormState();
}

class _WebDavConnectFormState extends State<WebDavConnectForm> {
  String _server = '';
  String _user = '';
  String _password = '';
  bool _busy = false;
  Object? _error;

  Future<void> _connect() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      // A login typed into the address goes where the others do.
      final (:address, user: named, password: given) = WebDavDrive.split(
        _server,
      );
      final user = _user.trim().isEmpty ? named : _user.trim();
      final password = _password.isEmpty ? given : _password;
      await WebDavDrive(
        server: address.toString(),
        user: user,
        password: password,
        client: widget.client,
      ).check();
      // Cancelled while the server was answering: keep nothing.
      if (!mounted) return;
      final account = await widget.accounts.connected(
        service: CloudService.webDav,
        name: user.isEmpty ? address.host : '$user@${address.host}',
        server: address.toString(),
        user: user,
        secret: password,
      );
      if (mounted) closeOwnRoute(context, account);
    } on Object catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          CloudDialogTitle(l10n.cloudWebDavTitle),
          Text(
            l10n.cloudWebDavNote,
            style: EncoreText.sans(
              size: TextSize.footnote,
              color: EncoreColors.textTertiary,
            ),
          ),
          SyncField(
            label: l10n.cloudFieldServer,
            hint: 'https://cloud.example.com/dav',
            keyboard: TextInputType.url,
            value: _server,
            onChanged: (v) => _server = v,
          ),
          SyncField(
            label: l10n.cloudFieldUser,
            hint: l10n.cloudFieldOptional,
            value: _user,
            onChanged: (v) => _user = v,
          ),
          SyncField(
            label: l10n.cloudFieldPassword,
            hint: l10n.cloudFieldOptional,
            value: _password,
            obscure: true,
            onChanged: (v) => _password = v,
          ),
          if (_error case final e?) ...[
            CloudErrorText(cloudErrorText(l10n, e)),
            if (isUnexpected(e)) ReportLink('connecting a WebDAV server', e),
          ],
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            spacing: 8,
            children: [
              SoftButton(
                label: l10n.commonCancel,
                height: 38,
                radius: 10,
                fontSize: 13,
                horizontal: 14,
                onTap: () => Navigator.of(context).pop(),
              ),
              AmberButton(
                label: _busy ? l10n.cloudConnecting : l10n.cloudConnect,
                icon: TablerIcons.plug_connected,
                height: 38,
                radius: 10,
                fontSize: 13,
                horizontal: 14,
                onTap: _busy ? null : _connect,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
