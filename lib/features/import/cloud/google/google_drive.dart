import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/net/moving_send.dart';
import '../../../../core/own_route.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../../job/import_units.dart';
import '../cloud_accounts.dart';
import '../cloud_drive.dart';
import '../cloud_service.dart';
import '../oauth/oauth.dart';
import '../widgets/cloud_dialog.dart';

/// Browsing a Google Drive account (import, and choosing a sync folder),
/// with Drive API v3. With `drive.file` access the app only sees the
/// files and folders it made (or the user opened with it).
class GoogleDrive implements CloudDrive {
  GoogleDrive({required this.tokens, this.client});

  final OAuthTokenStore tokens;
  final http.Client? client;

  static const _api = 'https://www.googleapis.com/drive/v3';
  static const _folderMime = 'application/vnd.google-apps.folder';
  static const _timeout = Duration(seconds: 60);

  /// A GET with a fresh token, signing in again once on 401.
  Future<http.Response> _get(Uri uri) async {
    final c = client ?? http.Client();
    try {
      for (var refresh = false; ; refresh = true) {
        final token = await tokens.accessToken(forceRefresh: refresh);
        final r = await getWhileMoving(
          c,
          uri,
          _timeout,
          headers: {'Authorization': 'Bearer $token'},
        );
        if (r.statusCode == 401 && !refresh) continue;
        if (r.statusCode == 401) throw const CloudError(CloudProblem.badLogin);
        if (r.statusCode >= 300) {
          throw CloudError(CloudProblem.status, status: r.statusCode);
        }
        return r;
      }
    } on OAuthFailed {
      throw const CloudError(CloudProblem.badLogin);
    } on IOException {
      throw const CloudError(CloudProblem.unreachable);
    } on TimeoutException {
      throw const CloudError(CloudProblem.unreachable);
    } on http.ClientException {
      throw const CloudError(CloudProblem.unreachable);
    } finally {
      if (client == null) c.close();
    }
  }

  @override
  Future<void> check() async {
    await _get(Uri.parse('$_api/about?fields=user'));
  }

