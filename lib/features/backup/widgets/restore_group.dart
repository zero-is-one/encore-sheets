import 'dart:io';

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/storage/auto_backup.dart';
import '../../reader/settings/settings_rows.dart';
import '../backup_actions.dart';
import '../backup_labels.dart';
import 'backup_list_row.dart';
import 'inline_confirm.dart';

/// Restore: from a file, or from one of the backups in the backups folder,
/// each asked first; and whether app settings come back too.
class RestoreGroup extends StatefulWidget {
  const RestoreGroup({
    required this.saved,
    required this.settings,
    required this.onSettings,
    required this.onRestore,
    this.busy = false,
    super.key,
  });

  /// The backups in the backups folder, newest first.
  final List<SavedBackup> saved;

  final bool settings;
  final VoidCallback onSettings;

  /// Restores a backup file; with null, asks for one first.
  final ValueChanged<File?> onRestore;

  /// A restore is running: the rows are grayed out.
  final bool busy;

  @override
  State<RestoreGroup> createState() => _RestoreGroupState();
}

class _RestoreGroupState extends State<RestoreGroup> {
  /// The row asking to confirm: -1 for Restore from file, else the index
  /// of a saved backup.
  int? _confirm;

  void _done(File? file) {
    setState(() => _confirm = null);
    widget.onRestore(file);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return SettingsGroup(
      title: l10n.backupRestoreHeader,
      rows: [
        if (_confirm == -1)
          InlineConfirm(
            message: l10n.backupRestoreConfirm,
            confirmLabel: l10n.backupChooseFile,
            onCancel: () => setState(() => _confirm = null),
            onConfirm: () => _done(null),
            destructive: true,
          )
        else
          SettingsRow(
            icon: TablerIcons.upload,
            label: l10n.backupRestoreFromFile,
            opens: true,
            onTap: widget.busy ? null : () => setState(() => _confirm = -1),
          ),
        for (final (i, b) in widget.saved.indexed)
          if (_confirm == i)
            InlineConfirm(
              message: l10n.backupRestoreSavedConfirm(backupTime(l10n, b.made)),
              confirmLabel: l10n.backupRestore,
              onCancel: () => setState(() => _confirm = null),
              onConfirm: () => _done(b.file),
              destructive: true,
            )
          else
            BackupListRow(
              icon: b.automatic ? TablerIcons.clock : TablerIcons.archive,
              title: backupTime(l10n, b.made),
              subtitle: l10n.backupSavedLine(
                b.automatic ? l10n.backupKindAutomatic : l10n.backupKindManual,
                formatBytes(b.bytes, l10n.localeName),
              ),
              action: l10n.backupRestore,
              onAction: widget.busy ? null : () => setState(() => _confirm = i),
            ),
        SettingsRow(
          icon: TablerIcons.settings,
          label: l10n.backupRestoreSettings,
          toggle: widget.settings,
          onToggle: widget.busy ? null : widget.onSettings,
        ),
      ],
    );
  }
}
