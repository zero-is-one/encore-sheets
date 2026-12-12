import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';

/// Action bar pinned to the bottom of the Setlists popover while setlists
/// are selected: Duplicate and Delete (at once, with an Undo toast).
class SetlistSelectBar extends StatelessWidget {
  const SetlistSelectBar({
    required this.count,
    required this.onDuplicate,
    required this.onDelete,
    super.key,
  });

  /// How many setlists are selected.
  final int count;
  final VoidCallback onDuplicate;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return FrostedPanel(
      radius: 14,
      padding: const EdgeInsets.all(6),
      borderColor: EncoreColors.border,
      child: SizedBox(
        height: 44,
        child: Row(
          children: [
            Expanded(
              child: _action(
                TablerIcons.copy,
                l10n.commonDuplicate,
                Colors.white,
                onDuplicate,
              ),
            ),
            Expanded(
              child: _action(
                TablerIcons.trash,
                l10n.commonDelete,
                EncoreColors.rose,
                onDelete,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _action(IconData icon, String label, Color fg, VoidCallback onTap) =>
      Tap(
        onTap: count == 0 ? null : onTap,
        radius: 10,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: 8,
          children: [
            AppIcon(icon, size: 14, color: fg),
            Text(
              label,
              style: EncoreText.sans(
                size: TextSize.callout,
                weight: FontWeight.w500,
                color: fg,
              ),
            ),
          ],
        ),
      );
}