  @override
  Future<List<CloudEntry>> list(CloudEntry? folder) async {
    final id = folder?.id ?? 'root';
    final out = <CloudEntry>[];
    String? page;
    do {
      final r = await _get(
        Uri.parse('$_api/files').replace(
          queryParameters: {
            'q':
                "'${id.replaceAll(r'\', r'\\').replaceAll("'", r"\'")}' "
                'in parents and trashed=false',
            'fields': 'nextPageToken,files(id,name,mimeType,size,modifiedTime)',
            'pageSize': '1000',
            'spaces': 'drive',
            'pageToken': ?page,
          },
        ),
      );
      final j = (jsonDecode(r.body) as Map).cast<String, Object?>();
      for (final f in (j['files'] as List?) ?? const []) {
        final m = (f as Map).cast<String, Object?>();
        final e = CloudEntry(
          id: m['id'] as String? ?? '',
          name: m['name'] as String? ?? '',
          folder: m['mimeType'] == _folderMime,
          size: int.tryParse('${m['size'] ?? ''}'),
          modified: DateTime.tryParse('${m['modifiedTime'] ?? ''}'),
        );
        if (e.id.isNotEmpty && (e.folder || e.importable)) out.add(e);
      }
      page = j['nextPageToken'] as String?;
    } while (page != null && page.isNotEmpty);
    out.sort((a, b) {
      if (a.folder != b.folder) return a.folder ? -1 : 1;
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
    return out;
  }

  @override
  Future<CloudEntry?> latest(CloudEntry file) async {
    final http.Response r;
    try {
      r = await _get(
        Uri.parse(
          // On a shared drive too, where a picked file may be.
          '$_api/files/${file.id}?fields=id,name,size,modifiedTime,trashed'
          '&supportsAllDrives=true',
        ),
      );
    } on CloudError catch (e) {
      if (e.status == 404) return null;
      rethrow;
    }
    final m = (jsonDecode(utf8.decode(r.bodyBytes)) as Map)
        .cast<String, Object?>();
    if (m['trashed'] == true) return null;
    return entryOf(file.id, m);
  }

  /// The file [id] as Drive's answer [m] describes it. The importer goes by
  /// the extension, which Drive's names often lack: one that's missing is
  /// added from the type.
  static CloudEntry entryOf(String id, Map<String, Object?> m) => CloudEntry(
    id: id,
    name: _named(m['name'] as String? ?? id, m['mimeType']),
    size: int.tryParse('${m['size'] ?? ''}'),
    modified: DateTime.tryParse('${m['modifiedTime'] ?? ''}'),
  );

  static String _named(String name, Object? type) {
    if (ImportKind.importable.contains(extensionOf(name))) return name;
    // ("Op.27" has no extension of a PDF.)
    final extension = _extensions[type];
    return extension == null ? name : '$name.$extension';
  }

  /// The extension that goes with a type.
  static const _extensions = {
    'application/pdf': 'pdf',
    'image/jpeg': 'jpg',
    'image/png': 'png',
    'image/tiff': 'tif',
    'image/gif': 'gif',
    'image/bmp': 'bmp',
    'image/x-ms-bmp': 'bmp',
    'image/webp': 'webp',
    'application/vnd.openxmlformats-officedocument.wordprocessingml.document':
        'docx',
    'application/vnd.recordare.musicxml+xml': 'musicxml',
    'application/vnd.recordare.musicxml': 'mxl',
    'text/vnd.abc': 'abc',
  };

  @override
  Future<Uint8List> download(CloudEntry file) async => (await _get(
    Uri.parse('$_api/files/${file.id}?alt=media&supportsAllDrives=true'),
  )).bodyBytes;

  /// The signed-in user's email (or name), read with a fresh [access]
  /// token.
  static Future<String> accountName(
    String access, {
    http.Client? client,
  }) async {
    final c = client ?? http.Client();
    try {
      final r = await c
          .get(
            Uri.parse('$_api/about?fields=user(emailAddress,displayName)'),
            headers: {'Authorization': 'Bearer $access'},
          )
          .timeout(_timeout);
      if (r.statusCode >= 300) {
        throw CloudError(CloudProblem.status, status: r.statusCode);
      }
      final user = ((jsonDecode(r.body) as Map)['user'] as Map?) ?? const {};
      final email = user['emailAddress'] as String? ?? '';
      final name = user['displayName'] as String? ?? '';
      return email.isNotEmpty ? email : name;
    } finally {
      if (client == null) c.close();
    }
  }
}

/// Signs in to Google Drive in the browser and adds the account. Null if
/// cancelled. A small dialog waits (with Cancel) while the browser is open.
Future<CloudAccount?> connectGoogleDrive(
  BuildContext context, {
  CloudAccounts? accounts,
  @visibleForTesting Future<OAuthTokens> Function()? signIn,
  @visibleForTesting http.Client? client,
}) => showCloudDialog<CloudAccount>(
  context,
  child: GoogleConnectWait(
    accounts: accounts ?? CloudAccounts.shared,
    signIn:
        signIn ?? () => oauthSignIn(oauthConfigFor(CloudService.googleDrive)),
    client: client,
  ),
);

/// Waits for the browser sign-in, then adds the account and closes with
/// it.
class GoogleConnectWait extends StatefulWidget {
  const GoogleConnectWait({
    required this.accounts,
    required this.signIn,
    this.client,
    super.key,
  });

  final CloudAccounts accounts;
  final Future<OAuthTokens> Function() signIn;
  final http.Client? client;

  @override
  State<GoogleConnectWait> createState() => _GoogleConnectWaitState();
}

class _GoogleConnectWaitState extends State<GoogleConnectWait> {
  bool _failed = false;

  /// Counts sign-ins, so a cancelled one's late answer is ignored.
  int _run = 0;

  @override
  void initState() {
    super.initState();
    unawaited(_start());
  }

  @override
  void dispose() {
    _run++;
    super.dispose();
  }

  Future<void> _start() async {
    final run = ++_run;
    if (_failed) setState(() => _failed = false);
    try {
      final tokens = await widget.signIn();
      if (run != _run) return;
      final name = await GoogleDrive.accountName(
        tokens.access,
        client: widget.client,
      );
      if (run != _run || !mounted) return;
      final fallback = context.l10n.cloudServiceGoogleDrive;
      final account = await widget.accounts.connected(
        service: CloudService.googleDrive,
        name: name.isEmpty ? fallback : name,
        secret: jsonEncode(tokens.toJson()),
      );
      if (mounted && run == _run) closeOwnRoute(context, account);
    } on Object catch (e) {
      debugPrint('Google Drive sign-in failed: $e');
      if (mounted && run == _run) setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        CloudDialogTitle(l10n.googleDriveConnectTitle),
        if (!_failed)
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
                  l10n.googleDriveConnectWaiting,
                  style: EncoreText.sans(
                    size: TextSize.footnote,
                    color: EncoreColors.textSecondary,
                  ),
                ),
              ),
            ],
          )
        else
          CloudErrorText(l10n.googleDriveConnectFailed),
        Text(
          l10n.googleDriveConnectNote,
          style: EncoreText.sans(
            size: TextSize.footnote,
            color: EncoreColors.textTertiary,
          ),
        ),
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
                onTap: _start,
              ),
          ],
        ),
      ],
    );
  }
}
