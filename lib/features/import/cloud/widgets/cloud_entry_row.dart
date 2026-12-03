import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../../../backup/backup_actions.dart';
import '../cloud_drive.dart';

/// One file or folder in the cloud browser: a folder opens on tap, a file
/// is ticked or unticked.
class CloudEntryRow extends StatelessWidget {
  const CloudEntryRow({
    required this.entry,
    required this.onTap,
    this.selected = false,
    super.key,
  });

  final CloudEntry entry;
  final VoidCallback? onTap;
  final bool selected;

  IconData get _icon {
    if (entry.folder) return TablerIcons.folder_filled;
    final n = entry.name.toLowerCase();
    if (n.endsWith('.pdf')) return TablerIcons.file_type_pdf;
    if (n.endsWith('.encorescore') || n.endsWith('.encoresetlist')) {
      return TablerIcons.file_music;
    }
    return TablerIcons.photo;
  }

  @override
  Widget build(BuildContext context) {
    final size = entry.size;
    return Tap(
      onTap: onTap,
      radius: 10,
      color: selected
          ? EncoreColors.amber.withValues(alpha: 0.12)
          : Colors.transparent,
      child: ConstrainedBox(
        // A comfortable touch target on tablets.
        constraints: const BoxConstraints(minHeight: 48),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Row(
            spacing: 12,
            children: [
              AppIcon(
                _icon,
                size: 16,
                color: entry.folder
                    ? EncoreColors.amber
                    : EncoreColors.white(0.8),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      entry.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: EncoreText.sans(size: 13.5),
                    ),
                    if (!entry.folder && size != null)
                      Text(
                        formatBytes(size, context.l10n.localeName),
                        style: EncoreText.sans(
                          size: 11,
                          color: EncoreColors.white(0.5),
                        ),
                      ),
                  ],
                ),
              ),
              if (entry.folder)
                AppIcon(
                  TablerIcons.chevron_right,
                  size: 14,
                  color: EncoreColors.white(0.5),
                  directional: true,
                )
              else
                AppIcon(
                  selected
                      ? TablerIcons.circle_check_filled
                      : TablerIcons.circle,
                  size: 16,
                  color: selected
                      ? EncoreColors.amber
                      : EncoreColors.white(0.35),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
