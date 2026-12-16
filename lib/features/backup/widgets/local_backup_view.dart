import 'dart:async';
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/friendly_error.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/models/relative_time.dart';
import '../../../core/storage/auto_backup.dart';
import '../../../core/storage/backup.dart';
import '../../../core/storage/pending_files.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../backup_actions.dart';
import '../backup_labels.dart';
import 'auto_backup_group.dart';
import 'create_backup_panel.dart';
import 'restore_group.dart';

/// Backup files on this device: the last backup and Create backup (with or
/// without app settings and pedal and MIDI bindings, for every backup),
/// automatic backups (how often, how many to keep, where), and Restore,
/// from a file or a backup in the backups folder. Two columns when [wide].
/// (Deleted scores are in Tools › Trash.)
class LocalBackupView extends StatefulWidget {
  const LocalBackupView({
    required this.auto,
    required this.wide,
    required this.bytes,
    required this.onBusy,
    this.onToast,
    this.onOpenMerge,
    super.key,
  });

  final AutoBackup auto;
  final bool wide;

  /// About how big a full backup is; null until measured.
  final int? bytes;

  /// Told while a restore replaces the library: nothing else may be
  /// touched until it's done.
  final ValueChanged<bool> onBusy;
  final ValueChanged<String>? onToast;

  /// Opens Sync › Merge from a backup (from Restore's link to it); the
  /// link is plain text when null.
  final VoidCallback? onOpenMerge;

  @override
  State<LocalBackupView> createState() => _LocalBackupViewState();
}

class _LocalBackupViewState extends State<LocalBackupView> {
  AutoBackup get _auto => widget.auto;
  bool _creating = false;

  /// A restore is running ([LocalBackupView.onBusy]).
  bool _restoring = false;

  bool _restoreSettings = true;
  bool _restoreBindings = true;
  bool _wasRunning = false;
  List<SavedBackup> _saved = const [];
  String _folder = '';

  @override
  void initState() {
    super.initState();
    _wasRunning = _auto.running;
    _auto.addListener(_changed);
    unawaited(_load());
  }

  @override
  void dispose() {
    _auto.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    // A backup just finished, or the folder changed: list again.
    if (_wasRunning && !_auto.running) unawaited(_load());
    _wasRunning = _auto.running;
    if (mounted) setState(() {});
  }

  Future<void> _load() async {
    try {
      final saved = await _auto.list();
      final folder = folderLabel(await _auto.folder());
      if (mounted) {
        setState(() {
          _saved = saved;
          _folder = folder;
        });
      }
    } on Object catch (e) {
      debugPrint('Could not list backups: $e');
    }
  }

  String _size(int? bytes) => bytes == null
      ? backupSizePending
      : formatBytes(bytes, context.l10n.localeName);

  String get _lastBackup {
    final l10n = context.l10n;
    final l = Backups.last;
    if (l == null) return l10n.timeNever;
    return l10n.backupLastValue(relativeTime(l10n, l.at), _size(l.bytes));
  }

  void _toast(String message) => widget.onToast?.call(message);

  Future<void> _create() async {
    final l10n = context.l10n;
    // It would lack the PDFs a restore from the cloud is still fetching.
    if (PendingFiles.shared.isNotEmpty) {
      return _toast(l10n.backupFailed(l10n.cloudRestoreReadyBody));
    }
    setState(() => _creating = true);
    try {
      final bytes = await createBackup(
        settings: _auto.settings,
        bindings: _auto.bindings,
      );
      if (bytes != null) {
        _toast(l10n.backupCreated(formatBytes(bytes, l10n.localeName)));
      }
    } on Object catch (e) {
      _toast(l10n.backupFailed(friendlyError(l10n, e)));
    } finally {
      if (mounted) setState(() => _creating = false);
    }
  }

  Future<void> _restore(File? file) async {
    if (_restoring) return;
    final l10n = context.l10n;
    try {
      final f = file ?? await pickBackup();
      if (f == null || !mounted) return;
      setState(() => _restoring = true);
      widget.onBusy(true);
      await Backups.restoreFile(
        f,
        settings: _restoreSettings,
        bindings: _restoreBindings,
      );
      if (!mounted) return;
      _toast(l10n.backupRestored);
      await reloadAfterRestore(context);
    } on Object catch (e) {
      _toast(l10n.backupRestoreFailed(friendlyError(l10n, e)));
    } finally {
      if (mounted) {
        setState(() => _restoring = false);
        widget.onBusy(false);
      }
    }
  }

  Future<void> _chooseFolder() async {
    final path = await getDirectoryPath();
    if (path == null) return;
    _auto.folderPath = path;
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final create = [
      const SizedBox(height: 20),
      CreateBackupPanel(
        lastBackup: _lastBackup,
        size: _size(widget.bytes),
        settings: _auto.settings,
        onSettings: () => _auto.settings = !_auto.settings,
        bindings: _auto.bindings,
        onBindings: () => _auto.bindings = !_auto.bindings,
        busy: _creating,
        onCreate: _create,
      ),
      AutoBackupGroup(
        auto: _auto,
        backupBytes: widget.bytes,
        folder: _folder,
        onChooseFolder: AutoBackup.canChooseFolder ? _chooseFolder : null,
      ),
    ];
    final restore = RestoreGroup(
      saved: _saved,
      settings: _restoreSettings,
      onSettings: () => setState(() => _restoreSettings = !_restoreSettings),
      bindings: _restoreBindings,
      onBindings: () => setState(() => _restoreBindings = !_restoreBindings),
      onRestore: (f) => unawaited(_restore(f)),
      onMerge: widget.onOpenMerge,
      busy: _restoring,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // A folder of the user's own may be on another drive, or a network.
        if (!_auto.ownFolder) ...[
          const SizedBox(height: 12),
          Text(
            [
              l10n.cloudBackupLocalNote,
              if (defaultTargetPlatform == TargetPlatform.android)
                l10n.backupUninstallNote,
            ].join(' '),
            style: EncoreText.sans(
              size: TextSize.callout,
              color: EncoreColors.textTertiary,
            ),
          ),
        ],
        if (widget.wide)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: create,
                ),
              ),
              const SizedBox(width: 24),
              Expanded(child: restore),
            ],
          )
        else ...[
          ...create,
          restore,
        ],
      ],
    );
  }
}
