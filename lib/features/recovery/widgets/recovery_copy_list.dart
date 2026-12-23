import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/storage/library_recovery.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../backup/backup_labels.dart';
import '../../reader/settings/settings_rows.dart';

/// The copies of the library to go back to, this device's first (the first
/// [shown] until Show all), then choosing a backup file.
class RecoveryCopyList extends StatefulWidget {
  const RecoveryCopyList({
    required this.copies,
    required this.onOpen,
    required this.onBrowse,
    super.key,
  });

  final List<RecoveryCopy> copies;
  final ValueChanged<RecoveryCopy> onOpen;
  final VoidCallback onBrowse;

  static const shown = 4;

  @override
  State<RecoveryCopyList> createState() => _RecoveryCopyListState();
}

class _RecoveryCopyListState extends State<RecoveryCopyList> {
  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final copies = widget.copies;
    final list = _all ? copies : copies.take(RecoveryCopyList.shown);
    return SettingsGroup(
      title: l10n.recoveryCopiesHeader,
      note: copies.isEmpty ? l10n.recoveryNoCopies : null,
      rows: [
        for (final (i, c) in list.indexed)
          _row(l10n, c, newest: i == 0 && c.device == null),
        if (list.length < copies.length)
          SettingsRow(
            icon: TablerIcons.chevron_down,
            label: l10n.recoveryShowAll(copies.length),
            onTap: () => setState(() => _all = true),
          ),
        SettingsRow(
          icon: TablerIcons.folder_open,
          label: l10n.recoveryBrowse,
          opens: true,
          onTap: widget.onBrowse,
        ),
      ],
    );
  }

  Widget _row(AppLocalizations l10n, RecoveryCopy c, {required bool newest}) {
    final kind = switch (c.kind) {
      RecoveryKind.daily => l10n.recoveryKindDaily,
      RecoveryKind.beforeSync => l10n.recoveryKindBeforeSync,
      RecoveryKind.beforeRestore => l10n.recoveryKindBeforeRestore,
      RecoveryKind.automatic => l10n.recoveryKindAutomatic,
      RecoveryKind.manual => l10n.recoveryKindManual,
    };
    final line = l10n.backupSavedLine(kind, l10n.supportStatScores(c.scores));
    void open() => widget.onOpen(c);
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(14, 10, 10, 10),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  backupTime(l10n, c.made),
                  style: EncoreText.sans(size: TextSize.subhead),
                ),
                Text(
                  switch (c.device) {
                    final device? => l10n.backupOfDevice(device, line),
                    _ => line,
                  },
                  style: EncoreText.sans(
                    size: TextSize.footnote,
                    color: EncoreColors.textTertiary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          if (newest)
            AmberButton(
              label: l10n.recoveryOpenThis,
              height: 44,
              radius: 12,
              onTap: open,
            )
          else
            SoftButton(
              label: l10n.recoveryOpenThis,
              height: 44,
              radius: 12,
              onTap: open,
            ),
        ],
      ),
    );
  }
}
