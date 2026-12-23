import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';

import '../cloud_accounts.dart';
import '../cloud_drive.dart';
import '../cloud_service.dart';
import '../oauth/oauth.dart';
import '../widgets/cloud_dialog.dart';
import 'graph_client.dart';
import 'onedrive_connect_view.dart';

/// Browsing a OneDrive account (import, and choosing a sync folder),
/// through Microsoft Graph. An entry's [CloudEntry.id] is its path from
/// the drive's root ("/Music/Encore"), which a sync drive takes as its
/// folder.
class OneDriveDrive implements CloudDrive {
  OneDriveDrive({
    required this.tokens,
    this.client,
    Future<void> Function(Duration)? sleep,
  }) : _graph = GraphClient(tokens: tokens, client: client, sleep: sleep);

  final OAuthTokenStore tokens;
  final http.Client? client;
  final GraphClient _graph;

  static const _select = 'name,size,lastModifiedDateTime,file,folder';

  Future<T> _guard<T>(Future<T> Function() f) async {
    try {
      return await f();
    } on GraphOffline {
      throw const CloudError(CloudProblem.unreachable);
    } on OAuthFailed {
      throw const CloudError(CloudProblem.badLogin);
    }
  }

  static Never _fail(http.Response r) {
    if (r.statusCode == 401) throw const CloudError(CloudProblem.badLogin);
    throw CloudError(CloudProblem.status, status: r.statusCode);
  }

  @override
  Future<void> check() async {
    final (j, r) = await _guard(
      () => _graph.getJson(Uri.parse('${GraphClient.base}/me')),
    );
    if (j == null) _fail(r);
  }

  @override
  Future<List<CloudEntry>> list(CloudEntry? folder) async {
    final at = folder?.id ?? '';
    final (items, failed) = await _guard(
      () => _graph.collect(
        GraphClient.item(
          at,
          suffix: '/children',
          query: {r'$select': _select, r'$top': '200'},
        ),
      ),
    );
    if (items == null) _fail(failed!);
    final parent = at.split('/').where((s) => s.isNotEmpty).join('/');
    final shown = <CloudEntry>[];
    for (final j in items) {
      final name = j['name'] as String? ?? '';
      // Shared items added to the drive aren't reachable by path.
      if (name.isEmpty || (j['folder'] == null && j['file'] == null)) {
        continue;
      }
      final e = CloudEntry(
        id: parent.isEmpty ? '/$name' : '/$parent/$name',
        name: name,
        folder: j['folder'] != null,
        size: (j['size'] as num?)?.toInt(),
        modified: DateTime.tryParse(j['lastModifiedDateTime'] as String? ?? ''),
      );
      if (e.folder || e.importable) shown.add(e);
    }
    shown.sort((a, b) {
      if (a.folder != b.folder) return a.folder ? -1 : 1;
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
    return shown;
  }

  @override
  Future<CloudEntry?> latest(CloudEntry file) => _guard(() async {
    final (j, r) = await _graph.getJson(GraphClient.item(file.id));
    if (j == null) {
      if (r.statusCode == 404) return null;
      _fail(r);
    }
    return CloudEntry(
      id: file.id,
      name: j['name'] as String? ?? file.name,
      size: (j['size'] as num?)?.toInt(),
      modified: DateTime.tryParse(j['lastModifiedDateTime'] as String? ?? ''),
    );
  });

  @override
  Future<Uint8List> download(CloudEntry file) => _guard(() async {
    final (j, r) = await _graph.getJson(GraphClient.item(file.id));
    if (j == null) _fail(r);
    final url = j['@microsoft.graph.downloadUrl'] as String?;
    if (url == null) throw const CloudError(CloudProblem.status);
    // The link carries its own authorization.
    final got = await _graph.call(
      () => http.Request('GET', Uri.parse(url)),
      auth: false,
    );
    if (got.statusCode >= 300) _fail(got);
    return got.bodyBytes;
  });

  /// The signed-in user's email (or display name) for [accessToken].
  static Future<String> whoAmI(String accessToken, {http.Client? client}) =>
      _guardStatic(() async {
        final c = client ?? http.Client();
        try {
          final r = await c
              .get(
                Uri.parse('${GraphClient.base}/me'),
                headers: {'Authorization': 'Bearer $accessToken'},
              )
              .timeout(const Duration(seconds: 60));
          if (r.statusCode >= 300) _fail(r);
          final j = (jsonDecode(utf8.decode(r.bodyBytes)) as Map)
              .cast<String, Object?>();
          for (final k in ['mail', 'userPrincipalName', 'displayName']) {
            final v = j[k] as String?;
            if (v != null && v.trim().isNotEmpty) return v.trim();
          }
          return '';
        } finally {
          if (client == null) c.close();
        }
      });

  static Future<T> _guardStatic<T>(Future<T> Function() f) async {
    try {
      return await f();
    } on CloudError {
      rethrow;
    } on Exception {
      throw const CloudError(CloudProblem.unreachable);
    }
  }
}

/// Signs in to OneDrive in the browser and adds the account. Null if
/// cancelled. [signIn] and [client] stand in for the browser and Graph in
/// tests.
Future<CloudAccount?> connectOneDrive(
  BuildContext context, {
  CloudAccounts? accounts,
  Future<OAuthTokens> Function()? signIn,
  http.Client? client,
}) => showCloudDialog<CloudAccount>(
  context,
  child: OneDriveConnectView(
    signIn: () async {
      final tokens =
          await (signIn ??
              () => oauthSignIn(oauthConfigFor(CloudService.oneDrive)))();
      final name = await OneDriveDrive.whoAmI(tokens.access, client: client);
      return (tokens: tokens, name: name);
    },
    save: (tokens, name) => (accounts ?? CloudAccounts.shared).connected(
      service: CloudService.oneDrive,
      name: name,
      secret: jsonEncode(tokens.toJson()),
    ),
  ),
);
