import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/category_colors.dart';
import '../../../core/theme/encore_colors.dart';
import '../storage_use.dart';

/// How each kind is named and colored, in its row and on the bar.
extension StorageKindLook on StorageKind {
  String label(AppLocalizations l10n) => switch (this) {
    StorageKind.scores => l10n.storageScores,
    StorageKind.audio => l10n.storageAudio,
    StorageKind.backups => l10n.storageBackups,
    StorageKind.trash => l10n.storageTrash,
    StorageKind.cache => l10n.settingsCache,
  };

  Color get color => switch (this) {
    StorageKind.scores => categoryColors[0],
    StorageKind.audio => EncoreColors.audio,
    StorageKind.backups => EncoreColors.backupFiles,
    StorageKind.trash => EncoreColors.trashFiles,
    StorageKind.cache => categoryColors[3],
  };
}

/// [use] as a bar split by kind; an empty track while it's measured. The
/// rows under it say the same in words, so screen readers skip it.
class StorageBar extends StatelessWidget {
  const StorageBar({required this.use, super.key});

  final StorageUse? use;

  @override
  Widget build(BuildContext context) {
    final total = use?.total ?? 0;
    return ExcludeSemantics(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(5),
        child: Container(
          height: 10,
          color: EncoreColors.fill,
          child: total == 0
              ? null
              : Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 2,
                  children: [
                    for (final k in StorageKind.values)
                      if (use!.of(k) case final n when n > 0)
                        Expanded(
                          // Never too thin to see.
                          flex: (n / total * 1000).ceil().clamp(10, 1000),
                          child: ColoredBox(color: k.color),
                        ),
                  ],
                ),
        ),
      ),
    );
  }
}
