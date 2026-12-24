import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/friendly_error.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/storage/pending_files.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/widgets/app_toast.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../reader/settings/settings_rows.dart';
import '../../report/problem_messages.dart';
import '../backup_actions.dart';
import '../backup_nav.dart';
import '../widgets/backup_hero.dart';
import '../widgets/backup_rows.dart';
import '../widgets/library_status.dart';
import 'place_settings_pages.dart';

BackupStep saveFileStep(BackupNav nav) =>
    (title: (l10n) => l10n.backupSaveFileTitle, page: SaveFilePage(nav: nav));

/// Saves the whole library as one file, apart from the places: the user
/// looks after it.
class SaveFilePage extends StatefulWidget {
  const SaveFilePage({
    required this.nav,
    @visibleForTesting this.make = createBackup,
    super.key,
  });

  final BackupNav nav;

  /// Makes the file.
  final Future<int?> Function({
    required bool audio,
    required bool settings,
    required bool bindings,
    required Future<bool> Function(String name) replace,
  })
  make;

  @override
  State<SaveFilePage> createState() => _SaveFilePageState();
}

class _SaveFilePageState extends State<SaveFilePage> {
  bool _audio = true;
  bool _settings = true;
  bool _bindings = true;
  bool _making = false;

  /// Where an earlier backup is that this one was to replace.
  String? _moved;

  Future<void> _save() async {
    final l10n = context.l10n;
    final nav = widget.nav;
    // It would lack the PDFs a restore is still fetching.
    if (PendingFiles.shared.isNotEmpty) {
      return nav.toast(l10n.backupFailed(l10n.cloudRestoreReadyBody));
    }
    setState(() {
      _making = true;
      _moved = null;
    });
    final overlay = appOverlay(context);
    try {
      final bytes = await widget.make(
        audio: _audio,
        settings: _settings,
        bindings: _bindings,
        replace: (name) async =>
            mounted &&
            await confirmDestructive(
              context,
              title: l10n.backupFileThere(name),
              body: l10n.backupFileThereBody,
              action: l10n.backupFileThereReplace,
            ),
      );
      if (bytes == null) return;
      nav.toast(l10n.backupCreated(formatBytes(bytes, l10n.localeName)));
      if (mounted) nav.pop();
    } on EarlierBackupMoved catch (e) {
      final failed = l10n.backupFailed(friendlyError(l10n, e.cause));
      if (mounted) {
        setState(() => _moved = e.path);
        nav.toast(failed);
      } else if (overlay != null && overlay.mounted) {
        showAppToastIn(
          overlay,
          '$failed\n${l10n.backupEarlierKept(e.path)}',
          duration: const Duration(seconds: 20),
        );
      }
    } on Object catch (e, stack) {
      showProblemToast(
        overlay,
        'saving a backup file',
        e,
        stack,
        l10n.backupFailed,
      );
    } finally {
      if (mounted) setState(() => _making = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final all = widget.nav.libraryBytes;
    final audio = widget.nav.audioBytes;
    final size = all == null || audio == null
        ? null
        : all - (_audio ? 0 : audio);
    VoidCallback? flip(VoidCallback f) => _making ? null : () => setState(f);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        BackupText(l10n.backupSaveFileBody),
        if (_moved case final path?)
          SelectionArea(
            child: BackupText(
              l10n.backupEarlierKept(path),
              color: EncoreColors.rose,
            ),
          ),
        SettingsGroup(
          title: l10n.backupFileGoesIn,
          rows: contentsRows(
            l10n,
            audio: _audio,
            settings: _settings,
            bindings: _bindings,
            audioBytes: audio,
            onAudio: flip(() => _audio = !_audio),
            onSettings: flip(() => _settings = !_settings),
            onBindings: flip(() => _bindings = !_bindings),
          ),
        ),
        if (_making) ...[
          const SizedBox(height: 20),
          BackupProgress(value: null, text: l10n.backupMakingFile),
        ] else
          BackupButtons([
            amberButton(
              l10n.backupSaveFileGo(librarySize(l10n, size)),
              () => unawaited(_save()),
            ),
          ]),
      ],
    );
  }
}
