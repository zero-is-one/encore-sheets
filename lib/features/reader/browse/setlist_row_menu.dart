import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../../core/window_mode.dart';
import '../../library/widgets/library_options.dart';

/// A setlist row's ⋯ menu in the Setlists popover: edit it in the setlist
/// editor, share, duplicate or delete it, and choose its library.
class SetlistRowMenu extends StatelessWidget {
  const SetlistRowMenu({
    required this.setlist,
    required this.onEdit,
    required this.onShare,
    required this.onDuplicate,
    required this.onDelete,
    this.onNewTab,
    this.onSelect,
    super.key,
  });

  static const width = 220.0;

  final Setlist setlist;
  final VoidCallback onEdit;
  final VoidCallback onShare;
  final VoidCallback onDuplicate;

  /// Deletes the setlist (the menu asks first).
  final VoidCallback onDelete;

  /// Opens the setlist in a new reader tab (no item without it).
  final VoidCallback? onNewTab;

  /// Starts select mode with this setlist selected.
  final VoidCallback? onSelect;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    Widget item(IconData icon, String label, VoidCallback onTap) => SizedBox(
      height: 44,
      child: Tap(
        onTap: onTap,
        radius: 10,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Row(
            spacing: 12,
            children: [
              AppIcon(icon, size: 15, color: EncoreColors.white(0.8)),
              Text(label, style: EncoreText.sans(size: 13.5)),
            ],
          ),
        ),
      ),
    );
    return FrostedPanel(
      width: width,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 4, 8, 6),
            child: Text(
              setlist.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: EncoreText.sans(size: 12, color: EncoreColors.white(0.5)),
            ),
          ),
          if (onNewTab case final open?)
            item(TablerIcons.browser_plus, l10n.tabsNew, open),
          // A score window only reads the library: New tab and Share.
          if (WindowMode.scoreWindow)
            item(TablerIcons.share, l10n.setlistMenuShare, onShare)
          else ...[
            item(TablerIcons.pencil, l10n.setlistMenuEdit, onEdit),
            if (onSelect case final select?)
              item(TablerIcons.checkbox, l10n.browseSelect, select),
            item(TablerIcons.share, l10n.setlistMenuShare, onShare),
            item(TablerIcons.copy, l10n.commonDuplicate, onDuplicate),
            _DeleteItem(onDelete: onDelete),
            ListenableBuilder(
              listenable: Library.shared,
              builder: (_, _) => SetlistLibraryOptions(setlist: setlist),
            ),
          ],
        ],
      ),
    );
  }
}

/// "Delete setlist" (at once; the popover shows an Undo toast).
class _DeleteItem extends StatelessWidget {
  const _DeleteItem({required this.onDelete});

  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 44,
    child: Tap(
      onTap: onDelete,
      radius: 10,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10),
        child: Row(
          spacing: 12,
          children: [
            const AppIcon(
              TablerIcons.trash,
              size: 15,
              color: EncoreColors.rose,
            ),
            Text(
              context.l10n.setlistMenuDelete,
              style: EncoreText.sans(size: 13.5, color: EncoreColors.rose),
            ),
          ],
        ),
      ),
    ),
  );
}
