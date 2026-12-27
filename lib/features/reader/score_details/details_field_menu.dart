import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';

/// The ⋯ beside a field's name in Metadata: [onClear] empties it on this
/// score, [onEdit] opens it in the Fields window and [onDelete] (a category
/// only) deletes it from the library. One that's null isn't in the menu;
/// with none there is no ⋯.
class DetailsFieldMenu extends StatelessWidget {
  const DetailsFieldMenu({
    required this.field,
    this.onClear,
    this.onEdit,
    this.onDelete,
    super.key,
  });

  /// The field's name, as shown.
  final String field;
  final VoidCallback? onClear;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final items = [
      if (onClear case final run?) (TablerIcons.eraser, l10n.commonClear, run),
      if (onEdit case final run?) (TablerIcons.pencil, l10n.commonEdit, run),
      if (onDelete case final run?)
        (TablerIcons.trash, l10n.categoriesDelete, run),
    ];
    if (items.isEmpty) return const SizedBox.shrink();
    return PopupMenuButton<VoidCallback>(
      tooltip: l10n.detailsFieldOptions(field),
      color: EncoreColors.ink,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: EncoreColors.border),
      ),
      onSelected: (run) => run(),
      itemBuilder: (context) => [
        for (final (icon, label, run) in items)
          PopupMenuItem(
            height: 44,
            value: run,
            child: Row(
              spacing: 12,
              children: [
                AppIcon(
                  icon,
                  size: 16,
                  color: run == onDelete
                      ? EncoreColors.rose
                      : EncoreColors.textTertiary,
                ),
                Text(
                  label,
                  style: EncoreText.sans(
                    size: TextSize.callout,
                    color: run == onDelete ? EncoreColors.rose : null,
                  ),
                ),
              ],
            ),
          ),
      ],
      child: Padding(
        // The dots end where the box under them does; the room to tap is
        // all on the other side.
        padding: const EdgeInsetsDirectional.fromSTEB(28, 10, 0, 10),
        child: AppIcon(
          TablerIcons.dots,
          size: 16,
          color: EncoreColors.textTertiary,
        ),
      ),
    );
  }
}
