import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../../job/import_units.dart';
import '../cloud_service.dart';
import '../oauth/oauth.dart';
import '../widgets/cloud_dialog.dart';

/// Sign-in with Google's own file picker (`trigger_onepick`): Google shows
/// the picker in the browser and sends the picked files' ids back with the
/// sign-in. Only `drive.file` may be asked for here, so the app can then
/// read those files (and keeps seeing them).
/// https://developers.google.com/workspace/drive/picker/guides/desktop-mobile-picker
OAuthConfig googlePickerConfig() => oauthConfigFor(CloudService.googleDrive)
    .copyWith(
      scopes: const ['https://www.googleapis.com/auth/drive.file'],
      extra: const {
        'trigger_onepick': 'true',
        'allow_multiple': 'true',
        'prompt': 'consent',
      },
    );

/// Picks files in Google Drive's own picker and downloads the importable
/// ones. Null if cancelled or none came back.
Future<List<XFile>?> pickFromGoogle(BuildContext context) =>
    showCloudDialog<List<XFile>>(context, child: const GooglePickView());

class GooglePickView extends StatefulWidget {
  const GooglePickView({this.authorize, this.client, super.key});

  /// Stands in for the browser sign-in (tests).
  final Future<({OAuthTokens tokens, Map<String, String> answer})> Function()?
  authorize;
  final http.Client? client;

  @override
  State<GooglePickView> createState() => _GooglePickViewState();
}

class _GooglePickViewState extends State<GooglePickView> {
  static const _api = 'https://www.googleapis.com/drive/v3';

  bool _failed = false;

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
    if (_failed) setState(() => _failed = false);
    try {
      final (:tokens, :answer) =
          await (widget.authorize ??
              () => oauthAuthorize(googlePickerConfig()))();
      if (run != _run) return;
      final ids = (answer['picked_file_ids'] ?? '')
          .split(',')
          .map((s) => s.trim())
          .where((s) => s.isNotEmpty)
          .toList();
      if (ids.isEmpty) throw const OAuthFailed('nothing picked');
      final files = await _download(ids, tokens.access, run);
      if (run != _run || !mounted) return;
      if (files.isEmpty) throw const OAuthFailed('nothing importable');
      Navigator.of(context).pop(files);
    } on Object catch (e) {
      debugPrint('Google Drive picker: $e');
      if (mounted && run == _run) {
        setState(() {
          _failed = true;
          _progress = null;
        });
      }
    }
  }

  /// Each picked file the importer reads, downloaded.
  Future<List<XFile>> _download(
    List<String> ids,
    String access,
    int run,
  ) async {
    final c = widget.client ?? http.Client();
    final headers = {'Authorization': 'Bearer $access'};
    try {
      final out = <XFile>[];
      for (final id in ids) {
        if (run != _run) break;
        if (mounted) setState(() => _progress = (out.length, ids.length));
        final meta = await _get(c, '$_api/files/$id?fields=name', headers);
        final name =
            (jsonDecode(utf8.decode(meta)) as Map)['name'] as String? ?? id;
        if (!ImportKind.importable.contains(extensionOf(name))) continue;
        final bytes = await _get(c, '$_api/files/$id?alt=media', headers);
        // Off the web an XFile's name comes from its path.
        out.add(XFile.fromData(bytes, name: name, path: name));
      }
      return out;
    } finally {
      if (widget.client == null) c.close();
    }
  }

  static Future<Uint8List> _get(
    http.Client c,
    String url,
    Map<String, String> headers,
  ) async {
    final r = await c
        .get(Uri.parse(url), headers: headers)
        .timeout(const Duration(seconds: 60));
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
        if (_failed)
          CloudErrorText(l10n.googlePickNone)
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
