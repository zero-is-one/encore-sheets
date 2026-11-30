import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';

/// A setlist row's ⋯ menu in the Setlists popover: edit it in the setlist
/// editor, or share it.
class SetlistRowMenu extends StatelessWidget {
  const SetlistRowMenu({
    required this.setlist,
    required this.onEdit,
    required this.onShare,
    super.key,
  });

  static const width = 220.0;

  final Setlist setlist;
  final VoidCallback onEdit;
  final VoidCallback onShare;

  @override
  Widget build(BuildContext context) {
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
          item(TablerIcons.pencil, 'Edit setlist', onEdit),
          item(TablerIcons.share, 'Share…', onShare),
        ],
      ),
    );
  }
}
