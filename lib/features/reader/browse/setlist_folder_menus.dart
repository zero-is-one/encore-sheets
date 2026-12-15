import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/models/setlist_folders.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import 'row_menu_parts.dart';
import 'setlist_tree.dart';

/// The Setlists list's **+**: a new setlist or a new folder.
class SetlistCreateMenu extends StatelessWidget {
  const SetlistCreateMenu({
    required this.onSetlist,
    required this.onFolder,
    super.key,
  });

  static const size = Size(220, 104);

  final VoidCallback onSetlist;
  final VoidCallback onFolder;

  @override
  Widget build(BuildContext context) => FrostedPanel(
    width: size.width,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        RowMenuItem(
          icon: TablerIcons.playlist,
          label: context.l10n.setlistNew,
          onTap: onSetlist,
        ),
        RowMenuItem(
          icon: TablerIcons.folder_plus,
          label: context.l10n.setlistFolderNew,
          onTap: onFolder,
        ),
      ],
    ),
  );
}

/// A folder's ⋯ menu.
class SetlistFolderMenu extends StatelessWidget {
  const SetlistFolderMenu({
    required this.folder,
    required this.onRename,
    required this.onNewInside,
    required this.onMove,
    required this.onDelete,
    super.key,
  });

  static const size = Size(260, 262);

  final SetlistFolder folder;
  final VoidCallback onRename;
  final VoidCallback onNewInside;
  final VoidCallback onMove;

  /// Its setlists stay: they move up a level.
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return FrostedPanel(
      width: size.width,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 4, 10, 6),
            child: Text(
              folder.name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: EncoreText.sans(
                size: TextSize.subhead,
                weight: FontWeight.w600,
              ),
            ),
          ),
          RowMenuItem(
            icon: TablerIcons.pencil,
            label: l10n.commonRename,
            onTap: onRename,
          ),
          RowMenuItem(
            icon: TablerIcons.folder_plus,
            label: l10n.setlistFolderNewInside,
            onTap: onNewInside,
          ),
          RowMenuItem(
            icon: TablerIcons.folder_symlink,
            label: l10n.setlistMoveToFolder,
            more: true,
            onTap: onMove,
          ),
          const RowMenuDivider(),
          RowMenuItem(
            icon: TablerIcons.trash,
            label: l10n.setlistFolderDelete,
            danger: true,
            onTap: onDelete,
          ),
        ],
      ),
    );
  }
}

/// The folders of [top] to move something to, in [order], under "Not in a
/// folder", with a check on the one it is in ([current]); **New folder** at
/// the end. [moving] is the folder being moved, left out with what's in it.
class SetlistFolderPicker extends StatelessWidget {
  const SetlistFolderPicker({
    required this.top,
    required this.order,
    required this.current,
    required this.onPick,
    required this.onNew,
    this.moving,
    super.key,
  });

  static const size = Size(300, 340);

  final SetlistFolder top;
  final NodeOrder order;
  final String current;
  final String? moving;
  final ValueChanged<String> onPick;
  final VoidCallback onNew;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return FrostedPanel(
      width: size.width,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: size.height - 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
              child: Text(
                l10n.setlistMoveToFolderTitle.toUpperCase(),
                style: EncoreText.label(),
              ),
            ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                padding: EdgeInsets.zero,
                children: [
                  _choice('', l10n.setlistFolderTop, 0),
                  for (final (:node, :depth) in setlistTreeRows(top, order))
                    if (node case SetlistFolder(:final path))
                      if (moving == null || !folderHolds(moving!, path))
                        _choice(path, node.name, depth),
                ],
              ),
            ),
            const RowMenuDivider(),
            RowMenuItem(
              icon: TablerIcons.folder_plus,
              label: l10n.setlistFolderNewEllipsis,
              onTap: onNew,
            ),
          ],
        ),
      ),
    );
  }

  Widget _choice(String path, String label, int depth) {
    final on = path == current;
    return SizedBox(
      height: 42,
      child: Tap(
        onTap: () => onPick(path),
        radius: 10,
        selected: on,
        child: Padding(
          padding: EdgeInsetsDirectional.only(
            start: 10 + 16.0 * depth.clamp(0, 6),
            end: 10,
          ),
          child: Row(
            spacing: 10,
            children: [
              AppIcon(
                path.isEmpty ? TablerIcons.list : TablerIcons.folder,
                size: 15,
                color: on ? EncoreColors.amber : EncoreColors.textTertiary,
              ),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: EncoreText.sans(
                    size: TextSize.callout,
                    color: on ? EncoreColors.amber : null,
                  ),
                ),
              ),
              if (on)
                const AppIcon(
                  TablerIcons.check,
                  size: 14,
                  color: EncoreColors.amber,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
