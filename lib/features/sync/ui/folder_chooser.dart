import 'dart:async';

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../import/cloud/cloud_accounts.dart';
import '../../import/cloud/cloud_connect.dart';
import '../../import/cloud/cloud_drive.dart';
import '../../import/cloud/cloud_service.dart';
import '../../import/cloud/widgets/cloud_dialog.dart';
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
                  title: Text(a.name, style: EncoreText.sans(size: 15)),
                  subtitle: Text(
                    a.service.label(l10n),
                    style: EncoreText.sans(
                      size: 12,
                      color: EncoreColors.white(0.6),
                    ),
                  ),
                  onTap: () => Navigator.of(context).pop(a),
                ),
              for (final s in CloudService.values.where((s) => s.available))
                ListTile(
                  leading: const Icon(TablerIcons.plus),
                  title: Text(
                    l10n.syncConnectService(s.label(l10n)),
                    style: EncoreText.sans(size: 15),
                  ),
                  onTap: () async {
                    final a = await connectCloud(
                      context,
                      s,
                      accounts: accounts,
                    );
                    if (a != null && context.mounted) {
                      Navigator.of(context).pop(a);
                    }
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

  void _up() => setState(() {
    _path.removeLast();
    _entries = _load();
  });

  void _use({String? newName}) {
    final path = newName == null
        ? _pathText
        : '${_pathText == '/' ? '' : _pathText}/$newName';
    Navigator.of(context).pop(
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
        title: Text(l10n.syncNewFolder, style: EncoreText.serif(size: 22)),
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

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            if (_path.isNotEmpty)
              IconButton(
                tooltip: l10n.syncBack,
                onPressed: _up,
                icon: const Icon(TablerIcons.chevron_left),
              ),
            Expanded(child: CloudDialogTitle(_pathText)),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          l10n.syncFolderAdvice,
          style: EncoreText.sans(size: 12, color: EncoreColors.white(0.6)),
        ),
        const SizedBox(height: 8),
        Flexible(
          child: FutureBuilder<List<CloudEntry>>(
            future: _entries,
            builder: (context, snap) {
              if (snap.hasError) {
                return CloudErrorText(cloudErrorText(l10n, snap.error!));
              }
              final list = snap.data;
              if (list == null) {
                return const Center(
                  child: CircularProgressIndicator(color: EncoreColors.amber),
                );
              }
              return ListView(
                shrinkWrap: true,
                children: [
                  for (final e in list)
                    ListTile(
                      leading: const Icon(TablerIcons.folder),
                      title: Text(e.name, style: EncoreText.sans(size: 15)),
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
