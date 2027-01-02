import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/library/pdf_sources.dart';
import '../../../../core/net/moving_send.dart';
import '../../../../core/own_route.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/app_toast.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../../job/import_units.dart';
import '../cloud_accounts.dart';
import '../cloud_drive.dart';
import '../cloud_service.dart';
import '../cloud_source.dart';
import '../downloaded_files.dart';
import '../oauth/oauth.dart';
import '../widgets/cloud_dialog.dart';
import 'google_drive.dart';

/// Sign-in with Google's own file picker (`trigger_onepick`): Google shows
/// the picker in the browser and sends the picked files' ids back with the
/// sign-in. Only `drive.file` may be asked for here, so the app can then
/// read those files (and keeps seeing them). [account] is the one Google
/// suggests signing in with.
/// https://developers.google.com/workspace/drive/picker/guides/desktop-mobile-picker
OAuthConfig googlePickerConfig({CloudAccount? account}) =>
    oauthConfigFor(CloudService.googleDrive).copyWith(
      scopes: const ['https://www.googleapis.com/auth/drive.file'],
      extra: {
        'trigger_onepick': 'true',
        'allow_multiple': 'true',
        'prompt': 'consent',
        if (account != null && account.name.contains('@'))
          'login_hint': account.name,
      },
    );

/// Picks files in Google Drive's own picker and downloads the importable
/// ones. Null if cancelled or none came back. Picking is also how a Google
/// account is connected for importing: the one signed in with is kept.
/// [account] is the connected one to pick from (null: any). [before] is asked
/// about the importable ones, by name, before they're downloaded: false
/// cancels.
Future<List<XFile>?> pickFromGoogle(
  BuildContext context, {
  CloudAccount? account,
  Future<bool> Function(List<XFile> named)? before,
}) => showCloudDialog<List<XFile>>(
  context,
  child: GooglePickView(
    accounts: CloudAccounts.shared,
    account: account,
    before: before,
  ),
);

/// Why picking stopped: the sign-in failed, or it gave no files.
enum _Problem { signIn, noFiles }

class GooglePickView extends StatefulWidget {
  const GooglePickView({
    required this.accounts,
    this.account,
    this.before,
    this.authorize,
    this.client,
    super.key,
  });

  /// Where the account signed in with is kept.
  final CloudAccounts accounts;
  final CloudAccount? account;
  final Future<bool> Function(List<XFile> named)? before;

  /// Stands in for the browser sign-in (tests).
  final Future<({OAuthTokens tokens, Map<String, String> answer})> Function()?
  authorize;
  final http.Client? client;

  @override
  State<GooglePickView> createState() => _GooglePickViewState();
}

class _GooglePickViewState extends State<GooglePickView> {
  static const _api = 'https://www.googleapis.com/drive/v3';
  static const _fields = 'name,mimeType,size,modifiedTime';

  /// Files on shared drives (a school's, a church's) too: without it Drive
  /// says there are none.
  static const _all = '&supportsAllDrives=true';

  /// What went wrong, or null.
  _Problem? _problem;

  /// How many of the picked files were left out: not importable, or not
  /// downloaded.
  int _leftOut = 0;

  /// While downloading: how many are done, of how many.
  (int, int)? _progress;

