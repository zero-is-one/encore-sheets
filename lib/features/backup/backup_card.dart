import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:material_ui/material_ui.dart';

import '../../core/l10n/l10n.dart';
import '../../core/storage/app_storage.dart';
import '../../core/storage/auto_backup.dart';
import '../../core/theme/encore_colors.dart';
import '../../core/theme/encore_theme.dart';
import '../reader/widgets/reader_dialogs.dart';
import 'backup_actions.dart';
import 'cloud/cloud_backup.dart';
import 'cloud/widgets/cloud_backup_view.dart';
import 'cloud/widgets/cloud_restore_flow.dart';
import 'cloud/widgets/cloud_service_list.dart';
import 'widgets/local_backup_view.dart';

/// Backup panel: cloud backup ([CloudBackupView]) first, and from it the
/// pages to change the account, restore a cloud backup, and the backup
/// files kept on this device ([LocalBackupView]).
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

  static bool _atFiles = false;

  /// Opens the next card at the backup files on this device.
  static void showFiles() => _atFiles = true;

  @override
  State<BackupCard> createState() => _BackupCardState();
}

enum _Page { cloud, account, restore, files }

class _BackupCardState extends State<BackupCard> {
  late final AutoBackup _auto = widget.auto ?? AutoBackup.shared;
  late _Page _page;

  /// The library is being replaced: a blocking overlay says so, and
  /// nothing closes the card.
  bool _busy = false;

  /// How big the library, and the recordings in it, are; null until
  /// measured.
  int? _bytes;
  int? _audioBytes;

  @override
  void initState() {
    super.initState();
    _page = BackupCard._atFiles ? _Page.files : _Page.cloud;
    BackupCard._atFiles = false;
    _auto.addListener(_changed);
    unawaited(_measure());
  }

  @override
  void dispose() {
    _auto.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  /// Adds up the sizes of the library's files in a background isolate.
  Future<void> _measure() async {
    final root = AppStorage.root;
    if (root == null) {
      _bytes = _audioBytes = 0;
      return;
    }
    try {
      final (all, audio) = await _sizesIn(root.path);
      if (mounted) {
        setState(() {
          _bytes = all;
          _audioBytes = audio;
        });
      }
    } on Object catch (e) {
      debugPrint('Could not measure the library: $e');
    }
  }

  static Future<(int, int)> _sizesIn(String path) =>
      Isolate.run(() => _sizesOf(path));

  static (int, int) _sizesOf(String path) {
    final root = Directory(path);
    if (!root.existsSync()) return (0, 0);
    var all = 0;
    var audio = 0;
    for (final e in root.listSync(recursive: true)) {
      if (e is! File) continue;
      final size = e.lengthSync();
      all += size;
      final rel = e.path
          .substring(path.length + 1)
          .replaceAll(Platform.pathSeparator, '/');
      if (CloudBackup.isAudio(rel)) audio += size;
    }
    return (all, audio);
  }

  void _go(_Page page) => setState(() => _page = page);

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final wide = MediaQuery.sizeOf(context).width >= BackupCard.twoColumns;
    final (title, page) = switch (_page) {
      _Page.cloud => (
        l10n.backupTitle,
        CloudBackupView(
          auto: _auto,
          wide: wide,
          libraryBytes: _bytes,
          audioBytes: _audioBytes,
          onHide: widget.onClose,
          onAccount: () => _go(_Page.account),
          onRestore: () => _go(_Page.restore),
          onFiles: () => _go(_Page.files),
        ),
      ),
      _Page.account => (
        l10n.cloudBackupChangeAccount,
        CloudServiceList(
          title: l10n.cloudBackupWhere,
          current: CloudBackup.shared.account,
          onAccount: (a) {
            unawaited(CloudBackup.shared.switchTo(a));
            _go(_Page.cloud);
          },
        ),
      ),
      _Page.restore => (
        l10n.cloudRestoreTitle,
        CloudRestoreFlow(
          from: CloudBackup.shared.account,
          onCancel: () => _go(_Page.cloud),
          onFile: () => _go(_Page.files),
          onOpen: () => unawaited(reloadAfterRestore(context)),
          onBusy: (busy) => setState(() => _busy = busy),
        ),
      ),
      _Page.files => (
        _auto.ownFolder
            ? l10n.backupOwnFolderTitle
            : l10n.cloudBackupLocalTitle,
        LocalBackupView(
          auto: _auto,
          wide: wide,
          bytes: _bytes,
          onBusy: (busy) => setState(() => _busy = busy),
          onToast: widget.onToast,
          onOpenMerge: widget.onOpenMerge,
        ),
      ),
    };
    // Cloud backup set up, or its account gone, while this is open: the
    // card changes width.
    final dialog = ListenableBuilder(
      listenable: CloudBackup.shared,
      builder: (context, _) => ReaderDialog(
        eyebrow: l10n.backupLibraryEyebrow,
        title: title,
        width: switch (_page) {
          _Page.files when wide => 920,
          _Page.cloud when wide && CloudBackup.shared.setUp => 920,
          _ => 500,
        },
        onBack: _page == _Page.cloud || _busy ? null : () => _go(_Page.cloud),
        onClose: _busy ? () {} : widget.onClose,
        children: [page],
      ),
    );
    if (!_busy || _page != _Page.files) return dialog;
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
