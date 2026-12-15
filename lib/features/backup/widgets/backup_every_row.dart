import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/storage/auto_backup.dart';
import '../../../core/theme/encore_theme.dart';
import '../../share/widgets/text_segmented.dart';

/// How often automatic backups are made: Daily, Weekly or Monthly.
class BackupEveryRow extends StatelessWidget {
  const BackupEveryRow({
    required this.every,
    required this.onSelect,
    super.key,
  });

  final BackupEvery every;
  final ValueChanged<BackupEvery> onSelect;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l10n.backupEvery, style: EncoreText.sans(size: TextSize.body)),
          const SizedBox(height: 8),
          TextSegmented(
            options: [
              l10n.backupEveryDay,
              l10n.backupEveryWeek,
              l10n.backupEveryMonth,
            ],
            selected: every.index,
            onSelect: (i) => onSelect(BackupEvery.values[i]),
          ),
        ],
      ),
    );
  }
}
