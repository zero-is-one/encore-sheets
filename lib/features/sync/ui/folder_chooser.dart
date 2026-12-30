import 'dart:async';

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/friendly_error.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/own_route.dart';
import '../../../core/phone.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../import/cloud/cloud_accounts.dart';
import '../../import/cloud/cloud_connect.dart';
import '../../import/cloud/cloud_drive.dart';
import '../../import/cloud/cloud_service.dart';
import '../../import/cloud/widgets/cloud_browser_parts.dart';
import '../../import/cloud/widgets/cloud_dialog.dart';
import '../../import/cloud/widgets/cloud_entry_row.dart';
import '../../report/problem_messages.dart';
import 'sync_prefs.dart';

/// Chooses a sync folder: a connected account (or connects one), then a
/// folder in it, or a new folder there. Device folders aren't offered.
Future<FolderChoice?> chooseSyncFolder(BuildContext context) async {
  final accounts = CloudAccounts.shared;
  final account = await showCloudDialog<CloudAccount>(
    context,
    child: _AccountPicker(accounts: accounts),
  );
  if (account == null || !context.mounted) return null;
  return showCloudDialog<FolderChoice>(
    context,
    maxWidth: 480,
    child: _FolderBrowser(account: account),
  );
}

class _AccountPicker extends StatelessWidget {
  const _AccountPicker({required this.accounts});

  final CloudAccounts accounts;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final connected = accounts.all;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CloudDialogTitle(l10n.syncChooseService),
        const SizedBox(height: 10),
        Flexible(
          child: ListView(
            shrinkWrap: true,
            children: [
              for (final a in connected)
                ListTile(
                  leading: Icon(a.service.icon, color: a.service.tint),
                  title: Text(
                    a.name,
                    style: EncoreText.sans(size: TextSize.subhead),
                  ),
                  subtitle: Text(
                    a.service.label(l10n),
                    style: EncoreText.sans(
                      size: TextSize.footnote,
                      color: EncoreColors.textTertiary,
                    ),
                  ),
                  onTap: () => Navigator.of(context).pop(a),
                ),
              for (final s in CloudService.values.where((s) => s.available))
                ListTile(
                  leading: const Icon(TablerIcons.plus),
                  title: Text(
                    l10n.syncConnectService(s.label(l10n)),
                    style: EncoreText.sans(size: TextSize.subhead),
                  ),
                  onTap: () async {
                    final a = await connectCloud(
                      context,
                      s,
                      accounts: accounts,
                    );
                    if (a != null && context.mounted) closeOwnRoute(context, a);
                  },
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _FolderBrowser extends StatefulWidget {
  const _FolderBrowser({required this.account});

  final CloudAccount account;

  @override
  State<_FolderBrowser> createState() => _FolderBrowserState();
}

class _FolderBrowserState extends State<_FolderBrowser> {
  late final Future<CloudDrive> _drive = CloudDrive.open(widget.account);
  final _path = <CloudEntry>[];
  late Future<List<CloudEntry>> _entries = _load();

  Future<List<CloudEntry>> _load() async {
    final all = await (await _drive).list(_path.isEmpty ? null : _path.last);
    return [
      for (final e in all)
        if (e.folder) e,
    ];
  }

  String get _pathText => '/${_path.map((e) => e.name).join('/')}';

  void _open(CloudEntry e) => setState(() {
    _path.add(e);
    _entries = _load();
  });

  void _goTo(int depth) => setState(() {
    _path.removeRange(depth, _path.length);
    _entries = _load();
  });

  void _refresh() => setState(() => _entries = _load());

  void _use({String? newName}) {
    final path = newName == null
        ? _pathText
        : '${_pathText == '/' ? '' : _pathText}/$newName';
    closeOwnRoute(
      context,
      FolderChoice(
        account: widget.account.id,
        path: path,
        id: newName == null ? (_path.lastOrNull?.id ?? '') : '',
      ),
    );
  }

  Future<void> _newFolder() async {
    final l10n = context.l10n;
    final c = TextEditingController(text: 'Encore Sync');
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: EncoreColors.ink,
        title: Text(
          l10n.syncNewFolder,
          style: EncoreText.serif(size: TextSize.headline),
        ),
        content: TextField(controller: c, autofocus: true),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(l10n.commonCancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(c.text.trim()),
            child: Text(l10n.syncUseFolder),
          ),
        ],
      ),
    );
    c.dispose();
    if (name != null && name.isNotEmpty && !name.contains('/')) {
      _use(newName: name);
    }
  }

  Widget _problem(Object e) => CloudCentered(
    Column(
      mainAxisSize: MainAxisSize.min,
      spacing: 10,
      children: [
        CloudErrorText(cloudErrorText(context.l10n, e)),
        if (isUnexpected(e)) ReportLink('listing a cloud folder to sync', e),
        SoftButton(
          label: context.l10n.commonRetry,
          icon: TablerIcons.refresh,
          height: 36,
          radius: 10,
          fontSize: 13,
          horizontal: 12,
          onTap: _refresh,
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final account = widget.account;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          spacing: 4,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CloudDialogTitle(account.service.label(l10n)),
                  Text(
                    account.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: EncoreText.sans(
                      size: TextSize.caption,
                      color: EncoreColors.textTertiary,
                    ),
                  ),
                ],
              ),
            ),
            CloudIconButton(
              icon: TablerIcons.refresh,
              tooltip: l10n.cloudBrowseRefresh,
              onTap: _refresh,
            ),
          ],
        ),
        if (_path.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: CloudBreadcrumbs(
              top: account.service.label(l10n),
              path: _path,
              onGo: _goTo,
            ),
          ),
        const SizedBox(height: 8),
        // Sideways on a phone the folders need the height; the Sync screen
        // gives the same advice.
        if (!PhoneScreen.sideways(context)) ...[
          Text(
            l10n.syncFolderAdvice,
            style: EncoreText.sans(
              size: TextSize.footnote,
              color: EncoreColors.textTertiary,
            ),
          ),
          const SizedBox(height: 4),
        ],
        Flexible(
          child: FutureBuilder<List<CloudEntry>>(
            future: _entries,
            builder: (context, snap) {
              if (snap.connectionState != ConnectionState.done) {
                return const CloudCentered(CloudSpinner());
              }
              if (snap.hasError) return _problem(snap.error!);
              final list = snap.data ?? const [];
              if (list.isEmpty) {
                return CloudCentered(CloudMuted(l10n.syncNoSubfolders));
              }
              return ListView(
                shrinkWrap: true,
                children: [
                  CloudSectionHeading(l10n.cloudBrowseFolders),
                  for (final e in list)
                    CloudEntryRow(
                      key: ValueKey(e.id),
                      entry: e,
                      onTap: () => _open(e),
                    ),
                ],
              );
            },
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          alignment: WrapAlignment.end,
          spacing: 10,
          runSpacing: 8,
          children: [
            SoftButton(
              label: l10n.syncNewFolder,
              icon: TablerIcons.folder_plus,
              height: 44,
              onTap: () => unawaited(_newFolder()),
            ),
            AmberButton(
              label: l10n.syncUseThisFolder,
              height: 44,
              onTap: _path.isEmpty ? null : _use,
            ),
          ],
        ),
      ],
    );
  }
}

/// "Dropbox · /Quartet".
String folderLabel(AppLocalizations l10n, CloudAccount? a, FolderChoice f) =>
    a == null ? f.path : l10n.syncFolderLabel(a.service.label(l10n), f.path);
