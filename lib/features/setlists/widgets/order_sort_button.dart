import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/app_toast.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../setlist_editor_model.dart';

const _choices = [
  (PlayOrder.title, TablerIcons.sort_ascending_letters),
  (PlayOrder.leastRecent, TablerIcons.clock),
  (PlayOrder.shuffle, TablerIcons.arrows_shuffle),
];

/// "Sort" over the running order: a menu that rearranges it once (by
/// title, least recently played, or at random), with a toast to undo.
class OrderSortButton extends StatelessWidget {
  const OrderSortButton({required this.model, super.key});

  final SetlistEditorModel model;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return PopupMenuButton<PlayOrder>(
      tooltip: l10n.browseSortBy,
      color: EncoreColors.ink,
      position: PopupMenuPosition.under,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: EncoreColors.border),
      ),
      onSelected: (o) => showUndoToast(
        context,
        l10n.setlistOrderChanged,
        model.applyOrder(o),
        about: model,
      ),
      itemBuilder: (_) => [
        for (final (order, icon) in _choices)
          PopupMenuItem(
            value: order,
            height: 44,
            child: Row(
              spacing: 10,
              children: [
                AppIcon(icon, size: 14, color: EncoreColors.textSecondary),
                Text(
                  order.label(l10n),
                  style: EncoreText.sans(size: TextSize.callout),
                ),
              ],
            ),
          ),
      ],
      child: Container(
        height: 36,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: EncoreColors.fill,
          borderRadius: BorderRadius.circular(11),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 7,
          children: [
            AppIcon(
              TablerIcons.arrows_sort,
              size: 13,
              color: EncoreColors.textPrimary,
            ),
            Text(
              l10n.setlistSort,
              style: EncoreText.sans(
                size: TextSize.callout,
                weight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
