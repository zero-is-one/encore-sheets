import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../browse/row_menu_parts.dart';

/// The ⋯ menu at the top of the title dropdown: what can be done with the
/// whole setlist besides Share and Edit, which have buttons of their own.
/// It is headed by the setlist's [name], and the items say setlist, so
/// none is taken for an action on the open score.
class SetlistActionsMenu extends StatelessWidget {
  const SetlistActionsMenu({
    required this.name,
    required this.onAddScores,
    required this.onDuplicate,
    required this.onDelete,
    this.onNewTab,
    this.onNewWindow,
    super.key,
  });

  static const width = 260.0;

  /// Rough height, for placing it.
  static const height = 300.0;

  final String name;

  /// No item without it: the setlist was deleted.
  final VoidCallback? onAddScores;
  final VoidCallback? onNewTab;
  final VoidCallback? onNewWindow;
  final VoidCallback onDuplicate;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return FrostedPanel(
      width: width,
      padding: const EdgeInsets.all(6),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 8, 10, 6),
            child: Row(
              spacing: 12,
              children: [
                const AppIcon(
                  TablerIcons.playlist,
                  size: 15,
                  color: EncoreColors.setlist,
                ),
                Expanded(
                  child: Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: EncoreText.sans(
                      size: TextSize.callout,
                      weight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const RowMenuDivider(),
          if (onAddScores case final add?)
            RowMenuItem(
              icon: TablerIcons.music_plus,
              label: l10n.setlistAddScores,
              onTap: add,
            ),
          if (onNewTab case final tab?)
            RowMenuItem(
              icon: TablerIcons.browser_plus,
              label: l10n.setlistOpenInTab,
              onTap: tab,
            ),
          if (onNewWindow case final window?)
            RowMenuItem(
              icon: TablerIcons.app_window,
              label: l10n.setlistOpenInWindow,
              onTap: window,
            ),
          RowMenuItem(
            icon: TablerIcons.copy,
            label: l10n.setlistDuplicate,
            onTap: onDuplicate,
          ),
          const RowMenuDivider(),
          RowMenuItem(
            icon: TablerIcons.trash,
            label: l10n.setlistDelete,
            danger: true,
            onTap: onDelete,
          ),
        ],
      ),
    );
  }
}
