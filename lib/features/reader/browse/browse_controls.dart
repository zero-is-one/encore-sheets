import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import 'browse_models.dart';

/// Sort dropdown shaped like the filter chips it leads, with a sort icon in
/// front.
class SortMenu extends StatelessWidget {
  const SortMenu({required this.sort, required this.onSort, super.key});

  final ScoreSort sort;
  final ValueChanged<ScoreSort> onSort;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return PopupMenuButton<ScoreSort>(
      initialValue: sort,
      onSelected: onSort,
      color: EncoreColors.ink,
      position: PopupMenuPosition.under,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: EncoreColors.white(0.1)),
      ),
      itemBuilder: (_) => [
        for (final s in ScoreSort.values)
          PopupMenuItem(
            value: s,
            child: Text(s.label(l10n), style: EncoreText.sans(size: 13)),
          ),
      ],
      child: Container(
        height: 36,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: EncoreColors.white(0.04),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: EncoreColors.white(0.1)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppIcon(
              TablerIcons.sort_descending,
              size: 11,
              color: EncoreColors.white(0.6),
            ),
            const SizedBox(width: 8),
            Text(
              sort.label(l10n),
              style: EncoreText.sans(
                size: 12.5,
                weight: FontWeight.w500,
                color: EncoreColors.white(0.85),
              ),
            ),
            const SizedBox(width: 8),
            AppIcon(
              TablerIcons.chevron_down,
              size: 9,
              color: EncoreColors.white(0.45),
            ),
          ],
        ),
      ),
    );
  }
}

/// Segmented list / compact toggle.
class LayoutToggle extends StatelessWidget {
  const LayoutToggle({required this.layout, required this.onLayout, super.key});

  final ListLayout layout;
  final ValueChanged<ListLayout> onLayout;

  @override
  Widget build(BuildContext context) {
    Widget button(ListLayout value, IconData icon) {
      final on = layout == value;
      return SizedBox(
        width: 36,
        height: 32,
        child: Tap(
          onTap: () => onLayout(value),
          radius: 8,
          color: on ? Colors.white : Colors.transparent,
          child: Center(
            child: AppIcon(
              icon,
              size: 13,
              color: on ? EncoreColors.ink : EncoreColors.white(0.6),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: EncoreColors.white(0.07),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: EncoreColors.white(0.1)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          button(ListLayout.list, TablerIcons.list),
          button(ListLayout.compact, TablerIcons.menu_2),
        ],
      ),
    );
  }
}
