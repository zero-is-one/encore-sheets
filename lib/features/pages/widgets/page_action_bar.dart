import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';

/// Floating bar shown while pages are selected: "N selected" and what can
/// be done with them. Scrolls sideways when the window is too narrow.
class PageActionBar extends StatelessWidget {
  const PageActionBar({
    required this.count,
    required this.onRotateLeft,
    required this.onRotateRight,
    required this.onDuplicate,
    required this.onDelete,
    required this.onExtract,
    required this.onClear,
    super.key,
  });

  final int count;
  final VoidCallback onRotateLeft;
  final VoidCallback onRotateRight;
  final VoidCallback onDuplicate;
  final VoidCallback onDelete;
  final VoidCallback onExtract;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    Widget action(IconData icon, String label, VoidCallback onTap) =>
        SoftButton(
          icon: icon,
          label: label,
          onTap: onTap,
          height: 40,
          radius: 12,
          fontSize: 12.5,
          horizontal: 12,
          bordered: false,
        );
    return FrostedPanel(
      radius: 20,
      padding: const EdgeInsets.all(8),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 6,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Text(
                l10n.pagesSelectedCount(count),
                style: EncoreText.sans(
                  size: 13,
                  weight: FontWeight.w600,
                  color: EncoreColors.amber,
                ),
              ),
            ),
            action(TablerIcons.rotate, l10n.pagesRotateLeft, onRotateLeft),
            action(
              TablerIcons.rotate_clockwise,
              l10n.pagesRotateRight,
              onRotateRight,
            ),
            action(TablerIcons.copy, l10n.commonDuplicate, onDuplicate),
            action(TablerIcons.trash, l10n.commonDelete, onDelete),
            AmberButton(
              icon: TablerIcons.file_export,
              label: l10n.pagesExtractToNewScore,
              onTap: onExtract,
              height: 40,
              radius: 12,
              fontSize: 12.5,
              horizontal: 12,
            ),
            Tooltip(
              message: l10n.pagesClearSelection,
              child: RoundIconButton(
                icon: TablerIcons.x,
                onTap: onClear,
                size: 40,
                iconSize: 14,
                background: EncoreColors.white(0.07),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
