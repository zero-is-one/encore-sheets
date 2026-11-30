import 'dart:async';

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/sample_data/sample_library.dart';
import '../../core/theme/encore_colors.dart';
import '../../core/theme/encore_theme.dart';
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
/// Restore from file, local snapshots and Recently deleted. Look and feel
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
  bool _confirmEmpty = false;
  final List<Score> _deleted = [
    sampleScores[8],
    sampleScores[6],
    sampleScores[11],
  ];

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
        _deletedHeader(),
        _box([
          if (_confirmEmpty)
            InlineConfirm(
              message: 'Delete ${_deleted.length} scores for good?',
              confirmLabel: 'Empty',
              destructive: true,
              onCancel: () => setState(() => _confirmEmpty = false),
              onConfirm: () => setState(() {
                _deleted.clear();
                _confirmEmpty = false;
              }),
            ),
          for (final s in _deleted)
            BackupListRow(
              icon: TablerIcons.trash,
              title: s.title,
              subtitle: '${s.composer} · deleted ${s.lastOpened.toLowerCase()}',
              action: 'Recover',
              onAction: () {
                setState(() => _deleted.remove(s));
                _toast('Recovered ${s.title}');
              },
            ),
          if (_deleted.isEmpty) _empty(),
        ]),
        const SizedBox(height: 8),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text(
            'Deleted scores are kept for 30 days.',
            style: EncoreText.sans(size: 12, color: EncoreColors.white(0.4)),
          ),
        ),
      ],
    );
  }

  /// Section label with "Empty" on the right, above Recently deleted.
  Widget _deletedHeader() => Padding(
    padding: const EdgeInsets.fromLTRB(4, 20, 4, 0),
    child: Row(
      children: [
        Expanded(
          child: Text(
            'RECENTLY DELETED',
            style: EncoreText.label(color: EncoreColors.white(0.45)),
          ),
        ),
        if (_deleted.isNotEmpty && !_confirmEmpty)
          GestureDetector(
            onTap: () => setState(() => _confirmEmpty = true),
            child: Text(
              'Empty',
              style: EncoreText.sans(size: 12.5, color: EncoreColors.rose),
            ),
          ),
      ],
    ),
  );

  /// Rows in a rounded box with dividers, like SettingsGroup's.
  Widget _box(List<Widget> rows) => Container(
    margin: const EdgeInsets.only(top: 8),
    decoration: BoxDecoration(
      color: EncoreColors.white(0.05),
      borderRadius: BorderRadius.circular(14),
    ),
    child: Column(
      children: [
        for (final (i, row) in rows.indexed) ...[
          if (i > 0) Divider(height: 1, color: EncoreColors.white(0.06)),
          row,
        ],
      ],
    ),
  );

  Widget _empty() => SizedBox(
    height: 46,
    child: Center(
      child: Text(
        'Nothing here',
        style: EncoreText.sans(size: 13, color: EncoreColors.white(0.4)),
      ),
    ),
  );
}
