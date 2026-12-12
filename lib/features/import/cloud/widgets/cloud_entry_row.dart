import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../../../backup/backup_actions.dart';
import '../../job/import_units.dart';
import '../cloud_drive.dart';

/// [entry]'s icon: a folder, or its file type.
IconData cloudEntryIcon(CloudEntry entry) {
  if (entry.folder) return TablerIcons.folder_filled;
  return switch (ImportKind.of(entry.name)) {
    ImportKind.pdf => TablerIcons.file_type_pdf,
    ImportKind.package => TablerIcons.file_music,
    ImportKind.image => TablerIcons.photo,
    _ => TablerIcons.file_text,
  };
}

/// [entry]'s icon color: amber folders, one tint per file type.
Color cloudEntryColor(CloudEntry entry) {
  if (entry.folder) return EncoreColors.amber;
  return switch (ImportKind.of(entry.name)) {
    ImportKind.pdf => EncoreColors.rose,
    ImportKind.package => EncoreColors.sky,
    ImportKind.image => EncoreColors.emerald,
    _ => EncoreColors.textPrimary,
  };
}

/// The line under [entry]'s name: a file's type, size and date; a
/// folder's date.
String cloudEntryDetail(BuildContext context, CloudEntry entry) {
  final locale = context.l10n.localeName;
  final modified = entry.modified;
  final size = entry.size;
  return [
    if (!entry.folder) extensionOf(entry.name).toUpperCase(),
    if (!entry.folder && size != null) formatBytes(size, locale),
    if (modified != null) _date(modified.toLocal(), locale),
  ].join(' · ');
}

String _date(DateTime d, String locale) => d.year == DateTime.now().year
    ? DateFormat.MMMd(locale).format(d)
    : DateFormat.yMMMd(locale).format(d);

/// A file's tick box, amber when ticked.
class CloudCheck extends StatelessWidget {
  const CloudCheck({required this.on, this.size = 20, super.key});

  final bool on;
  final double size;

  @override
  Widget build(BuildContext context) => AnimatedContainer(
    duration: const Duration(milliseconds: 120),
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: on ? EncoreColors.amber : const Color(0x73000000),
      borderRadius: BorderRadius.circular(size * 0.3),
      border: Border.all(
        color: on ? EncoreColors.amber : EncoreColors.textMuted,
        width: 1.5,
      ),
    ),
    child: on
        ? AppIcon(TablerIcons.check, size: size * 0.7, color: EncoreColors.ink)
        : null,
  );
}

/// One file or folder in the cloud browser's list: a folder opens on tap,
/// a file is ticked or unticked.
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

  @override
  Widget build(BuildContext context) {
    final detail = cloudEntryDetail(context, entry);
    return Tap(
      onTap: onTap,
      radius: 10,
      color: selected
          ? EncoreColors.amber.withValues(alpha: 0.12)
          : Colors.transparent,
      child: ConstrainedBox(
        // A comfortable touch target on tablets.
        constraints: const BoxConstraints(minHeight: 52),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Row(
            spacing: 12,
            children: [
              if (!entry.folder) CloudCheck(on: selected),
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: EncoreColors.fill,
                  borderRadius: BorderRadius.circular(9),
                ),
                alignment: Alignment.center,
                child: AppIcon(
                  cloudEntryIcon(entry),
                  size: 18,
                  color: cloudEntryColor(entry),
                ),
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
                      style: EncoreText.sans(size: TextSize.callout),
                    ),
                    if (detail.isNotEmpty)
                      Text(
                        detail,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: EncoreText.sans(
                          size: TextSize.caption,
                          color: EncoreColors.textMuted,
                        ),
                      ),
                  ],
                ),
              ),
              if (entry.folder)
                AppIcon(
                  TablerIcons.chevron_right,
                  size: 14,
                  color: EncoreColors.textMuted,
                  directional: true,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
