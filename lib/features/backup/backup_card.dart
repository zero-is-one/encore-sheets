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
import 'snapshot_labels.dart';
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
  late final (int, int) _sizes = _measure();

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
  static (int, int) _measure() {
    final root = AppStorage.root;
    if (root == null || !root.existsSync()) return (0, 0);
    var all = 0, meta = 0;
    for (final e in root.listSync(recursive: true)) {
      if (e is! File) continue;
      final n = e.lengthSync();
      all += n;
      if (!e.path.toLowerCase().endsWith('.pdf')) meta += n;
    }
    return (all, meta);
  }

  String _size(int bytes) => formatBytes(bytes, context.l10n.localeName);

  String get _lastBackup {
    final l10n = context.l10n;
    final l = Backups.last;
    if (l == null) return l10n.timeNever;
    return l10n.backupLastValue(relativeTime(l10n, l.at), _size(l.bytes));
  }

  void _toast(String message) => widget.onToast?.call(message);

  Future<void> _create() async {
    final l10n = context.l10n;
    setState(() => _progress = 0);
    try {
      final zip = await Backups.create(
        full: _kind == 0,
        onProgress: (p) => mounted ? setState(() => _progress = p) : null,
      );
      final saved = await saveBackup(zip);
      if (saved) {
        _toast(
          l10n.backupCreated(formatBytes(zip.length, l10n.localeName)),
        );
      }
    } on Object catch (e) {
      _toast(l10n.backupFailed('$e'));
    } finally {
      if (mounted) setState(() => _progress = null);
    }
  }

  Future<void> _restore(Future<List<int>?> Function() read) async {
    final l10n = context.l10n;
    try {
      final bytes = await read();
      if (bytes == null) return;
      await Backups.restore(
        bytes is Uint8List ? bytes : Uint8List.fromList(bytes),
        settings: _includeSettings,
      );
      if (!mounted) return;
      _toast(l10n.backupRestored);
      await reloadAfterRestore(context);
    } on Object catch (e) {
      _toast(l10n.backupRestoreFailed('$e'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return ReaderDialog(
      eyebrow: l10n.backupLibraryEyebrow,
      title: l10n.backupTitle,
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
          sizes: (_size(_sizes.$1), _size(_sizes.$2)),
        ),
        SettingsGroup(
          title: l10n.backupRestoreHeader,
          rows: [
            if (_confirmRestore)
              InlineConfirm(
                message: l10n.backupRestoreConfirm,
                confirmLabel: l10n.backupChooseFile,
                onCancel: () => setState(() => _confirmRestore = false),
                onConfirm: () {
                  setState(() => _confirmRestore = false);
                  unawaited(_restore(pickBackup));
                },
              )
            else
              SettingsRow(
                icon: TablerIcons.upload,
                label: l10n.backupRestoreFromFile,
                opens: true,
                onTap: () => setState(() => _confirmRestore = true),
              ),
            SettingsRow(
              icon: TablerIcons.settings,
              label: l10n.backupIncludeSettings,
              toggle: _includeSettings,
              onToggle: () =>
                  setState(() => _includeSettings = !_includeSettings),
            ),
          ],
        ),
        SettingsGroup(
          title: l10n.backupSnapshotsHeader,
          rows: [
            if (_snapshots.isEmpty)
              SettingsRow(
                icon: TablerIcons.history,
                label: l10n.backupNoSnapshots,
              ),
            for (final (i, s) in _snapshots.indexed)
              if (_confirmSnapshot == i)
                InlineConfirm(
                  message: l10n.backupRestoreSnapshotConfirm(
                    snapshotTime(l10n, s.taken),
                  ),
                  confirmLabel: l10n.backupRestore,
                  onCancel: () => setState(() => _confirmSnapshot = null),
                  onConfirm: () {
                    setState(() => _confirmSnapshot = null);
                    unawaited(_restore(s.file.readAsBytes));
                  },
                )
              else
                BackupListRow(
                  icon: TablerIcons.history,
                  title: snapshotTime(l10n, s.taken),
                  subtitle: l10n.backupSnapshotSubtitle(
                    snapshotReason(l10n, s.reason),
                    l10n.commonScoreCount(s.scores),
                  ),
                  action: l10n.backupRestore,
                  onAction: () => setState(() => _confirmSnapshot = i),
                ),
          ],
        ),
      ],
    );
  }
}
