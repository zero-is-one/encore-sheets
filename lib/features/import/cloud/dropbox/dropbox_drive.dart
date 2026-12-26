import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/own_route.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../cloud_accounts.dart';
import '../cloud_drive.dart';
import '../cloud_service.dart';
import '../oauth/oauth.dart';
import '../widgets/cloud_dialog.dart';
import 'dropbox_api.dart';

/// Browsing a Dropbox account (import, and choosing a sync folder).
/// Entries' ids are their Dropbox paths ("/Scores/Bach").
class DropboxDrive implements CloudDrive {
  DropboxDrive({required this.tokens, this.client, DropboxApi? api})
    : _api = api ?? DropboxApi.of(tokens, client: client);

  final OAuthTokenStore tokens;
  final http.Client? client;
  final DropboxApi _api;

  static Future<T> _guard<T>(Future<T> Function() call) async {
    try {
      return await call();
    } on DropboxFailure catch (e) {
      if (e.auth || e.status == 403) {
        throw CloudError(CloudProblem.badLogin, status: e.status);
      }
      if (e.unreachable) throw const CloudError(CloudProblem.unreachable);
      if (e.summary.contains('not_folder')) {
        throw const CloudError(CloudProblem.notFolder);
      }
      throw CloudError(CloudProblem.status, status: e.status);
    }
  }

  @override
  Future<void> check() => _guard(() async {
    await _api.rpc('users/get_current_account', null);
  });

  @override
  Future<List<CloudEntry>> list(CloudEntry? folder) => _guard(() async {
    final out = <CloudEntry>[];
    var page = await _api.rpc('files/list_folder', {
      'path': folder?.id ?? '',
      'include_deleted': false,
      'limit': 2000,
    });
    while (true) {
      for (final raw in (page['entries'] as List?) ?? const []) {
        if (raw is! Map) continue;
        final e = raw.cast<String, Object?>();
        final tag = e['.tag'];
        if (tag != 'file' && tag != 'folder') continue;
        final entry = _entry(e);
        if (entry.folder || entry.importable) out.add(entry);
      }
      if (page['has_more'] != true) break;
      page = await _api.rpc('files/list_folder/continue', {
        'cursor': page['cursor'],
      });
    }
    out.sort((a, b) {
      if (a.folder != b.folder) return a.folder ? -1 : 1;
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
    return out;
  });

  static CloudEntry _entry(Map<String, Object?> e) => CloudEntry(
    id: e['path_display'] as String? ?? e['path_lower'] as String? ?? '',
    name: e['name'] as String? ?? '',
    folder: e['.tag'] == 'folder',
    size: (e['size'] as num?)?.toInt(),
    modified: DateTime.tryParse(e['server_modified'] as String? ?? ''),
  );

  @override
  Future<CloudEntry?> latest(CloudEntry file) => _guard(() async {
    try {
      return _entry(await _api.rpc('files/get_metadata', {'path': file.id}));
    } on DropboxFailure catch (e) {
      if (e.notFound) return null;
      rethrow;
    }
  });

  @override
  Future<Uint8List> download(CloudEntry file) => _guard(() async {
    final r = await _api.content('files/download', {'path': file.id});
    return _api.read(r);
  });

  /// The signed-in account's name for the account list: its email, else
  /// its display name.
  static Future<String> accountName(DropboxApi api) async {
    final j = await api.rpc('users/get_current_account', null);
    final email = j['email'] as String? ?? '';
    if (email.isNotEmpty) return email;
    final name = (j['name'] as Map?)?['display_name'] as String? ?? '';
    return name.isNotEmpty ? name : 'Dropbox';
  }
}

/// Signs in to Dropbox in the browser and adds the account. Null if
/// cancelled.
Future<CloudAccount?> connectDropbox(
  BuildContext context, {
  CloudAccounts? accounts,
  http.Client? client,
}) => showCloudDialog<CloudAccount>(
  context,
  child: DropboxConnectView(
    accounts: accounts ?? CloudAccounts.shared,
    client: client,
  ),
);

/// Waits while the user signs in to Dropbox in the browser, then saves
/// the account and closes with it. Cancel closes with null.
class DropboxConnectView extends StatefulWidget {
  const DropboxConnectView({
    required this.accounts,
    this.client,
    this.signIn,
    super.key,
  });

  final CloudAccounts accounts;
  final http.Client? client;

  /// Stands in for the browser sign-in (tests).
  final Future<OAuthTokens> Function()? signIn;

  @override
  State<DropboxConnectView> createState() => _DropboxConnectViewState();
}

class _DropboxConnectViewState extends State<DropboxConnectView> {
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _connect();
  }

  Future<void> _connect() async {
    if (_failed) setState(() => _failed = false);
    try {
      final tokens =
          await (widget.signIn?.call() ??
              oauthSignIn(oauthConfigFor(CloudService.dropbox)));
      if (!mounted) return;
      final name = await DropboxDrive.accountName(
        DropboxApi(
          token: ({bool forceRefresh = false}) async => tokens.access,
          client: widget.client,
        ),
      );
      if (!mounted) return;
      final account = await widget.accounts.connected(
        service: CloudService.dropbox,
        name: name,
        secret: jsonEncode(tokens.toJson()),
      );
      if (mounted) closeOwnRoute(context, account);
    } on OAuthFailed {
      if (mounted) closeOwnRoute(context);
    } on Object {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        CloudDialogTitle(l10n.dropboxConnectTitle),
        if (!_failed)
          Row(
            spacing: 10,
            children: [
              const SizedBox.square(
                dimension: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              Expanded(
                child: Text(
                  l10n.dropboxWaiting,
                  style: EncoreText.sans(
                    size: TextSize.footnote,
                    color: EncoreColors.textSecondary,
                  ),
                ),
              ),
            ],
          )
        else
          CloudErrorText(l10n.dropboxErrSignIn),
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
            if (_failed)
              AmberButton(
                label: l10n.commonRetry,
                icon: TablerIcons.refresh,
                height: 38,
                radius: 10,
                fontSize: 13,
                horizontal: 14,
                onTap: _connect,
              ),
          ],
        ),
      ],
    );
  }
}
