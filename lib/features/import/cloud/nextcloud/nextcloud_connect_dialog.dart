import 'dart:async';

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/app_work.dart';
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
import '../widgets/cloud_dialog.dart';
import '../widgets/cloud_field.dart';
import 'nextcloud_login.dart';

/// Asks for a Nextcloud's address, signs in on its page in the browser
/// (Login Flow v2), checks the files answer, and saves the account.
/// Returns it, or null if cancelled.
Future<CloudAccount?> connectNextcloud(
  BuildContext context, {
  CloudAccounts? accounts,
  http.Client? client,
}) => showCloudDialog<CloudAccount>(
  context,
  child: NextcloudConnectView(
    accounts: accounts ?? CloudAccounts.shared,
    client: client,
  ),
);

class NextcloudConnectView extends StatefulWidget {
  const NextcloudConnectView({
    required this.accounts,
    this.client,
    this.signIn,
    this.openPage,
    super.key,
  });

  final CloudAccounts accounts;
  final http.Client? client;

  /// Stands in for the sign-in (tests).
  final NextcloudSignIn Function()? signIn;

  /// Opens the sign-in page (tests: records it).
  final Future<bool> Function(Uri page)? openPage;

  @override
  State<NextcloudConnectView> createState() => _NextcloudConnectViewState();
}

class _NextcloudConnectViewState extends State<NextcloudConnectView> {
  String _server = '';
  Object? _error;
  bool _busy = false;

  /// The running sign-in, while the browser page is open.
  NextcloudSignIn? _signIn;
  Uri? _page;

  /// Counts sign-ins, so a cancelled one's late answer is ignored.
  int _run = 0;

  @override
  void dispose() {
    _signIn?.cancel();
    super.dispose();
  }

  Future<bool> _open(Uri page) =>
      (widget.openPage ??
      (u) => launchUrl(u, mode: LaunchMode.externalApplication))(page);

  Future<void> _connect() async {
    final run = ++_run;
    final signIn =
        widget.signIn?.call() ?? NextcloudSignIn(client: widget.client);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final (:page, :endpoint, :token) = await signIn.start(_server);
      if (!mounted || run != _run) return;
      setState(() {
        _signIn = signIn;
        _page = page;
      });
      final login = await AppWork.during(() async {
        await _open(page);
        return signIn.poll(endpoint, token);
      });
      await WebDavDrive(
        server: login.dav.toString(),
        user: login.loginName,
        password: login.appPassword,
        client: widget.client,
      ).check();
      // Cancelled while the server was answering: keep nothing.
      if (!mounted || run != _run) return;
      final account = await widget.accounts.connected(
        service: CloudService.nextcloud,
        name: login.name,
        server: login.dav.toString(),
        user: login.loginName,
        secret: login.appPassword,
      );
      if (mounted && run == _run) closeOwnRoute(context, account);
    } on NextcloudCancelled {
      if (mounted && run == _run) _reset(null);
    } on Object catch (e) {
      if (mounted && run == _run) _reset(e);
    }
  }

  void _reset(Object? error) => setState(() {
    _busy = false;
    _signIn = null;
    _page = null;
    _error = error;
  });

  void _cancel() {
    if (_signIn case final s?) {
      s.cancel();
      _run++;
      _reset(null);
    } else {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final page = _page;
    return SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          CloudDialogTitle(l10n.nextcloudConnectTitle),
          Text(
            l10n.nextcloudConnectNote,
            style: EncoreText.sans(
              size: TextSize.footnote,
              color: EncoreColors.textTertiary,
            ),
          ),
          if (page == null)
            SyncField(
              label: l10n.cloudFieldServer,
              hint: 'cloud.example.com',
              keyboard: TextInputType.url,
              value: _server,
              onChanged: (v) => _server = v,
            )
          else
            Row(
              spacing: 12,
              children: [
                const SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: EncoreColors.amber,
                  ),
                ),
                Expanded(
                  child: Text(
                    l10n.nextcloudConnectWaiting,
                    style: EncoreText.sans(
                      size: TextSize.footnote,
                      color: EncoreColors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          if (_error case final e?) ...[
            CloudErrorText(cloudErrorText(l10n, e)),
            if (isUnexpected(e)) ReportLink('connecting Nextcloud', e),
          ],
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            spacing: 8,
            children: [
              if (page != null)
                SoftButton(
                  label: l10n.nextcloudConnectOpenAgain,
                  icon: TablerIcons.external_link,
                  height: 38,
                  radius: 10,
                  fontSize: 13,
                  horizontal: 14,
                  onTap: () => unawaited(_open(page)),
                ),
              SoftButton(
                label: l10n.commonCancel,
                height: 38,
                radius: 10,
                fontSize: 13,
                horizontal: 14,
                onTap: _cancel,
              ),
              if (page == null)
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
