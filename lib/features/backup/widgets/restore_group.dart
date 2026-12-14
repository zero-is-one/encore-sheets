import 'dart:async';
import 'dart:io';

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/storage/auto_backup.dart';
import '../../../core/storage/backup.dart';
import '../../../core/storage/backup_parts.dart';
import '../../../core/widgets/card_link.dart';
import '../../reader/settings/settings_rows.dart';
import '../backup_actions.dart';
import '../backup_labels.dart';
import 'backup_list_row.dart';
import 'inline_confirm.dart';

/// Restore: from a file, or from one of the backups in the backups folder,
/// each asked first; and whether app settings and pedal and MIDI bindings
/// come back too. While a saved backup is asked about, only the switches
/// for the parts it holds show. A line under them points to Sync › Merge
/// from a backup, which merges a backup in instead of replacing.
class RestoreGroup extends StatefulWidget {
  const RestoreGroup({
    required this.saved,
    required this.settings,
    required this.onSettings,
    required this.bindings,
    required this.onBindings,
    required this.onRestore,
    this.onMerge,
    this.busy = false,
    super.key,
  });

  /// The backups in the backups folder, newest first.
  final List<SavedBackup> saved;

  final bool settings;
  final VoidCallback onSettings;
  final bool bindings;
  final VoidCallback onBindings;

  /// Restores a backup file; with null, asks for one first.
  final ValueChanged<File?> onRestore;

  /// Opens Sync › Merge from a backup; its line is plain text when null.
  final VoidCallback? onMerge;

  /// A restore is running: the rows are grayed out.
  final bool busy;

  @override
  State<RestoreGroup> createState() => _RestoreGroupState();
}

class _RestoreGroupState extends State<RestoreGroup> {
  /// The row asking to confirm: -1 for Restore from file, else the index
  /// of a saved backup.
  int? _confirm;

  /// The parts the saved backup asked about holds; null until read (and
  /// for a file, not chosen yet): then both switches show.
  Set<BackupPart>? _parts;

  void _ask(int? row) {
    setState(() {
      _confirm = row;
      _parts = null;
    });
    if (row == null || row < 0) return;
    unawaited(_readParts(row, widget.saved[row].file));
  }

  Future<void> _readParts(int row, File file) async {
    try {
      final parts = await Backups.partsIn(file);
      if (mounted && _confirm == row) setState(() => _parts = parts);
    } on Object catch (e) {
      debugPrint('Could not read ${file.path}: $e');
    }
  }

  void _done(File? file) {
    _ask(null);
    widget.onRestore(file);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final offered = _parts ?? BackupPart.values.toSet();
    final group = SettingsGroup(
      title: l10n.backupRestoreHeader,
      rows: [
        if (_confirm == -1)
          InlineConfirm(
            message: l10n.backupRestoreConfirm,
            confirmLabel: l10n.backupChooseFile,
            onCancel: () => _ask(null),
            onConfirm: () => _done(null),
            destructive: true,
          )
        else
          SettingsRow(
            icon: TablerIcons.upload,
            label: l10n.backupRestoreFromFile,
            opens: true,
            onTap: widget.busy ? null : () => _ask(-1),
          ),
        for (final (i, b) in widget.saved.indexed)
          if (_confirm == i)
            InlineConfirm(
              message: l10n.backupRestoreSavedConfirm(backupTime(l10n, b.made)),
              confirmLabel: l10n.backupRestore,
              onCancel: () => _ask(null),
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
              onAction: widget.busy ? null : () => _ask(i),
            ),
        if (offered.contains(BackupPart.settings))
          SettingsRow(
            icon: TablerIcons.settings,
            label: l10n.backupRestoreAppSettings,
            toggle: widget.settings,
            onToggle: widget.busy ? null : widget.onSettings,
          ),
        if (offered.contains(BackupPart.bindings))
          SettingsRow(
            icon: TablerIcons.keyboard,
            label: l10n.backupRestoreBindings,
            toggle: widget.bindings,
            onToggle: widget.busy ? null : widget.onBindings,
          ),
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        group,
        const SizedBox(height: 4),
        CardLink(
          text: l10n.backupRestoreMergeLink,
          onTap: widget.busy ? null : widget.onMerge,
        ),
      ],
    );
  }
}
