import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/l10n/l10n.dart';
import '../../core/models/relative_time.dart';
import '../../core/storage/app_storage.dart';
import '../../core/storage/backup.dart';
import '../reader/settings/settings_rows.dart';
import '../reader/widgets/reader_dialogs.dart';
import 'backup_actions.dart';
import 'widgets/backup_list_row.dart';
import 'widgets/create_backup_panel.dart';
import 'widgets/inline_confirm.dart';

/// Backup panel: last backup and Create backup (Full / Metadata only),
/// Restore from file, and local snapshots (taken each day and before a
/// restore; deleted scores are in Tools › Trash).
class BackupCard extends StatefulWidget {
  const BackupCard({required this.onClose, this.onToast, super.key});

  final VoidCallback onClose;
  final ValueChanged<String>? onToast;

  @override
  State<BackupCard> createState() => _BackupCardState();
}

class _BackupCardState extends State<BackupCard> {
  int _kind = 0;
  double? _progress;
  bool _includeSettings = true;
  int? _confirmSnapshot;
  bool _confirmRestore = false;
  List<Snapshot> _snapshots = const [];
  late final (String, String) _sizes = _measure();

  @override
  void initState() {
    super.initState();
    unawaited(_loadSnapshots());
  }

  Future<void> _loadSnapshots() async {
    final s = await Backups.snapshots();
    if (mounted) setState(() => _snapshots = s);
  }

  /// Sizes of a full and a metadata-only backup, from the files.
  static (String, String) _measure() {
    final root = AppStorage.root;
    if (root == null || !root.existsSync()) return ('0 B', '0 B');
    var all = 0, meta = 0;
    for (final e in root.listSync(recursive: true)) {
      if (e is! File) continue;
      final n = e.lengthSync();
      all += n;
      if (!e.path.toLowerCase().endsWith('.pdf')) meta += n;
    }
    return (formatBytes(all), formatBytes(meta));
  }

  String get _lastBackup {
    final l = Backups.last;
    if (l == null) return 'Never';
    return '${relativeTime(context.l10n, l.at)} · ${formatBytes(l.bytes)}';
  }

  void _toast(String message) => widget.onToast?.call(message);

  Future<void> _create() async {
    setState(() => _progress = 0);
    try {
      final zip = await Backups.create(
        full: _kind == 0,
        onProgress: (p) => mounted ? setState(() => _progress = p) : null,
      );
      final saved = await saveBackup(zip);
      if (saved) _toast('Backup created · ${formatBytes(zip.length)}');
    } on Object catch (e) {
      _toast('Backup failed: $e');
    } finally {
      if (mounted) setState(() => _progress = null);
    }
  }

  Future<void> _restore(Future<List<int>?> Function() read) async {
    try {
      final bytes = await read();
      if (bytes == null) return;
      await Backups.restore(
        bytes is Uint8List ? bytes : Uint8List.fromList(bytes),
        settings: _includeSettings,
      );
      if (!mounted) return;
      _toast('Library restored');
      await reloadAfterRestore(context);
    } on Object catch (e) {
      _toast('Restore failed: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return ReaderDialog(
      eyebrow: 'LIBRARY',
      title: 'Backup',
      width: 500,
      onClose: widget.onClose,
      children: [
        const SizedBox(height: 20),
        CreateBackupPanel(
          lastBackup: _lastBackup,
          kind: _kind,
          onKind: (k) => setState(() => _kind = k),
          progress: _progress,
          onCreate: _create,
          sizes: _sizes,
        ),
        SettingsGroup(
          title: 'RESTORE',
          rows: [
            if (_confirmRestore)
              InlineConfirm(
                message:
                    'Replace this library with a backup? A snapshot of it '
                    'is kept first.',
                confirmLabel: 'Choose file',
                onCancel: () => setState(() => _confirmRestore = false),
                onConfirm: () {
                  setState(() => _confirmRestore = false);
                  unawaited(_restore(pickBackup));
                },
              )
            else
              SettingsRow(
                icon: TablerIcons.upload,
                label: 'Restore from file…',
                opens: true,
                onTap: () => setState(() => _confirmRestore = true),
              ),
            SettingsRow(
              icon: TablerIcons.settings,
              label: 'Include app settings',
              toggle: _includeSettings,
              onToggle: () =>
                  setState(() => _includeSettings = !_includeSettings),
            ),
          ],
        ),
        SettingsGroup(
          title: 'LOCAL SNAPSHOTS',
          rows: [
            if (_snapshots.isEmpty)
              const SettingsRow(
                icon: TablerIcons.history,
                label: 'None yet: one is taken each day',
              ),
            for (final (i, s) in _snapshots.indexed)
              if (_confirmSnapshot == i)
                InlineConfirm(
                  message:
                      'Restore the library to ${_when(s.taken)}? PDFs '
                      'you have now are kept.',
                  confirmLabel: 'Restore',
                  onCancel: () => setState(() => _confirmSnapshot = null),
                  onConfirm: () {
                    setState(() => _confirmSnapshot = null);
                    unawaited(_restore(s.file.readAsBytes));
                  },
                )
              else
                BackupListRow(
                  icon: TablerIcons.history,
                  title: _when(s.taken),
                  subtitle: '${s.reason} · ${s.scores} scores',
                  action: 'Restore',
                  onAction: () => setState(() => _confirmSnapshot = i),
                ),
          ],
        ),
      ],
    );
  }

  static String _when(DateTime t) {
    final hm =
        '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
    final now = DateTime.now();
    final days = DateTime(
      now.year,
      now.month,
      now.day,
    ).difference(DateTime(t.year, t.month, t.day)).inDays;
    return switch (days) {
      0 => 'Today, $hm',
      1 => 'Yesterday, $hm',
      _ => '${t.day}/${t.month}/${t.year}, $hm',
    };
  }
}
