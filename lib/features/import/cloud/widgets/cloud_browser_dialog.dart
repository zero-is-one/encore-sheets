import 'package:file_selector/file_selector.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../cloud_drive.dart';
import '../cloud_service.dart';
import 'cloud_dialog.dart';
import 'cloud_entry_row.dart';

/// Browses [account]'s folders for files to import. Returns the ticked
/// files, downloaded, or null if cancelled. [drive] stands in for the
/// account's own (tests).
Future<List<XFile>?> browseCloud(
  BuildContext context,
  CloudAccount account, {
  CloudDrive? drive,
}) => showCloudDialog<List<XFile>>(
  context,
  maxWidth: 460,
  child: CloudBrowser(account: account, drive: drive),
);

class CloudBrowser extends StatefulWidget {
  const CloudBrowser({required this.account, this.drive, super.key});

  final CloudAccount account;
  final CloudDrive? drive;

  @override
  State<CloudBrowser> createState() => _CloudBrowserState();
}

class _CloudBrowserState extends State<CloudBrowser> {
  late final Future<CloudDrive> _drive = widget.drive != null
      ? Future.value(widget.drive)
      : CloudDrive.open(widget.account);

  /// The folders opened, the last one shown (empty: the top).
  final _path = <CloudEntry>[];
  late Future<List<CloudEntry>> _entries = _load();

  /// Ticked files by id, from any folder.
  final _picked = <String, CloudEntry>{};

  /// While downloading: how many are done.
  int? _done;
  String? _error;

  Future<List<CloudEntry>> _load() async =>
      (await _drive).list(_path.isEmpty ? null : _path.last);

  void _open(CloudEntry folder) => setState(() {
    _path.add(folder);
    _entries = _load();
  });

  void _up() => setState(() {
    _path.removeLast();
    _entries = _load();
  });

  void _retry() => setState(() => _entries = _load());

  void _toggle(CloudEntry file) => setState(() {
    if (_picked.remove(file.id) == null) _picked[file.id] = file;
  });

  Future<void> _import() async {
    final l10n = context.l10n;
    final files = _picked.values.toList();
    setState(() {
      _done = 0;
      _error = null;
    });
    try {
      final drive = await _drive;
      final out = <XFile>[];
      for (final f in files) {
        // Off the web an XFile's name comes from its path.
        final bytes = await drive.download(f);
        out.add(XFile.fromData(bytes, name: f.name, path: f.name));
        if (mounted) setState(() => _done = out.length);
      }
      if (mounted) Navigator.of(context).pop(out);
    } on Object catch (e) {
      if (mounted) {
        setState(() {
          _done = null;
          _error = cloudErrorText(l10n, e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final busy = _done != null;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _header(),
        const SizedBox(height: 8),
        Flexible(
          child: FutureBuilder<List<CloudEntry>>(
            future: _entries,
            builder: (context, snap) {
              if (snap.hasError) return _problem(snap.error!);
              final entries = snap.data;
              if (entries == null) return const _Centered(_Spinner());
              if (entries.isEmpty) {
                return _Centered(_Muted(l10n.cloudBrowseEmpty));
              }
              return ListView(
                shrinkWrap: true,
                children: [
                  for (final e in entries)
                    CloudEntryRow(
                      key: ValueKey(e.id),
                      entry: e,
                      selected: _picked.containsKey(e.id),
                      onTap: busy
                          ? null
                          : e.folder
                          ? () => _open(e)
                          : () => _toggle(e),
                    ),
                ],
              );
            },
          ),
        ),
        const SizedBox(height: 10),
        if (_error != null) ...[
          CloudErrorText(_error!),
          const SizedBox(height: 8),
        ],
        Row(
          spacing: 8,
          children: [
            Expanded(
              child: busy
                  ? _Muted(
                      l10n.cloudBrowseDownloading(
                        (_done! + 1).clamp(1, _picked.length),
                        _picked.length,
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
            SoftButton(
              label: l10n.commonCancel,
              height: 38,
              radius: 10,
              fontSize: 13,
              horizontal: 14,
              onTap: () => Navigator.of(context).pop(),
            ),
            AmberButton(
              label: l10n.cloudBrowseImport(_picked.length),
              icon: TablerIcons.download,
              height: 38,
              radius: 10,
              fontSize: 13,
              horizontal: 14,
              onTap: _picked.isEmpty || busy ? null : _import,
            ),
          ],
        ),
      ],
    );
  }

  Widget _header() {
    final account = widget.account;
    final title = _path.isEmpty
        ? account.service.label(context.l10n)
        : _path.last.name;
    return Row(
      spacing: 6,
      children: [
        if (_path.isNotEmpty)
          Tap(
            onTap: _done != null ? null : _up,
            radius: 8,
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: AppIcon(
                TablerIcons.chevron_left,
                size: 16,
                directional: true,
                color: EncoreColors.white(0.8),
              ),
            ),
          ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CloudDialogTitle(title),
              Text(
                account.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: EncoreText.sans(
                  size: 11.5,
                  color: EncoreColors.white(0.55),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _problem(Object e) => _Centered(
    Column(
      mainAxisSize: MainAxisSize.min,
      spacing: 10,
      children: [
        CloudErrorText(cloudErrorText(context.l10n, e)),
        SoftButton(
          label: context.l10n.commonRetry,
          icon: TablerIcons.refresh,
          height: 36,
          radius: 10,
          fontSize: 13,
          horizontal: 12,
          onTap: _retry,
        ),
      ],
    ),
  );
}

class _Centered extends StatelessWidget {
  const _Centered(this.child);

  final Widget child;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(minHeight: 140),
    child: Center(child: child),
  );
}

class _Spinner extends StatelessWidget {
  const _Spinner();

  @override
  Widget build(BuildContext context) => const SizedBox(
    width: 22,
    height: 22,
    child: CircularProgressIndicator(strokeWidth: 2, color: EncoreColors.amber),
  );
}

class _Muted extends StatelessWidget {
  const _Muted(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    textAlign: TextAlign.start,
    style: EncoreText.sans(size: 12.5, color: EncoreColors.white(0.55)),
  );
}
