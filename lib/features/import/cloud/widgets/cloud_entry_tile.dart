import 'dart:typed_data';

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../../../backup/backup_actions.dart';
import '../../job/import_units.dart';
import '../cloud_drive.dart';
import '../cloud_thumbnails.dart';
import 'cloud_entry_row.dart';

/// A folder in the cloud browser's thumbnail grid: its icon and name.
class CloudFolderTile extends StatelessWidget {
  const CloudFolderTile({required this.entry, required this.onTap, super.key});

  final CloudEntry entry;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Tap(
    onTap: onTap,
    radius: 12,
    color: EncoreColors.fill,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        spacing: 10,
        children: [
          AppIcon(
            TablerIcons.folder_filled,
            size: 22,
            color: EncoreColors.textSecondary,
          ),
          Expanded(
            child: Text(
              entry.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: EncoreText.sans(
                size: TextSize.callout,
                weight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

/// A file in the cloud browser's thumbnail grid: its first page (or its
/// type's icon), a tick in the corner, its name and size.
class CloudFileTile extends StatelessWidget {
  const CloudFileTile({
    required this.entry,
    required this.thumbnails,
    required this.onTap,
    this.selected = false,
    super.key,
  });

  final CloudEntry entry;
  final CloudThumbnails thumbnails;
  final VoidCallback? onTap;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final size = entry.size;
    final name = entry.name;
    final dot = name.lastIndexOf('.');
    return Tap(
      onTap: onTap,
      radius: 10,
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 8,
          children: [
            AspectRatio(
              aspectRatio: 3 / 4,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 120),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: selected
                            ? EncoreColors.amber
                            : Colors.transparent,
                        width: 2,
                      ),
                    ),
                    padding: const EdgeInsets.all(2),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: _picture(),
                    ),
                  ),
                  Positioned(top: 8, right: 8, child: CloudCheck(on: selected)),
                ],
              ),
            ),
            Text(
              dot > 0 ? name.substring(0, dot) : name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: EncoreText.sans(size: TextSize.footnote, height: 1.3),
            ),
            if (size != null)
              Text(
                [
                  extensionOf(name).toUpperCase(),
                  formatBytes(size, context.l10n.localeName),
                ].join(' · '),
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
    );
  }

  Widget _picture() => FutureBuilder<Uint8List?>(
    future: thumbnails.of(entry),
    initialData: thumbnails.ready(entry),
    builder: (context, snap) => switch (snap.data) {
      final bytes? => Image.memory(
        bytes,
        fit: BoxFit.cover,
        alignment: Alignment.topCenter,
        cacheWidth: CloudThumbnails.width,
        gaplessPlayback: true,
        errorBuilder: (_, _, _) => _placeholder(busy: false),
      ),
      null => _placeholder(
        busy:
            snap.connectionState != ConnectionState.done &&
            CloudThumbnails.canDraw(entry),
      ),
    },
  );

  Widget _placeholder({required bool busy}) => ColoredBox(
    color: EncoreColors.fill,
    child: Center(
      child: busy
          ? SizedBox.square(
              dimension: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: EncoreColors.iconFaint,
              ),
            )
          : AppIcon(
              cloudEntryIcon(entry),
              size: 30,
              color: EncoreColors.textSecondary,
            ),
    ),
  );
}
