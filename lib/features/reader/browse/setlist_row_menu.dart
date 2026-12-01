import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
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
    super.key,
  });

  static const width = 220.0;

  final Setlist setlist;
  final VoidCallback onEdit;
  final VoidCallback onShare;
  final VoidCallback onDuplicate;

  /// Deletes the setlist (the menu asks first).
  final VoidCallback onDelete;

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
          item(TablerIcons.pencil, l10n.setlistMenuEdit, onEdit),
          item(TablerIcons.share, l10n.setlistMenuShare, onShare),
          item(TablerIcons.copy, l10n.commonDuplicate, onDuplicate),
          _DeleteItem(onDelete: onDelete),
          ListenableBuilder(
            listenable: Library.shared,
            builder: (_, _) => SetlistLibraryOptions(setlist: setlist),
          ),
        ],
      ),
    );
  }
}

/// "Delete setlist", which turns into "Tap again to delete" first.
class _DeleteItem extends StatefulWidget {
  const _DeleteItem({required this.onDelete});

  final VoidCallback onDelete;

  @override
  State<_DeleteItem> createState() => _DeleteItemState();
}

class _DeleteItemState extends State<_DeleteItem> {
  bool _armed = false;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 44,
    child: Tap(
      onTap: _armed ? widget.onDelete : () => setState(() => _armed = true),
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
              _armed
                  ? context.l10n.setlistMenuDeleteConfirm
                  : context.l10n.setlistMenuDelete,
              style: EncoreText.sans(size: 13.5, color: EncoreColors.rose),
            ),
          ],
        ),
      ),
    ),
  );
}
