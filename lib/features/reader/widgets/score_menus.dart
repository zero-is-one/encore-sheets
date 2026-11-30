import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';

/// Dropdown beside the Scores popover's Import button: every way to add
/// scores (none of them are built yet).
class ImportMenu extends StatelessWidget {
  const ImportMenu({required this.onPick, this.onScan, super.key});

  final VoidCallback onPick;

  /// "Scan with camera" (otherwise it just closes the menu, like the rest).
  final VoidCallback? onScan;

  static const _items = [
    (TablerIcons.file_type_pdf, 'From Files', 'PDF, MusicXML, images'),
    (TablerIcons.camera_filled, 'Scan with camera', 'Auto-crop & straighten'),
    (
      TablerIcons.building_bank,
      'Public-domain catalog',
      'Browse classical editions',
    ),
    (TablerIcons.cloud_download, 'Cloud storage', 'Drive, Dropbox, iCloud'),
    (TablerIcons.file_text, 'Templates', 'Blank staff paper, tab and more'),
  ];

  @override
  Widget build(BuildContext context) {
    return FrostedPanel(
      width: 260,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (icon, title, sub) in _items)
            Tap(
              onTap: title == 'Scan with camera' ? (onScan ?? onPick) : onPick,
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Row(
                  children: [
                    _IconTile(icon: icon),
                    const SizedBox(width: 12),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: EncoreText.sans(
                            size: 13,
                            weight: FontWeight.w500,
                          ),
                        ),
                        Text(
                          sub,
                          style: EncoreText.sans(
                            size: 11,
                            color: EncoreColors.white(0.45),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Popover listing setlists with membership checks for the given scores.
class AddToSetlistMenu extends StatelessWidget {
  const AddToSetlistMenu({
    required this.scoreIds,
    required this.onDone,
    super.key,
  });

  final List<int> scoreIds;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final what = scoreIds.length == 1
        ? scoreById(scoreIds.first).title
        : '${scoreIds.length} scores';
    return FrostedPanel(
      width: 280,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'ADD TO SETLIST',
                  style: EncoreText.label(color: EncoreColors.white(0.45)),
                ),
                const SizedBox(height: 2),
                Text(
                  what,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: EncoreText.sans(size: 13, weight: FontWeight.w500),
                ),
              ],
            ),
          ),
          for (final l in sampleSetlists)
            _SetlistOption(setlist: l, scoreIds: scoreIds),
          const SizedBox(height: 4),
          SizedBox(
            height: 40,
            child: DashedBox(
              radius: 12,
              child: Tap(
                onTap: onDone,
                child: Center(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AppIcon(
                        TablerIcons.plus,
                        size: 12,
                        color: EncoreColors.white(0.75),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          'New setlist with this',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: EncoreText.sans(
                            size: 13,
                            color: EncoreColors.white(0.75),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SetlistOption extends StatelessWidget {
  const _SetlistOption({required this.setlist, required this.scoreIds});

  final Setlist setlist;
  final List<int> scoreIds;

  @override
  Widget build(BuildContext context) {
    final all = scoreIds.every(setlist.scoreIds.contains);
    final some = !all && scoreIds.any(setlist.scoreIds.contains);
    return Tap(
      onTap: () {},
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Row(
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: setlist.active
                    ? EncoreColors.amber
                    : EncoreColors.white(0.08),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Center(
                child: AppIcon(
                  TablerIcons.playlist,
                  size: 11,
                  color: setlist.active
                      ? EncoreColors.ink
                      : EncoreColors.white(0.7),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    setlist.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: EncoreText.sans(size: 13),
                  ),
                  Text(
                    '${setlist.scoreIds.length} scores · ${setlist.minutes} min',
                    style: EncoreText.sans(
                      size: 11,
                      color: EncoreColors.white(0.45),
                    ),
                  ),
                ],
              ),
            ),
            Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: all
                    ? EncoreColors.amber
                    : some
                    ? EncoreColors.amber.withValues(alpha: 0.3)
                    : Colors.transparent,
                border: all || some
                    ? null
                    : Border.all(color: EncoreColors.white(0.25)),
              ),
              child: all || some
                  ? Center(
                      child: AppIcon(
                        all ? TablerIcons.check : TablerIcons.minus,
                        size: 10,
                        color: all ? EncoreColors.ink : EncoreColors.amber,
                      ),
                    )
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}

class _IconTile extends StatelessWidget {
  const _IconTile({required this.icon});

  final IconData icon;

  @override
  Widget build(BuildContext context) => Container(
    width: 36,
    height: 36,
    decoration: BoxDecoration(
      color: EncoreColors.white(0.08),
      borderRadius: BorderRadius.circular(8),
    ),
    child: Center(child: AppIcon(icon, size: 14, color: Colors.white)),
  );
}
