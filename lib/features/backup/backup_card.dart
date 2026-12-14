import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/l10n/friendly_error.dart';
import '../../core/l10n/l10n.dart';
import '../../core/models/relative_time.dart';
import '../../core/storage/app_storage.dart';
import '../../core/storage/auto_backup.dart';
import '../../core/storage/backup.dart';
import '../../core/theme/encore_colors.dart';
import '../../core/theme/encore_theme.dart';
import '../reader/widgets/reader_dialogs.dart';
import 'backup_actions.dart';
import 'backup_labels.dart';
import 'widgets/auto_backup_group.dart';
import 'widgets/create_backup_panel.dart';
import 'widgets/restore_group.dart';

/// Backup panel: the last backup and Create backup (with or without app
/// settings and pedal and MIDI bindings, for every backup), automatic
/// backups (how often, how many to keep, where), and
/// Restore, from a file or a backup in the backups folder. Two columns
/// when the window is wide enough. (Deleted scores are in Tools › Trash.)
class BackupCard extends StatefulWidget {
  const BackupCard({
    required this.onClose,
    this.onToast,
    this.onOpenMerge,
    this.auto,
    super.key,
  });

  final VoidCallback onClose;
  final ValueChanged<String>? onToast;

  /// Opens Tools › Sync at Merge from a backup (from Restore's link to
  /// it); the link is plain text when null.
  final VoidCallback? onOpenMerge;

  /// The automatic backups to show (tests); [AutoBackup.shared] if null.
  final AutoBackup? auto;

  /// Window width from which the panel shows two columns.
  static const twoColumns = 1000.0;

  @override
  State<BackupCard> createState() => _BackupCardState();
}

class _BackupCardState extends State<BackupCard> {
  late final AutoBackup _auto = widget.auto ?? AutoBackup.shared;
  bool _creating = false;

  /// A restore is running: a blocking overlay says so.
  bool _restoring = false;
  bool _restoreSettings = true;
  bool _restoreBindings = true;
  bool _wasRunning = false;
  List<SavedBackup> _saved = const [];
  String _folder = '';

  /// About how big a full backup is; null until measured.
  int? _bytes;

  @override
  void initState() {
    super.initState();
    _wasRunning = _auto.running;
    _auto.addListener(_changed);
    unawaited(_load());
    unawaited(_measure());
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

  /// Measures [_bytes]: the size of the library's files, added up in a
  /// background isolate.
  Future<void> _measure() async {
    final root = AppStorage.root;
    if (root == null) {
      _bytes = 0;
      return;
    }
    try {
      final bytes = await _sizeIn(root.path);
      if (mounted) setState(() => _bytes = bytes);
    } on Object catch (e) {
      debugPrint('Could not measure the library: $e');
    }
  }

  static Future<int> _sizeIn(String path) => Isolate.run(() => _sizeOf(path));

  static int _sizeOf(String path) {
    final root = Directory(path);
    if (!root.existsSync()) return 0;
    var all = 0;
    for (final e in root.listSync(recursive: true)) {
      if (e is File) all += e.lengthSync();
    }
    return all;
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
      if (mounted) setState(() => _restoring = false);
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
    final wide = MediaQuery.sizeOf(context).width >= BackupCard.twoColumns;
    final create = [
      const SizedBox(height: 20),
      CreateBackupPanel(
        lastBackup: _lastBackup,
        size: _size(_bytes),
        settings: _auto.settings,
        onSettings: () => _auto.settings = !_auto.settings,
        bindings: _auto.bindings,
        onBindings: () => _auto.bindings = !_auto.bindings,
        busy: _creating,
        onCreate: _create,
      ),
      AutoBackupGroup(
        auto: _auto,
        backupBytes: _bytes,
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
    final dialog = ReaderDialog(
      eyebrow: l10n.backupLibraryEyebrow,
      title: l10n.backupTitle,
      width: wide ? 920 : 500,
      onClose: _restoring ? () {} : widget.onClose,
      children: [
        if (wide)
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
    if (!_restoring) return dialog;
    // Restoring replaces the library: nothing else may be touched until
    // it's done.
    return Stack(
      children: [
        dialog,
        Positioned.fill(
          child: AbsorbPointer(
            child: ColoredBox(
              color: EncoreColors.scrim,
              child: Center(
                child: Semantics(
                  liveRegion: true,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const CircularProgressIndicator(
                        color: EncoreColors.amber,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        l10n.backupRestoring,
                        style: EncoreText.sans(size: TextSize.subhead),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
