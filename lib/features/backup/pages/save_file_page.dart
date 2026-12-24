import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/storage/pending_files.dart';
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
  const SaveFilePage({required this.nav, super.key});

  final BackupNav nav;

  @override
  State<SaveFilePage> createState() => _SaveFilePageState();
}

class _SaveFilePageState extends State<SaveFilePage> {
  bool _audio = true;
  bool _settings = true;
  bool _bindings = true;
  bool _making = false;

  Future<void> _save() async {
    final l10n = context.l10n;
    final nav = widget.nav;
    // It would lack the PDFs a restore is still fetching.
    if (PendingFiles.shared.isNotEmpty) {
      return nav.toast(l10n.backupFailed(l10n.cloudRestoreReadyBody));
    }
    setState(() => _making = true);
    final overlay = appOverlay(context);
    try {
      final bytes = await createBackup(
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