  /// Counts runs, so a cancelled one's late answer is ignored.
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
    if (_problem != null) setState(() => _problem = null);
    _leftOut = 0;
    var signedIn = false;
    try {
      final (
        :tokens,
        :answer,
      ) = await (widget.authorize ??
          () => oauthAuthorize(googlePickerConfig(account: widget.account)))();
      if (run != _run) return;
      signedIn = true;
      final account = await _keepAccount(tokens, run);
      if (account == null || run != _run) return;
      final ids = (answer['picked_file_ids'] ?? '')
          .split(',')
          .map((s) => s.trim())
          .where((s) => s.isNotEmpty)
          .toList();
      if (ids.isEmpty) throw const OAuthFailed('nothing picked');
      final got = await _download(ids, tokens.access, account, run);
      if (run != _run || !mounted) return;
      if (got == null) return closeOwnRoute(context);
      final (:files, :leftOut) = got;
      _leftOut = leftOut;
      if (files.isEmpty) throw const OAuthFailed('nothing importable');
      if (leftOut > 0) {
        showAppToast(context, context.l10n.importIncomingUnreadable(leftOut));
      }
      closeOwnRoute(context, files);
    } on Object catch (e) {
      debugPrint('Google Drive picker: $e');
      if (mounted && run == _run) {
        setState(() {
          // Closing Google's page without allowing it is a "no", not a fault.
          final refused = e is OAuthFailed && e.reason == 'access_denied';
          _problem = signedIn || refused ? _Problem.noFiles : _Problem.signIn;
          _progress = null;
        });
      }
    }
  }

  /// Connects the account signed in with, even when nothing was picked.
  /// Null when cancelled meanwhile.
  Future<CloudAccount?> _keepAccount(OAuthTokens tokens, int run) async {
    final fallback = context.l10n.cloudServiceGoogleDrive;
    final name = await GoogleDrive.accountName(
      tokens.access,
      client: widget.client,
    );
    if (run != _run) return null;
    return widget.accounts.signedIn(
      service: CloudService.googleDrive,
      name: name.isEmpty ? fallback : name,
      secret: jsonEncode(tokens.toJson()),
    );
  }

  /// How many files are asked for at once.
  static const _atOnce = 4;

  /// Each picked file the importer reads, downloaded. The others, and any
  /// that can't be, are left out and counted. Null when [GooglePickView.before]
  /// said no.
  Future<({List<XFile> files, int leftOut})?> _download(
    List<String> ids,
    String access,
    CloudAccount account,
    int run,
  ) async {
    final c = widget.client ?? http.Client();
    final headers = {'Authorization': 'Bearer $access'};
    try {
      final entries = (await _each(ids, run, (id) async {
        final meta = await _get(
          c,
          '$_api/files/$id?fields=$_fields$_all',
          headers,
        );
        final entry = GoogleDrive.entryOf(
          id,
          (jsonDecode(utf8.decode(meta)) as Map).cast(),
        );
        final wanted = ImportKind.importable.contains(extensionOf(entry.name));
        return wanted ? entry : null;
      })).nonNulls.toList();
      if (run != _run) return null;
      if (widget.before case final before? when entries.isNotEmpty) {
        final go = await before([
          for (final e in entries) cloudFile(e.name, Uint8List(0)),
        ]);
        if (!go || run != _run) return null;
      }
      final files = (await _each(entries, run, (entry) async {
        final bytes = await _get(
          c,
          '$_api/files/${entry.id}?alt=media$_all',
          headers,
        );
        final file = await DownloadedFiles.shared.keep(entry.name, bytes);
        fileSources[file] = cloudSource(account, entry);
        return file;
      })).nonNulls.toList();
      return (files: files, leftOut: ids.length - files.length);
    } finally {
      if (widget.client == null) c.close();
    }
  }

  /// What [get] gives for each of [items], in their order, a few at once;
  /// null for one it fails for. Shows how many are done.
  Future<List<R?>> _each<T, R>(
    List<T> items,
    int run,
    Future<R?> Function(T item) get,
  ) async {
    final out = List<R?>.filled(items.length, null);
    var next = 0;
    var done = 0;
    void show() {
      if (mounted && run == _run && done < items.length) {
        setState(() => _progress = (done, items.length));
      }
    }

    Future<void> work() async {
      while (next < items.length && run == _run) {
        final i = next++;
        try {
          out[i] = await get(items[i]);
        } on Object catch (e) {
          debugPrint('Google Drive picker: $e');
        }
        done++;
        show();
      }
    }

    show();
    await Future.wait([for (var i = 0; i < _atOnce; i++) work()]);
    return out;
  }

  static Future<Uint8List> _get(
    http.Client c,
    String url,
    Map<String, String> headers,
  ) async {
    final r = await getWhileMoving(
      c,
      Uri.parse(url),
      const Duration(seconds: 60),
      headers: headers,
    );
    if (r.statusCode >= 300) throw HttpException('${r.statusCode} $url');
    return r.bodyBytes;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final progress = _progress;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        CloudDialogTitle(l10n.googlePickTitle),
        if (_problem case final problem?)
          CloudErrorText(switch (problem) {
            _Problem.signIn => l10n.googleDriveConnectFailed,
            _Problem.noFiles when _leftOut > 0 => l10n.importIncomingUnreadable(
              _leftOut,
            ),
            _Problem.noFiles => l10n.googlePickNone,
          })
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
                  progress == null
                      ? l10n.googlePickWaiting
                      : l10n.cloudBrowseDownloading(
                          progress.$1 + 1,
                          progress.$2,
                        ),
                  style: EncoreText.sans(
                    size: TextSize.footnote,
                    color: EncoreColors.textSecondary,
                  ),
                ),
              ),
            ],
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
            if (_problem != null)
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
