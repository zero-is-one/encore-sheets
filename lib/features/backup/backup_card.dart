import 'dart:async';

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../reader/settings/settings_rows.dart';
import '../reader/widgets/reader_dialogs.dart';
import 'widgets/backup_list_row.dart';
import 'widgets/create_backup_panel.dart';
import 'widgets/inline_confirm.dart';

/// Sample local snapshots: when, and why it was taken.
const _snapshots = [
  ('Today, 09:12', 'Before import · 214 scores'),
  ('Yesterday, 18:40', 'Automatic · 212 scores'),
  ('26 Nov 2026', 'Automatic · 209 scores'),
];

/// Backup panel: last backup and Create backup (Full / Metadata only),
/// Restore from file, local snapshots (deleted scores are in Tools › Trash). Look and feel
/// only: nothing is written or read.
class BackupCard extends StatefulWidget {
  const BackupCard({required this.onClose, this.onToast, super.key});

  final VoidCallback onClose;
  final ValueChanged<String>? onToast;

  /// How long the fake backup takes.
  static const backupTime = Duration(seconds: 2);

  @override
  State<BackupCard> createState() => _BackupCardState();
}

class _BackupCardState extends State<BackupCard> {
  String _lastBackup = '12 Nov 2026 · 1.1 GB';
  int _kind = 0;
  double? _progress;
  Timer? _timer;
  bool _includeSettings = true;
  int? _confirmSnapshot;

  static const _tick = Duration(milliseconds: 100);

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _create() {
    final steps = BackupCard.backupTime.inMilliseconds ~/ _tick.inMilliseconds;
    var done = 0;
    setState(() => _progress = 0);
    _timer = Timer.periodic(_tick, (t) {
      done++;
      setState(() {
        if (done < steps) {
          _progress = done / steps;
          return;
        }
        t.cancel();
        _progress = null;
        _lastBackup = 'Just now · ${_kind == 0 ? '1.1 GB' : '4 MB'}';
      });
      if (done >= steps) widget.onToast?.call('Backup created');
    });
  }

  void _toast(String message) => widget.onToast?.call(message);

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
        ),
        SettingsGroup(
          title: 'RESTORE',
          rows: [
            SettingsRow(
              icon: TablerIcons.upload,
              label: 'Restore from file…',
              opens: true,
              onTap: () => _toast("Choosing files isn't connected yet"),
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
            for (final (i, (taken, note)) in _snapshots.indexed)
              if (_confirmSnapshot == i)
                InlineConfirm(
                  message: 'Restore the library to $taken?',
                  confirmLabel: 'Restore',
                  onCancel: () => setState(() => _confirmSnapshot = null),
                  onConfirm: () {
                    setState(() => _confirmSnapshot = null);
                    _toast('Restored snapshot from $taken');
                  },
                )
              else
                BackupListRow(
                  icon: TablerIcons.history,
                  title: taken,
                  subtitle: note,
                  action: 'Restore',
                  onAction: () => setState(() => _confirmSnapshot = i),
                ),
          ],
        ),
      ],
    );
  }
}
